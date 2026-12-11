from typing import List, Optional

from fastapi import Depends, HTTPException, status
from fastapi.security import OAuth2PasswordBearer
from sqlalchemy.orm import Session

from app.core.config import settings
from app.database.session import get_db
from app.models.course import Course, CourseAssignment, Enrollment
from app.models.user import User
from app.schemas.user import TokenPayload
from app.services.security import JWTError, jwt

oauth2_scheme = OAuth2PasswordBearer(tokenUrl=f"{settings.API_V1_STR}/auth/login")
oauth2_scheme_optional = OAuth2PasswordBearer(tokenUrl=f"{settings.API_V1_STR}/auth/login", auto_error=False)


def _resolve_user_from_token(db: Session, token: str) -> User:
    credentials_exception = HTTPException(
        status_code=status.HTTP_401_UNAUTHORIZED,
        detail="Could not validate credentials",
        headers={"WWW-Authenticate": "Bearer"},
    )
    try:
        payload = jwt.decode(token, settings.SECRET_KEY, algorithms=[settings.ALGORITHM])
        user_id: str = payload.get("sub")
        if user_id is None:
            raise credentials_exception
        token_data = TokenPayload(sub=user_id, role=payload.get("role"))
    except JWTError:
        raise credentials_exception

    user = db.query(User).filter(User.id == int(token_data.sub)).first()
    if user is None or user.deleted_at is not None:
        raise credentials_exception
    if not user.is_active:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Inactive user account")
    if getattr(user, "is_suspended", False):
        reason = getattr(user, "suspension_reason", None) or "Account suspended by administrator."
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail=reason)

    expected_tv = user.token_version or 1
    token_tv = payload.get("tv")
    if (expected_tv > 1 or token_tv is not None) and token_tv != expected_tv:
        raise credentials_exception

    return user


def get_current_user(db: Session = Depends(get_db), token: str = Depends(oauth2_scheme)) -> User:
    return _resolve_user_from_token(db, token)


def get_current_user_optional(
    db: Session = Depends(get_db),
    token: Optional[str] = Depends(oauth2_scheme_optional),
) -> Optional[User]:
    if not token:
        return None
    try:
        return _resolve_user_from_token(db, token)
    except HTTPException:
        return None


def get_current_active_admin(current_user: User = Depends(get_current_user)) -> User:
    if current_user.role != "admin":
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Administrator privileges required",
        )
    return current_user


def is_teacher_approved(user: User) -> bool:
    return user.role == "teacher" and (getattr(user, "verification_status", "APPROVED") or "").upper() == "APPROVED"


def get_current_approved_teacher(current_user: User = Depends(get_current_user)) -> User:
    if current_user.role != "teacher":
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Teacher privileges required",
        )
    v_status = (getattr(current_user, "verification_status", "APPROVED") or "PENDING").upper()
    if v_status != "APPROVED":
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail=f"Teacher account is {v_status}. Administrator approval is required before performing teaching actions.",
        )
    return current_user


def get_current_approved_teacher_or_admin(current_user: User = Depends(get_current_user)) -> User:
    if current_user.role == "admin":
        return current_user
    if current_user.role == "teacher":
        v_status = (getattr(current_user, "verification_status", "APPROVED") or "PENDING").upper()
        if v_status != "APPROVED":
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail=f"Teacher account is {v_status}. Administrator approval is required.",
            )
        return current_user
    raise HTTPException(
        status_code=status.HTTP_403_FORBIDDEN,
        detail="Approved Teacher or Administrator privileges required",
    )


def get_current_active_teacher_or_admin(current_user: User = Depends(get_current_user)) -> User:
    """Requires admin or an approved teacher (deny-by-default for pending/rejected teachers)."""
    return get_current_approved_teacher_or_admin(current_user)


def get_teacher_assigned_course_ids(db: Session, teacher_id: int) -> List[int]:
    direct_ids = {
        r[0]
        for r in db.query(Course.id)
        .filter(Course.teacher_id == teacher_id, Course.deleted_at.is_(None))
        .all()
    }
    assigned_ids = {
        r[0]
        for r in db.query(CourseAssignment.course_id)
        .join(Course, Course.id == CourseAssignment.course_id)
        .filter(
            CourseAssignment.teacher_id == teacher_id,
            CourseAssignment.is_active == True,
            Course.deleted_at.is_(None),
        )
        .all()
    }
    return sorted(direct_ids | assigned_ids)


def is_teacher_assigned_to_course(db: Session, teacher_id: int, course_id: int) -> bool:
    course = db.query(Course).filter(Course.id == course_id, Course.deleted_at.is_(None)).first()
    if not course:
        return False
    if course.teacher_id == teacher_id:
        return True
    assignment = (
        db.query(CourseAssignment)
        .filter(
            CourseAssignment.course_id == course_id,
            CourseAssignment.teacher_id == teacher_id,
            CourseAssignment.is_active == True,
        )
        .first()
    )
    return assignment is not None


def is_student_enrolled_in_course(db: Session, student_id: int, course_id: int) -> bool:
    enrollment = (
        db.query(Enrollment)
        .filter(
            Enrollment.student_id == student_id,
            Enrollment.course_id == course_id,
            Enrollment.status != "removed",
        )
        .first()
    )
    return enrollment is not None


def require_course_teacher_or_admin(db: Session, course_id: int, user: User) -> Course:
    course = db.query(Course).filter(Course.id == course_id, Course.deleted_at.is_(None)).first()
    if not course:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Course not found")
    if user.role == "admin":
        return course
    if user.role == "teacher" and is_teacher_approved(user) and is_teacher_assigned_to_course(db, user.id, course_id):
        return course
    raise HTTPException(
        status_code=status.HTTP_403_FORBIDDEN,
        detail="You are not authorized to manage or teach this course.",
    )
