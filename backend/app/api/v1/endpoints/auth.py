import json
import os
import secrets
from datetime import datetime, timedelta, timezone
from fastapi import APIRouter, Depends, HTTPException, Request, status
from sqlalchemy import func
from sqlalchemy.orm import Session

from app.api.deps import get_current_user
from app.core.config import settings
from app.database.session import get_db
from app.models.auth_tokens import AuthVerificationToken
from app.models.teacher import TeacherProfile, TeacherVerification
from app.models.user import User
from app.services.audit_service import dispatch_notification, record_audit_log
from app.schemas.user import (
    ForgotPasswordRequest,
    GoogleConfigResponse,
    GoogleLinkRequest,
    GoogleSignInRequest,
    RefreshTokenRequest,
    RegisterResponse,
    ResendVerificationRequest,
    ResetPasswordRequest,
    Token,
    UserCreate,
    UserLogin,
    UserResponse,
    VerifyEmailRequest,
)
from app.services.email_service import (
    EmailDeliveryError,
    EmailDeliveryService,
    EmailServiceNotConfiguredError,
    get_email_service,
)
from app.services.google_auth_service import (
    GoogleAuthNotConfiguredError,
    GoogleOAuthVerifier,
    GoogleTokenInvalidError,
    get_google_verifier,
)
from app.services.rate_limiter import rate_limiter
from app.services.security import (
    JWTError,
    create_access_token,
    create_google_linking_token,
    create_refresh_token,
    generate_verification_code,
    get_password_hash,
    hash_verification_code,
    verify_google_linking_token,
    verify_hashed_code,
    verify_password,
    verify_refresh_token,
)

router = APIRouter()


def _email_verification_required() -> bool:
    raw = os.getenv("EMAIL_VERIFICATION_REQUIRED")
    if raw is not None:
        return raw.strip().lower() in ("1", "true", "yes")
    return bool(settings.EMAIL_VERIFICATION_REQUIRED)


def _client_ip(request: Request) -> str:
    if request.client and request.client.host:
        return request.client.host
    return "unknown"


def _utc_now() -> datetime:
    return datetime.now(timezone.utc)


def _is_expired(expires_at: datetime) -> bool:
    exp = expires_at if expires_at.tzinfo is not None else expires_at.replace(tzinfo=timezone.utc)
    return _utc_now() > exp


def _issue_token_payload(db: Session, user: User) -> dict:
    user.last_active = _utc_now()
    db.commit()
    db.refresh(user)

    tv = user.token_version or 1
    access_token = create_access_token(subject=user.id, role=user.role, token_version=tv)
    refresh_token = create_refresh_token(subject=user.id, role=user.role, token_version=tv)
    return {
        "access_token": access_token,
        "refresh_token": refresh_token,
        "token_type": "bearer",
        "role": user.role,
        "user_id": user.id,
        "user": UserResponse.model_validate(user),
    }


def _create_single_use_token(
    db: Session,
    *,
    user: User,
    purpose: str,
    ttl_minutes: int,
) -> str:
    now = _utc_now()
    # Invalidate previously unused tokens for this user and purpose
    db.query(AuthVerificationToken).filter(
        AuthVerificationToken.user_id == user.id,
        AuthVerificationToken.purpose == purpose,
        AuthVerificationToken.used_at.is_(None),
    ).update({AuthVerificationToken.used_at: now}, synchronize_session=False)

    plain_code = generate_verification_code(6)
    token_row = AuthVerificationToken(
        user_id=user.id,
        email=user.email.lower().strip(),
        purpose=purpose,
        code_hash=hash_verification_code(user.email, purpose, plain_code),
        expires_at=now + timedelta(minutes=ttl_minutes),
    )
    db.add(token_row)
    db.flush()
    return plain_code


@router.get("/google/config", response_model=GoogleConfigResponse)
def get_google_auth_config(
    verifier: GoogleOAuthVerifier = Depends(get_google_verifier),
    email_service: EmailDeliveryService = Depends(get_email_service),
):
    server_client_id = verifier.get_server_client_id()
    return GoogleConfigResponse(
        configured=verifier.is_configured(),
        server_client_id=server_client_id,
        email_verification_required=_email_verification_required(),
        email_delivery_configured=email_service.is_configured(),
    )


@router.post("/register", response_model=RegisterResponse, status_code=status.HTTP_201_CREATED)
def register(
    user_in: UserCreate,
    request: Request,
    db: Session = Depends(get_db),
    email_service: EmailDeliveryService = Depends(get_email_service),
):
    ip = _client_ip(request)
    rate_limiter.check(
        f"register:{ip}",
        max_requests=12,
        window_seconds=600,
        detail="Too many registration attempts.",
    )

    role = (user_in.role or "student").strip().lower()
    if role not in ["student", "teacher"]:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Public registration is strictly permitted for 'student' and 'teacher' roles only. Administrator accounts cannot be registered publicly.",
        )

    normalized_email = user_in.email.lower().strip()
    existing_user = db.query(User).filter(func.lower(User.email) == normalized_email).first()
    if existing_user:
        if not existing_user.is_verified and _email_verification_required():
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail={
                    "code": "UNVERIFIED_ACCOUNT_EXISTS",
                    "detail": "An account with this email is pending verification. Enter your verification code or resend a new code.",
                    "email": normalized_email,
                },
            )
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="An account with this email already exists.",
        )

    cleaned_username = None
    if user_in.username:
        cleaned_username = user_in.username.strip().lstrip("@").lower()
        if cleaned_username and db.query(User).filter(User.username == cleaned_username).first():
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="This username is already taken.",
            )
    else:
        # Auto-generate a clean, unique username so every student & teacher is searchable
        base = normalized_email.split("@")[0].lower()
        base = re.sub(r"[^a-z0-9_]", "", base)[:20] or "user"
        candidate = base
        suffix = 1
        while db.query(User).filter(func.lower(User.username) == candidate).first():
            candidate = f"{base}_{suffix}"
            suffix += 1
        cleaned_username = candidate

    verification_required = _email_verification_required()
    if verification_required and not email_service.is_configured():
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Email verification is required, but email delivery is not configured on the server (configure SMTP_* or RESEND_API_KEY).",
        )

    hashed_pwd = get_password_hash(user_in.password)
    verification_status = "PENDING" if role == "teacher" else "APPROVED"
    new_user = User(
        email=normalized_email,
        username=cleaned_username,
        full_name=user_in.full_name.strip(),
        hashed_password=hashed_pwd,
        auth_provider="email",
        role=role,
        institution=user_in.institution,
        education_level=user_in.education_level,
        grade_or_year=user_in.grade_or_year,
        department=user_in.department,
        qualification=user_in.qualification,
        avatar_url=user_in.avatar_url,
        bio=user_in.bio,
        phone=user_in.phone,
        learning_goals=user_in.learning_goals,
        preferred_language=user_in.preferred_language or "en",
        token_version=1,
        is_active=not verification_required,
        is_verified=not verification_required,
        verification_status=verification_status,
        email_verified_at=_utc_now() if not verification_required else None,
    )
    db.add(new_user)
    db.flush()

    if role == "teacher":
        subjects = user_in.teaching_subjects or ([user_in.department] if user_in.department else [])
        langs = user_in.languages or ["English"]
        prof = TeacherProfile(
            user_id=new_user.id,
            professional_title=user_in.professional_title or user_in.qualification or "Educator",
            bio=user_in.bio,
            institution=user_in.institution,
            department=user_in.department,
            teaching_subjects_json=json.dumps([s.strip() for s in subjects if s and s.strip()]),
            experience_years=max(0, int(user_in.experience_years or 0)),
            qualifications=user_in.qualification,
            languages_json=json.dumps([l.strip() for l in langs if l and l.strip()] or ["English"]),
            is_public_profile_enabled=True,
        )
        verif = TeacherVerification(
            user_id=new_user.id,
            status="PENDING",
            submission_count=1,
            snapshot_json=json.dumps(
                {
                    "full_name": new_user.full_name,
                    "username": new_user.username,
                    "institution": new_user.institution,
                    "department": new_user.department,
                    "subjects": subjects,
                    "qualifications": new_user.qualification,
                }
            ),
        )
        db.add(prof)
        db.add(verif)
        db.flush()
        admin_ids = [
            r[0]
            for r in db.query(User.id)
            .filter(User.role == "admin", User.is_active == True, User.deleted_at.is_(None))
            .all()
        ]
        dispatch_notification(
            db,
            user_ids=admin_ids,
            kind="teacher_application",
            title="New Teacher Verification Application",
            body=f"{new_user.full_name} registered as a teacher and is awaiting verification review.",
            sender_id=new_user.id,
            reference_type="teacher_verification",
            reference_id=verif.id,
            commit=False,
        )
        record_audit_log(
            db,
            actor=new_user,
            action="teacher.registration.submitted",
            target_type="teacher_verification",
            target_id=verif.id,
            decision="PENDING",
            ip_address=ip,
        )

    ttl = settings.VERIFICATION_CODE_EXPIRE_MINUTES
    if verification_required:
        code = _create_single_use_token(
            db,
            user=new_user,
            purpose="email_verification",
            ttl_minutes=ttl,
        )
        try:
            email_service.send_verification_email(
                to_email=new_user.email,
                full_name=new_user.full_name,
                code=code,
                expires_minutes=ttl,
            )
        except EmailServiceNotConfiguredError as exc:
            db.rollback()
            raise HTTPException(status_code=status.HTTP_503_SERVICE_UNAVAILABLE, detail=str(exc))
        except EmailDeliveryError as exc:
            db.rollback()
            raise HTTPException(status_code=status.HTTP_502_BAD_GATEWAY, detail=str(exc))

    db.commit()
    db.refresh(new_user)

    resp = RegisterResponse.model_validate(new_user)
    resp.verification_required = verification_required
    resp.expires_in_minutes = ttl
    resp.message = (
        f"Verification code sent to {new_user.email}. Enter it within {ttl} minutes to activate your account."
        if verification_required
        else "Account registered successfully."
    )
    return resp


@router.post("/verify-email", response_model=Token)
def verify_email(
    payload: VerifyEmailRequest,
    request: Request,
    db: Session = Depends(get_db),
):
    ip = _client_ip(request)
    rate_limiter.check(
        f"verify_email:{ip}:{payload.email}",
        max_requests=8,
        window_seconds=900,
        detail="Too many email verification attempts.",
    )

    user = db.query(User).filter(func.lower(User.email) == payload.email).first()
    if not user:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Invalid or expired verification code.",
        )
    if user.is_verified and user.is_active:
        return _issue_token_payload(db, user)

    token_row = (
        db.query(AuthVerificationToken)
        .filter(
            AuthVerificationToken.user_id == user.id,
            AuthVerificationToken.purpose == "email_verification",
            AuthVerificationToken.used_at.is_(None),
        )
        .order_by(AuthVerificationToken.id.desc())
        .first()
    )
    if not token_row:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="No active verification code found. Request a fresh verification email.",
        )
    if _is_expired(token_row.expires_at):
        token_row.used_at = _utc_now()
        db.commit()
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Verification code has expired. Please request a new code.",
        )

    if not verify_hashed_code(user.email, "email_verification", payload.code, token_row.code_hash):
        token_row.attempt_count = (token_row.attempt_count or 0) + 1
        if token_row.attempt_count >= 5:
            token_row.used_at = _utc_now()
        db.commit()
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Invalid verification code. Please check your inbox and try again.",
        )

    now = _utc_now()
    token_row.used_at = now
    user.is_verified = True
    user.is_active = True
    user.email_verified_at = now

    return _issue_token_payload(db, user)


@router.post("/resend-verification")
def resend_verification(
    payload: ResendVerificationRequest,
    request: Request,
    db: Session = Depends(get_db),
    email_service: EmailDeliveryService = Depends(get_email_service),
):
    ip = _client_ip(request)
    rate_limiter.check(
        f"resend_window:{ip}:{payload.email}",
        max_requests=4,
        window_seconds=600,
        detail="Too many verification email requests.",
    )
    rate_limiter.check_cooldown(
        f"resend_cooldown:{payload.email}",
        cooldown_seconds=settings.RESEND_COOLDOWN_SECONDS,
        detail="Verification email was recently sent.",
    )

    if not email_service.is_configured():
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Email delivery is not configured on the server (configure SMTP_* or RESEND_API_KEY).",
        )

    user = db.query(User).filter(func.lower(User.email) == payload.email).first()
    if user and not user.is_verified:
        ttl = settings.VERIFICATION_CODE_EXPIRE_MINUTES
        code = _create_single_use_token(
            db,
            user=user,
            purpose="email_verification",
            ttl_minutes=ttl,
        )
        try:
            email_service.send_verification_email(
                to_email=user.email,
                full_name=user.full_name,
                code=code,
                expires_minutes=ttl,
            )
        except EmailDeliveryError as exc:
            db.rollback()
            raise HTTPException(status_code=status.HTTP_502_BAD_GATEWAY, detail=str(exc))
        db.commit()

    return {
        "success": True,
        "cooldown_seconds": settings.RESEND_COOLDOWN_SECONDS,
        "message": "If an unverified account exists for that address, a fresh verification code has been dispatched.",
    }


@router.post("/login", response_model=Token)
def login(
    login_in: UserLogin,
    request: Request,
    db: Session = Depends(get_db),
):
    ip = _client_ip(request)
    normalized_email = login_in.email.lower().strip()
    rate_limiter.check(
        f"login:{ip}:{normalized_email}",
        max_requests=10,
        window_seconds=300,
        detail="Too many sign-in attempts.",
    )

    user = db.query(User).filter(func.lower(User.email) == normalized_email).first()
    if not user or user.deleted_at is not None or not verify_password(login_in.password, user.hashed_password):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid email or password. Please check your credentials.",
            headers={"WWW-Authenticate": "Bearer"},
        )

    if _email_verification_required() and not user.is_verified:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail={
                "code": "EMAIL_NOT_VERIFIED",
                "detail": "Please verify your email address before signing in.",
                "email": user.email,
            },
        )

    if not user.is_active:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="This account has been deactivated. Contact support.",
        )

    if getattr(user, "is_suspended", False):
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail=user.suspension_reason or "This account has been suspended by an administrator.",
        )

    return _issue_token_payload(db, user)


@router.post("/refresh", response_model=Token)
def refresh_session(
    payload: RefreshTokenRequest,
    db: Session = Depends(get_db),
):
    try:
        decoded = verify_refresh_token(payload.refresh_token)
        user_id = int(decoded.get("sub"))
    except (JWTError, TypeError, ValueError):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Session expired. Please sign in again.",
        )

    user = db.query(User).filter(User.id == user_id).first()
    if not user or not user.is_active or user.deleted_at is not None or getattr(user, "is_suspended", False):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Session is no longer active. Please sign in again.",
        )
    if _email_verification_required() and not user.is_verified:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Account email is not verified.",
        )

    expected_tv = user.token_version or 1
    token_tv = decoded.get("tv")
    if (expected_tv > 1 or token_tv is not None) and token_tv != expected_tv:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Session revoked. Please sign in again.",
        )

    return _issue_token_payload(db, user)


@router.post("/google", response_model=Token)
def sign_in_with_google(
    req: GoogleSignInRequest,
    request: Request,
    db: Session = Depends(get_db),
    verifier: GoogleOAuthVerifier = Depends(get_google_verifier),
):
    ip = _client_ip(request)
    rate_limiter.check(
        f"google_login:{ip}",
        max_requests=20,
        window_seconds=300,
        detail="Too many Google authentication requests.",
    )

    try:
        claims = verifier.verify_id_token(req.id_token)
    except GoogleAuthNotConfiguredError as exc:
        raise HTTPException(status_code=status.HTTP_503_SERVICE_UNAVAILABLE, detail=str(exc))
    except GoogleTokenInvalidError as exc:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail=str(exc))

    # 1. Existing user already linked with this immutable Google subject ID
    linked_user = db.query(User).filter(User.google_sub == claims.sub).first()
    if linked_user:
        if not linked_user.is_active or linked_user.deleted_at is not None:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="This account has been deactivated. Contact support.",
            )
        if getattr(linked_user, "is_suspended", False):
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail=linked_user.suspension_reason or "This account has been suspended by an administrator.",
            )
        if not linked_user.avatar_url and claims.picture:
            linked_user.avatar_url = claims.picture
        return _issue_token_payload(db, linked_user)

    # 2. Existing user with matching email -> DO NOT duplicate or auto-merge without auth
    existing_email_user = db.query(User).filter(func.lower(User.email) == claims.email).first()
    if existing_email_user:
        if not existing_email_user.is_verified:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail={
                    "code": "EMAIL_VERIFICATION_REQUIRED_BEFORE_LINK",
                    "detail": "An unverified SmartLearn account exists for this email. Verify your email first before linking Google Sign-In.",
                    "email": claims.email,
                },
            )
        if existing_email_user.google_sub and existing_email_user.google_sub != claims.sub:
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail="This account is already linked to a different Google identity.",
            )

        linking_token = create_google_linking_token(claims.sub, claims.email)
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail={
                "code": "ACCOUNT_LINK_REQUIRED",
                "detail": "A verified SmartLearn account already exists for this email. Enter your existing password to link Google Sign-In.",
                "email": claims.email,
                "linking_token": linking_token,
            },
        )

    # 3. Create new verified Google-backed user (strictly student/teacher, never admin)
    requested_role = (req.role or "student").strip().lower()
    if requested_role not in ["student", "teacher"]:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Public Google registration is permitted for 'student' and 'teacher' roles only.",
        )

    now = _utc_now()
    verification_status = "PENDING" if requested_role == "teacher" else "APPROVED"
    new_user = User(
        email=claims.email,
        full_name=claims.full_name,
        google_sub=claims.sub,
        auth_provider="google",
        hashed_password=get_password_hash(f"google-oauth:{secrets.token_urlsafe(32)}"),
        role=requested_role,
        avatar_url=claims.picture,
        preferred_language="en",
        token_version=1,
        is_active=True,
        is_verified=True,
        verification_status=verification_status,
        email_verified_at=now,
    )
    db.add(new_user)
    db.flush()
    if requested_role == "teacher":
        db.add(TeacherProfile(user_id=new_user.id, professional_title="Educator"))
        db.add(TeacherVerification(user_id=new_user.id, status="PENDING", submission_count=1))
    db.commit()
    db.refresh(new_user)
    return _issue_token_payload(db, new_user)


@router.post("/google/link", response_model=Token)
def link_google_account(
    req: GoogleLinkRequest,
    request: Request,
    db: Session = Depends(get_db),
):
    ip = _client_ip(request)
    rate_limiter.check(
        f"google_link:{ip}:{req.email}",
        max_requests=6,
        window_seconds=600,
        detail="Too many account linking attempts.",
    )

    try:
        link_claims = verify_google_linking_token(req.linking_token)
    except JWTError:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Google account linking session expired. Please tap Continue with Google again.",
        )

    token_email = link_claims["email"].lower().strip()
    google_sub = link_claims["sub"]
    if token_email != req.email:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Email does not match the Google account being linked.",
        )

    user = db.query(User).filter(func.lower(User.email) == req.email).first()
    if not user or not verify_password(req.password, user.hashed_password):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Incorrect password for existing SmartLearn account.",
        )
    if not user.is_verified:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Cannot link Google Sign-In until your account email is verified.",
        )
    if not user.is_active:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="This account has been deactivated.",
        )
    if user.google_sub and user.google_sub != google_sub:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="This account is already linked to a different Google account.",
        )

    sub_owner = db.query(User).filter(User.google_sub == google_sub, User.id != user.id).first()
    if sub_owner:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="This Google account is already linked to another SmartLearn user.",
        )

    user.google_sub = google_sub
    user.auth_provider = "linked"
    return _issue_token_payload(db, user)


@router.get("/me", response_model=UserResponse)
def get_me(current_user: User = Depends(get_current_user)):
    return current_user


@router.post("/forgot-password")
def forgot_password(
    payload: ForgotPasswordRequest,
    request: Request,
    db: Session = Depends(get_db),
    email_service: EmailDeliveryService = Depends(get_email_service),
):
    ip = _client_ip(request)
    rate_limiter.check(
        f"forgot_pwd:{ip}",
        max_requests=6,
        window_seconds=900,
        detail="Too many password reset requests.",
    )
    rate_limiter.check_cooldown(
        f"forgot_cooldown:{payload.email}",
        cooldown_seconds=settings.RESEND_COOLDOWN_SECONDS,
        detail="Password reset email was recently requested.",
    )

    if not email_service.is_configured():
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Password recovery email delivery is not configured on the server (configure SMTP_* or RESEND_API_KEY).",
        )

    user = db.query(User).filter(func.lower(User.email) == payload.email).first()
    if user and (user.is_active or user.is_verified):
        ttl = settings.RESET_CODE_EXPIRE_MINUTES
        code = _create_single_use_token(
            db,
            user=user,
            purpose="password_reset",
            ttl_minutes=ttl,
        )
        try:
            email_service.send_password_reset_email(
                to_email=user.email,
                full_name=user.full_name,
                code=code,
                expires_minutes=ttl,
            )
        except EmailDeliveryError as exc:
            db.rollback()
            raise HTTPException(status_code=status.HTTP_502_BAD_GATEWAY, detail=str(exc))
        db.commit()

    return {
        "success": True,
        "message": "If an account exists for that email address, a password reset code has been sent.",
    }


@router.post("/reset-password")
def reset_password(
    payload: ResetPasswordRequest,
    request: Request,
    db: Session = Depends(get_db),
):
    ip = _client_ip(request)
    rate_limiter.check(
        f"reset_pwd:{ip}:{payload.email}",
        max_requests=8,
        window_seconds=900,
        detail="Too many password reset confirmation attempts.",
    )

    user = db.query(User).filter(func.lower(User.email) == payload.email).first()
    if not user:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Invalid or expired password reset code.",
        )

    token_row = (
        db.query(AuthVerificationToken)
        .filter(
            AuthVerificationToken.user_id == user.id,
            AuthVerificationToken.purpose == "password_reset",
            AuthVerificationToken.used_at.is_(None),
        )
        .order_by(AuthVerificationToken.id.desc())
        .first()
    )
    if not token_row:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Invalid or expired password reset code.",
        )
    if _is_expired(token_row.expires_at):
        token_row.used_at = _utc_now()
        db.commit()
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Password reset code has expired. Please request a new code.",
        )

    if not verify_hashed_code(user.email, "password_reset", payload.code, token_row.code_hash):
        token_row.attempt_count = (token_row.attempt_count or 0) + 1
        if token_row.attempt_count >= 5:
            token_row.used_at = _utc_now()
        db.commit()
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Invalid password reset code.",
        )

    now = _utc_now()
    token_row.used_at = now
    user.hashed_password = get_password_hash(payload.new_password)
    user.token_version = (user.token_version or 1) + 1
    if user.auth_provider == "google":
        user.auth_provider = "linked"
    if not user.is_verified:
        user.is_verified = True
        user.is_active = True
        user.email_verified_at = now
    db.commit()

    return {
        "success": True,
        "message": "Your password has been reset. Sign in with your new password.",
    }
