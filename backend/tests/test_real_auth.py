from datetime import datetime, timedelta, timezone
import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app.database.migrate_profile import ensure_profile_schema
from app.database.session import Base, get_db
from app.main import app
from app.models.auth_tokens import AuthVerificationToken
from app.models.course import Course, Enrollment
from app.models.user import User
from app.services.email_service import EmailDeliveryService, get_email_service
from app.services.google_auth_service import (
    GoogleAuthNotConfiguredError,
    GoogleOAuthVerifier,
    GoogleTokenInvalidError,
    VerifiedGoogleClaims,
    get_google_verifier,
)
from app.services.rate_limiter import rate_limiter

SQLALCHEMY_DATABASE_URL = "sqlite:///:memory:"

engine = create_engine(
    SQLALCHEMY_DATABASE_URL,
    connect_args={"check_same_thread": False},
    poolclass=StaticPool,
)
TestingSessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)

Base.metadata.create_all(bind=engine)
ensure_profile_schema(engine)


def override_get_db():
    db = TestingSessionLocal()
    try:
        yield db
    finally:
        db.close()


class _MockEmailDelivery(EmailDeliveryService):
    def __init__(self, configured: bool = True) -> None:
        self._configured = configured
        self.outbox: list[dict] = []

    def is_configured(self) -> bool:
        return self._configured

    def send_verification_email(self, *, to_email: str, full_name: str, code: str, expires_minutes: int) -> None:
        self.outbox.append({"kind": "verify", "to": to_email, "code": code})

    def send_password_reset_email(self, *, to_email: str, full_name: str, code: str, expires_minutes: int) -> None:
        self.outbox.append({"kind": "reset", "to": to_email, "code": code})


class _StubGoogleVerifier(GoogleOAuthVerifier):
    def __init__(self, configured: bool = True) -> None:
        self._configured = configured
        self.tokens: dict[str, VerifiedGoogleClaims] = {}

    def is_configured(self) -> bool:
        return self._configured

    def get_server_client_id(self):
        return "test-web-client.apps.googleusercontent.com" if self._configured else None

    def verify_id_token(self, raw_id_token: str) -> VerifiedGoogleClaims:
        if not self._configured:
            raise GoogleAuthNotConfiguredError("Google OAuth client ID missing.")
        if raw_id_token not in self.tokens:
            raise GoogleTokenInvalidError("Invalid or expired Google credential.")
        return self.tokens[raw_id_token]


@pytest.fixture()
def email_svc():
    return _MockEmailDelivery(configured=True)


@pytest.fixture()
def google_verifier():
    return _StubGoogleVerifier(configured=True)


@pytest.fixture()
def client(email_svc, google_verifier, monkeypatch):
    monkeypatch.setenv("EMAIL_VERIFICATION_REQUIRED", "true")
    rate_limiter.reset()
    prev = app.dependency_overrides.copy()
    app.dependency_overrides[get_db] = override_get_db
    app.dependency_overrides[get_email_service] = lambda: email_svc
    app.dependency_overrides[get_google_verifier] = lambda: google_verifier
    with TestClient(app) as c:
        yield c
    app.dependency_overrides.clear()
    app.dependency_overrides.update(prev)


def test_unconfigured_email_and_google_fail_explicitly(monkeypatch):
    monkeypatch.setenv("EMAIL_VERIFICATION_REQUIRED", "true")
    rate_limiter.reset()
    prev = app.dependency_overrides.copy()
    app.dependency_overrides[get_db] = override_get_db
    app.dependency_overrides[get_email_service] = lambda: _MockEmailDelivery(configured=False)
    app.dependency_overrides[get_google_verifier] = lambda: _StubGoogleVerifier(configured=False)

    with TestClient(app) as c:
        cfg = c.get("/api/v1/auth/google/config").json()
        assert cfg["configured"] is False
        assert cfg["email_delivery_configured"] is False

        reg = c.post(
            "/api/v1/auth/register",
            json={
                "email": "blocked_no_smtp@aau.edu.et",
                "full_name": "Meron Tadesse",
                "password": "Password123!",
                "password_confirm": "Password123!",
                "role": "student",
            },
        )
        assert reg.status_code == 503

        goog = c.post("/api/v1/auth/google", json={"id_token": "anything"})
        assert goog.status_code == 503

    app.dependency_overrides.clear()
    app.dependency_overrides.update(prev)


def test_real_email_registration_verification_expiry_single_use_and_university_domain(
    client: TestClient, email_svc: _MockEmailDelivery
):
    # Accept Ethiopian university email domain & normalize email
    reg = client.post(
        "/api/v1/auth/register",
        json={
            "email": "  Binyam.Kebede@AAU.EDU.ET ",
            "full_name": "Binyam Kebede",
            "password": "StrongPassword!1",
            "password_confirm": "StrongPassword!1",
            "role": "student",
        },
    )
    assert reg.status_code == 201, reg.text
    assert reg.json()["email"] == "binyam.kebede@aau.edu.et"
    assert reg.json()["is_active"] is False
    assert reg.json()["is_verified"] is False
    assert reg.json()["verification_required"] is True

    # Must NOT allow signing in before verifying email ownership
    blocked_login = client.post(
        "/api/v1/auth/login",
        json={"email": "binyam.kebede@aau.edu.et", "password": "StrongPassword!1"},
    )
    assert blocked_login.status_code == 403
    assert blocked_login.json()["detail"]["code"] == "EMAIL_NOT_VERIFIED"

    # Password substring attack MUST be rejected (constant-time PBKDF2 check only)
    bad_substr = client.post(
        "/api/v1/auth/login",
        json={"email": "binyam.kebede@aau.edu.et", "password": "pbkdf2"},
    )
    assert bad_substr.status_code == 401

    # Verify code is stored hashed, not plaintext
    code = email_svc.outbox[-1]["code"]
    db = TestingSessionLocal()
    try:
        user_row = db.query(User).filter(User.email == "binyam.kebede@aau.edu.et").first()
        token_row = db.query(AuthVerificationToken).filter(AuthVerificationToken.user_id == user_row.id).first()
        assert user_row.hashed_password != "StrongPassword!1"
        assert user_row.hashed_password.startswith("pbkdf2:sha256:")
        assert token_row.code_hash != code
    finally:
        db.close()

    # Wrong code rejected
    bad_code = client.post(
        "/api/v1/auth/verify-email",
        json={"email": "binyam.kebede@aau.edu.et", "code": "000000"},
    )
    assert bad_code.status_code == 400

    # Correct code verifies & activates user and issues real session
    ok_verify = client.post(
        "/api/v1/auth/verify-email",
        json={"email": "binyam.kebede@aau.edu.et", "code": code},
    )
    assert ok_verify.status_code == 200, ok_verify.text
    tokens = ok_verify.json()
    assert tokens["user"]["is_verified"] is True
    assert tokens["user"]["is_active"] is True

    # Duplicate normalized email blocked
    dup_reg = client.post(
        "/api/v1/auth/register",
        json={
            "email": "BINYAM.KEBEDE@aau.edu.et",
            "full_name": "Duplicate",
            "password": "StrongPassword!1",
            "password_confirm": "StrongPassword!1",
            "role": "student",
        },
    )
    assert dup_reg.status_code == 400


def test_expired_verification_code_and_resend_cooldown(
    client: TestClient, email_svc: _MockEmailDelivery
):
    reg = client.post(
        "/api/v1/auth/register",
        json={
            "email": "expire_test@gmail.com",
            "full_name": "Abel Hailu",
            "password": "ValidPassword123!",
            "password_confirm": "ValidPassword123!",
            "role": "student",
        },
    )
    assert reg.status_code == 201
    old_code = email_svc.outbox[-1]["code"]

    # Force token expiration in DB
    db = TestingSessionLocal()
    try:
        user_row = db.query(User).filter(User.email == "expire_test@gmail.com").first()
        tok = db.query(AuthVerificationToken).filter(AuthVerificationToken.user_id == user_row.id).first()
        tok.expires_at = datetime.now(timezone.utc) - timedelta(minutes=5)
        db.commit()
    finally:
        db.close()

    expired_res = client.post(
        "/api/v1/auth/verify-email",
        json={"email": "expire_test@gmail.com", "code": old_code},
    )
    assert expired_res.status_code == 400
    assert "expired" in expired_res.json()["detail"].lower()

    # Resend delivers a fresh code; immediate second resend is rate-limited
    resend1 = client.post("/api/v1/auth/resend-verification", json={"email": "expire_test@gmail.com"})
    assert resend1.status_code == 200
    fresh_code = email_svc.outbox[-1]["code"]

    resend2 = client.post("/api/v1/auth/resend-verification", json={"email": "expire_test@gmail.com"})
    assert resend2.status_code == 429

    ok_res = client.post(
        "/api/v1/auth/verify-email",
        json={"email": "expire_test@gmail.com", "code": fresh_code},
    )
    assert ok_res.status_code == 200


def test_forgot_password_reset_non_enumeration_and_refresh(
    client: TestClient, email_svc: _MockEmailDelivery
):
    client.post(
        "/api/v1/auth/register",
        json={
            "email": "recover_me@gmail.com",
            "full_name": "Hanna Solomon",
            "password": "FirstPassword123!",
            "password_confirm": "FirstPassword123!",
            "role": "teacher",
        },
    )
    verify_code = email_svc.outbox[-1]["code"]
    client.post("/api/v1/auth/verify-email", json={"email": "recover_me@gmail.com", "code": verify_code})

    # Non-existent email returns identical safe response without sending email
    outbox_before = len(email_svc.outbox)
    nonexistent = client.post("/api/v1/auth/forgot-password", json={"email": "nobody@unknown.edu"})
    assert nonexistent.status_code == 200
    assert len(email_svc.outbox) == outbox_before

    # Existing email gets reset code
    existing = client.post("/api/v1/auth/forgot-password", json={"email": "recover_me@gmail.com"})
    assert existing.status_code == 200
    assert existing.json()["message"] == nonexistent.json()["message"]
    reset_code = email_svc.outbox[-1]["code"]

    reset_res = client.post(
        "/api/v1/auth/reset-password",
        json={
            "email": "recover_me@gmail.com",
            "code": reset_code,
            "new_password": "NewPassword456!",
            "new_password_confirm": "NewPassword456!",
        },
    )
    assert reset_res.status_code == 200

    # Code is single-use: replaying it fails
    replay = client.post(
        "/api/v1/auth/reset-password",
        json={
            "email": "recover_me@gmail.com",
            "code": reset_code,
            "new_password": "ThirdPassword789!",
            "new_password_confirm": "ThirdPassword789!",
        },
    )
    assert replay.status_code == 400

    # Old password fails, new password succeeds, and refresh token rotates session
    assert client.post(
        "/api/v1/auth/login",
        json={"email": "recover_me@gmail.com", "password": "FirstPassword123!"},
    ).status_code == 401

    login_ok = client.post(
        "/api/v1/auth/login",
        json={"email": "recover_me@gmail.com", "password": "NewPassword456!"},
    )
    assert login_ok.status_code == 200
    refreshed = client.post(
        "/api/v1/auth/refresh",
        json={"refresh_token": login_ok.json()["refresh_token"]},
    )
    assert refreshed.status_code == 200
    assert "access_token" in refreshed.json()


def test_google_signin_verification_account_linking_and_unverified_protection(
    client: TestClient,
    email_svc: _MockEmailDelivery,
    google_verifier: _StubGoogleVerifier,
):
    # 1. Google Sign-In creates a new verified student user
    google_verifier.tokens["tok_new_google"] = VerifiedGoogleClaims(
        sub="google-sub-1001",
        email="rahel.google@gmail.com",
        email_verified=True,
        full_name="Rahel Girma",
    )
    g1 = client.post("/api/v1/auth/google", json={"id_token": "tok_new_google", "role": "student"})
    assert g1.status_code == 200, g1.text
    g1_data = g1.json()
    assert g1_data["user"]["email"] == "rahel.google@gmail.com"
    assert g1_data["user"]["auth_provider"] == "google"
    assert g1_data["user"]["is_verified"] is True

    # Signing in again with same Google account retrieves same user ID (no duplicate)
    g2 = client.post("/api/v1/auth/google", json={"id_token": "tok_new_google"})
    assert g2.status_code == 200
    assert g2.json()["user_id"] == g1_data["user_id"]

    # 2. Cannot link/merge Google into an UNVERIFIED email account
    client.post(
        "/api/v1/auth/register",
        json={
            "email": "unverified_victim@gmail.com",
            "full_name": "Unverified User",
            "password": "Password123!",
            "password_confirm": "Password123!",
            "role": "student",
        },
    )
    google_verifier.tokens["tok_unverified_target"] = VerifiedGoogleClaims(
        sub="google-sub-unverified",
        email="unverified_victim@gmail.com",
        email_verified=True,
        full_name="Attacker Name",
    )
    blocked_merge = client.post("/api/v1/auth/google", json={"id_token": "tok_unverified_target"})
    assert blocked_merge.status_code == 403
    assert blocked_merge.json()["detail"]["code"] == "EMAIL_VERIFICATION_REQUIRED_BEFORE_LINK"

    # 3. Verified email/password user retains enrollments/XP/role after authenticated Google linking
    client.post(
        "/api/v1/auth/register",
        json={
            "email": "existing_teacher@aau.edu.et",
            "full_name": "Dr. Yohannes",
            "password": "TeacherPass123!",
            "password_confirm": "TeacherPass123!",
            "role": "teacher",
        },
    )
    t_code = email_svc.outbox[-1]["code"]
    ver_res = client.post("/api/v1/auth/verify-email", json={"email": "existing_teacher@aau.edu.et", "code": t_code})
    teacher_id = ver_res.json()["user_id"]

    db = TestingSessionLocal()
    try:
        c = Course(title="Linear Algebra", description="AAU", teacher_id=teacher_id, level="Intermediate")
        db.add(c)
        db.flush()
        db.add(Enrollment(student_id=teacher_id, course_id=c.id, progress_percentage=75.0))
        u = db.query(User).filter(User.id == teacher_id).first()
        u.xp_points = 420
        db.commit()
    finally:
        db.close()

    google_verifier.tokens["tok_existing_teacher"] = VerifiedGoogleClaims(
        sub="google-sub-teacher-99",
        email="existing_teacher@aau.edu.et",
        email_verified=True,
        full_name="Dr. Yohannes",
    )
    conflict = client.post("/api/v1/auth/google", json={"id_token": "tok_existing_teacher"})
    assert conflict.status_code == 409
    detail = conflict.json()["detail"]
    assert detail["code"] == "ACCOUNT_LINK_REQUIRED"
    linking_token = detail["linking_token"]

    # Wrong password rejected before linking
    bad_link = client.post(
        "/api/v1/auth/google/link",
        json={"email": "existing_teacher@aau.edu.et", "password": "WrongPassword!", "linking_token": linking_token},
    )
    assert bad_link.status_code == 401

    # Valid password links Google account while preserving role, XP, and enrollments
    ok_link = client.post(
        "/api/v1/auth/google/link",
        json={"email": "existing_teacher@aau.edu.et", "password": "TeacherPass123!", "linking_token": linking_token},
    )
    assert ok_link.status_code == 200, ok_link.text
    linked_user = ok_link.json()["user"]
    assert linked_user["id"] == teacher_id
    assert linked_user["role"] == "teacher"
    assert linked_user["xp_points"] == 420
    assert linked_user["auth_provider"] == "linked"

    # Subsequent Google Sign-In works directly without asking password again
    g3 = client.post("/api/v1/auth/google", json={"id_token": "tok_existing_teacher"})
    assert g3.status_code == 200
    assert g3.json()["user_id"] == teacher_id


def test_real_google_verifier_library_checks_issuer_audience_and_email_verified(monkeypatch):
    from google.oauth2 import id_token as google_id_token

    verifier = GoogleOAuthVerifier()
    monkeypatch.setenv("GOOGLE_WEB_CLIENT_ID", "expected-web-client.apps.googleusercontent.com")

    # 1. Valid claims pass
    monkeypatch.setattr(
        google_id_token,
        "verify_oauth2_token",
        lambda tok, req, audience=None: {
            "iss": "https://accounts.google.com",
            "aud": "expected-web-client.apps.googleusercontent.com",
            "sub": "1122334455",
            "email": "Abebe@Gmail.com",
            "email_verified": True,
            "name": "Abebe",
        },
    )
    claims = verifier.verify_id_token("valid.jwt.token")
    assert claims.email == "abebe@gmail.com"
    assert claims.sub == "1122334455"

    # 2. Wrong audience fails
    monkeypatch.setattr(
        google_id_token,
        "verify_oauth2_token",
        lambda tok, req, audience=None: {
            "iss": "https://accounts.google.com",
            "aud": "other-evil-client.apps.googleusercontent.com",
            "sub": "1122334455",
            "email": "abebe@gmail.com",
            "email_verified": True,
        },
    )
    with pytest.raises(GoogleTokenInvalidError):
        verifier.verify_id_token("wrong.aud.token")

    # 3. Unverified email fails
    monkeypatch.setattr(
        google_id_token,
        "verify_oauth2_token",
        lambda tok, req, audience=None: {
            "iss": "https://accounts.google.com",
            "aud": "expected-web-client.apps.googleusercontent.com",
            "sub": "1122334455",
            "email": "abebe@gmail.com",
            "email_verified": False,
        },
    )
    with pytest.raises(GoogleTokenInvalidError):
        verifier.verify_id_token("unverified.token")


def test_local_registration_without_verification_when_disabled(monkeypatch):
    monkeypatch.setenv("EMAIL_VERIFICATION_REQUIRED", "false")
    rate_limiter.reset()
    prev = app.dependency_overrides.copy()
    app.dependency_overrides[get_db] = override_get_db
    app.dependency_overrides[get_email_service] = lambda: _MockEmailDelivery(configured=False)
    app.dependency_overrides[get_google_verifier] = lambda: _StubGoogleVerifier(configured=False)

    with TestClient(app) as c:
        reg = c.post(
            "/api/v1/auth/register",
            json={
                "email": "local_direct_reg@gmail.com",
                "full_name": "Hana Tesfaye",
                "password": "LocalPassword123!",
                "password_confirm": "LocalPassword123!",
                "role": "student",
            },
        )
        assert reg.status_code == 201, reg.text
        data = reg.json()
        assert data["verification_required"] is False
        assert data["is_verified"] is True
        assert data["is_active"] is True

        login_res = c.post(
            "/api/v1/auth/login",
            json={
                "email": "local_direct_reg@gmail.com",
                "password": "LocalPassword123!",
            },
        )
        assert login_res.status_code == 200, login_res.text
        assert login_res.json()["access_token"]

    app.dependency_overrides.clear()
    app.dependency_overrides.update(prev)
