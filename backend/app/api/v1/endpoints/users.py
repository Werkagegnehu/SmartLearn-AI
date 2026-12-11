import os
import re
import uuid
from datetime import datetime
from typing import List, Optional

from PIL import Image
from fastapi import APIRouter, Depends, File, HTTPException, UploadFile, status
from fastapi.responses import FileResponse
from sqlalchemy.orm import Session

from app.api.deps import get_current_active_admin, get_current_user
from app.database.session import get_db
from app.models.academic import AcademicCourseGrade, AcademicSemester
from app.models.ai import AiAttachment, AiConversation, AiMessage
from app.models.auth_tokens import AuthVerificationToken
from app.models.messaging import (
    AbuseReport,
    ChatAttachment,
    ChatMessage,
    Conversation,
    ConversationParticipant,
    InAppNotification,
    UserBlock,
)
from app.models.analytics import Achievement, DailyStudyMetric, StudySession, TopicPerformance
from app.models.course import Course, Enrollment, LessonProgress
from app.models.document import Document, DocumentBookmark, DocumentReadingProgress
from app.models.quiz import Quiz, QuizAttempt
from app.models.study import FlashcardDeck, StudyTask
from app.models.user import User
from app.models.video import Video, VideoBookmark, VideoProgress
from app.schemas.user import (
    ChangePasswordRequest,
    DeleteAccountRequest,
    EnrolledCourseSummary,
    FullProfileResponse,
    ProfileAchievementResponse,
    ProfileCompletionResponse,
    ProfileStatsResponse,
    ProfileUpdateRequest,
    SessionStatusResponse,
    UserPreferencesUpdate,
    UserResponse,
)
from app.services.security import (
    create_access_token,
    create_refresh_token,
    get_password_hash,
    verify_password,
)

router = APIRouter()

BASE_DIR = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
AVATARS_DIR = os.path.join(BASE_DIR, "uploads", "avatars")
os.makedirs(AVATARS_DIR, exist_ok=True)

MAX_AVATAR_BYTES = 5 * 1024 * 1024  # 5 MB
ALLOWED_AVATAR_EXTENSIONS = {".jpg", ".jpeg", ".png", ".webp"}
ALLOWED_PIL_FORMATS = {"JPEG", "PNG", "WEBP"}
SAFE_AVATAR_NAME_RE = re.compile(r"^[a-zA-Z0-9_-]+\.(jpg|jpeg|png|webp)$")


def _remove_local_avatar(avatar_url: Optional[str]) -> None:
    if not avatar_url:
        return
    filename = os.path.basename(avatar_url)
    if not SAFE_AVATAR_NAME_RE.match(filename):
        return
    candidate = os.path.join(AVATARS_DIR, filename)
    if os.path.isfile(candidate):
        try:
            os.remove(candidate)
        except OSError:
            pass


def _compute_real_gpa(db: Session, user_id: int) -> tuple[Optional[float], float, int]:
    semesters = db.query(AcademicSemester).filter(AcademicSemester.student_id == user_id).all()
    if not semesters:
        return None, 0.0, 0

    grades = (
        db.query(AcademicCourseGrade)
        .join(AcademicSemester, AcademicCourseGrade.semester_id == AcademicSemester.id)
        .filter(AcademicSemester.student_id == user_id)
        .all()
    )

    if grades:
        total_credits = sum(float(g.credit_hours or 0.0) for g in grades)
        if total_credits > 0:
            total_points = sum(float(g.grade_point or 0.0) * float(g.credit_hours or 0.0) for g in grades)
            return round(total_points / total_credits, 2), round(total_credits, 1), len(semesters)

    sem_credits = sum(float(s.total_credits or 0.0) for s in semesters)
    if sem_credits > 0:
        weighted = sum(float(s.gpa or 0.0) * float(s.total_credits or 0.0) for s in semesters)
        return round(weighted / sem_credits, 2), round(sem_credits, 1), len(semesters)

    avg_gpa = sum(float(s.gpa or 0.0) for s in semesters) / len(semesters)
    return round(avg_gpa, 2), 0.0, len(semesters)


def _compute_completion(user: User) -> ProfileCompletionResponse:
    checks = [
        ("Full Name", bool(user.full_name and user.full_name.strip())),
        ("Username", bool(user.username and user.username.strip())),
        ("Profile Photo", bool(user.avatar_url and user.avatar_url.strip())),
        ("Bio", bool(user.bio and user.bio.strip())),
        ("Institution", bool(user.institution and user.institution.strip())),
        ("Education Level", bool(user.education_level and user.education_level.strip())),
        (
            "Qualification" if user.role == "teacher" else "Year / Grade",
            bool(
                (user.qualification if user.role == "teacher" else user.grade_or_year)
                and (user.qualification if user.role == "teacher" else user.grade_or_year).strip()
            ),
        ),
        ("Department / Stream", bool(user.department and user.department.strip())),
        ("Learning Goals", bool(user.learning_goals and user.learning_goals.strip())),
    ]
    completed = sum(1 for _, ok in checks if ok)
    total = len(checks)
    missing = [label for label, ok in checks if not ok]
    percentage = int(round((completed / total) * 100)) if total else 0
    return ProfileCompletionResponse(
        percentage=percentage,
        completed_fields=completed,
        total_fields=total,
        missing_fields=missing,
    )


def _build_full_profile(db: Session, user: User) -> FullProfileResponse:
    gpa, completed_credits, semesters_count = _compute_real_gpa(db, user.id)

    enrollments = db.query(Enrollment).filter(Enrollment.student_id == user.id).all()
    enrolled_courses: List[EnrolledCourseSummary] = []
    for e in enrollments:
        if e.subject_id and e.subject:
            enrolled_courses.append(
                EnrolledCourseSummary(
                    id=e.subject.id,
                    type="subject",
                    title=e.subject.name,
                    code_or_level=e.subject.grade_level or e.subject.code,
                    progress_percentage=round(float(e.progress_percentage or 0.0), 1),
                    is_completed=bool(e.is_completed),
                )
            )
        elif e.university_course_id and e.university_course:
            enrolled_courses.append(
                EnrolledCourseSummary(
                    id=e.university_course.id,
                    type="university_course",
                    title=e.university_course.course_title,
                    code_or_level=e.university_course.course_code,
                    progress_percentage=round(float(e.progress_percentage or 0.0), 1),
                    is_completed=bool(e.is_completed),
                )
            )
        elif e.course_id and e.course:
            enrolled_courses.append(
                EnrolledCourseSummary(
                    id=e.course.id,
                    type="course",
                    title=e.course.title,
                    code_or_level=e.course.level,
                    progress_percentage=round(float(e.progress_percentage or 0.0), 1),
                    is_completed=bool(e.is_completed),
                )
            )

    completed_lessons = (
        db.query(LessonProgress)
        .filter(LessonProgress.student_id == user.id, LessonProgress.is_completed == True)
        .count()
        + db.query(VideoProgress)
        .filter(VideoProgress.student_id == user.id, VideoProgress.is_completed == True)
        .count()
    )

    sessions = db.query(StudySession).filter(StudySession.user_id == user.id).all()
    lesson_watched = db.query(LessonProgress).filter(LessonProgress.student_id == user.id).all()
    video_watched = db.query(VideoProgress).filter(VideoProgress.student_id == user.id).all()

    session_hours = sum(int(s.duration_minutes or 0) for s in sessions) / 60.0
    watched_hours = (
        sum(int(lp.watched_seconds or 0) for lp in lesson_watched)
        + sum(int(vp.current_position_seconds or 0) for vp in video_watched)
    ) / 3600.0
    total_study_hours = round(max(float(user.total_study_hours or 0.0), session_hours + watched_hours), 1)

    xp_points = int(user.xp_points or 0)
    study_streak = int(user.study_streak or 0)
    level = max(1, xp_points // 500 + 1)

    quiz_attempts = db.query(QuizAttempt).filter(QuizAttempt.student_id == user.id).all()
    high_score_quiz = any(
        (a.percentage or 0.0) >= 80.0 or bool(a.is_passed) for a in quiz_attempts
    )

    ai_conv_count = db.query(AiConversation).filter(AiConversation.student_id == user.id).count()
    ai_msg_count = (
        db.query(AiMessage)
        .join(AiConversation, AiMessage.conversation_id == AiConversation.id)
        .filter(AiConversation.student_id == user.id, AiMessage.role == "user")
        .count()
    )

    completion = _compute_completion(user)

    db_achievements = {
        a.badge_key: a
        for a in db.query(Achievement).filter(Achievement.user_id == user.id).all()
    }

    achievement_specs = [
        (
            "first_step",
            "First Step",
            "Completed your first lesson or video",
            "school",
            completed_lessons >= 1,
            50,
        ),
        (
            "course_explorer",
            "Course Explorer",
            "Enrolled in your first course or curriculum subject",
            "auto_stories",
            len(enrolled_courses) >= 1,
            75,
        ),
        (
            "streak_7",
            "7-Day Consistency",
            "Maintained a 7-day learning streak",
            "local_fire_department",
            study_streak >= 7,
            150,
        ),
        (
            "quiz_achiever",
            "Quiz Achiever",
            "Scored 80%+ or passed a practice quiz",
            "emoji_events",
            high_score_quiz,
            200,
        ),
        (
            "deep_focus",
            "Deep Focus",
            "Logged at least 5 study hours or 5 focus sessions",
            "timer",
            total_study_hours >= 5.0 or len(sessions) >= 5,
            250,
        ),
        (
            "academic_planner",
            "Academic Planner",
            "Recorded semester courses for GPA tracking",
            "calculate",
            semesters_count >= 1,
            100,
        ),
        (
            "ai_scholar",
            "AI Study Partner",
            "Asked at least 3 questions in AI Tutor",
            "psychology",
            ai_msg_count >= 3 or ai_conv_count >= 2,
            150,
        ),
        (
            "profile_complete",
            "Verified Scholar",
            "Completed 100% of your SmartLearn profile",
            "verified",
            completion.percentage == 100,
            100,
        ),
    ]

    achievements: List[ProfileAchievementResponse] = []
    for key, title, desc, icon_name, condition_met, reward in achievement_specs:
        earned_row = db_achievements.get(key)
        unlocked = bool(condition_met or earned_row is not None)
        achievements.append(
            ProfileAchievementResponse(
                badge_key=key,
                title=earned_row.title if earned_row else title,
                description=earned_row.description if earned_row else desc,
                icon_name=earned_row.icon_name if earned_row else icon_name,
                is_unlocked=unlocked,
                xp_reward=reward,
                earned_at=earned_row.earned_at if earned_row else None,
            )
        )

    return FullProfileResponse(
        user=UserResponse.model_validate(user),
        stats=ProfileStatsResponse(
            gpa=gpa,
            completed_credits=completed_credits,
            semesters_count=semesters_count,
            total_study_hours=total_study_hours,
            study_streak=study_streak,
            xp_points=xp_points,
            level=level,
            completed_lessons=completed_lessons,
            quizzes_completed=len(quiz_attempts),
            enrolled_courses_count=len(enrolled_courses),
        ),
        enrolled_courses=enrolled_courses,
        profile_completion=completion,
        achievements=achievements,
    )


@router.get("/avatars/{filename}")
def get_avatar_file(filename: str):
    if not SAFE_AVATAR_NAME_RE.match(filename):
        raise HTTPException(status_code=404, detail="Avatar not found")
    file_path = os.path.join(AVATARS_DIR, filename)
    if not os.path.isfile(file_path):
        raise HTTPException(status_code=404, detail="Avatar not found")
    ext = os.path.splitext(filename)[1].lower()
    media_type = "image/png" if ext == ".png" else ("image/webp" if ext == ".webp" else "image/jpeg")
    return FileResponse(file_path, media_type=media_type)


@router.get("/me/profile", response_model=FullProfileResponse)
def get_my_profile(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    return _build_full_profile(db, current_user)


@router.patch("/me/profile", response_model=FullProfileResponse)
def update_my_profile(
    profile_in: ProfileUpdateRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    if profile_in.username is not None:
        conflict = (
            db.query(User)
            .filter(User.username == profile_in.username, User.id != current_user.id)
            .first()
        )
        if conflict:
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail="This username is already taken. Please choose another one.",
            )

    current_user.full_name = profile_in.full_name
    current_user.username = profile_in.username
    current_user.bio = profile_in.bio
    current_user.phone = profile_in.phone
    current_user.institution = profile_in.institution
    current_user.education_level = profile_in.education_level
    current_user.grade_or_year = profile_in.grade_or_year
    current_user.department = profile_in.department
    current_user.qualification = profile_in.qualification
    current_user.learning_goals = profile_in.learning_goals
    current_user.updated_at = datetime.utcnow()

    db.commit()
    db.refresh(current_user)
    return _build_full_profile(db, current_user)


@router.post("/me/avatar")
def upload_my_avatar(
    file: UploadFile = File(...),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    original_name = os.path.basename(file.filename or "avatar.jpg")
    ext = os.path.splitext(original_name)[1].lower()
    if ext not in ALLOWED_AVATAR_EXTENSIONS:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Invalid image format. Allowed formats: JPG, JPEG, PNG, WEBP.",
        )

    contents = file.file.read()
    if len(contents) == 0:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Uploaded image file is empty.")
    if len(contents) > MAX_AVATAR_BYTES:
        raise HTTPException(
            status_code=status.HTTP_413_REQUEST_ENTITY_TOO_LARGE,
            detail="Profile photo exceeds maximum allowed size of 5 MB.",
        )

    stored_filename = f"u{current_user.id}_{uuid.uuid4().hex[:16]}{ext}"
    stored_path = os.path.join(AVATARS_DIR, stored_filename)
    with open(stored_path, "wb") as out_file:
        out_file.write(contents)

    try:
        with Image.open(stored_path) as img:
            img.verify()
            if img.format not in ALLOWED_PIL_FORMATS:
                raise ValueError("Unsupported image bytes")
    except Exception:
        if os.path.exists(stored_path):
            os.remove(stored_path)
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Uploaded file is not a valid JPG, PNG, or WEBP image.",
        )

    old_url = current_user.avatar_url
    current_user.avatar_url = f"/api/v1/users/avatars/{stored_filename}"
    current_user.updated_at = datetime.utcnow()
    db.commit()
    db.refresh(current_user)

    _remove_local_avatar(old_url)

    return {
        "avatar_url": current_user.avatar_url,
        "user": UserResponse.model_validate(current_user),
    }


@router.delete("/me/avatar")
def remove_my_avatar(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    old_url = current_user.avatar_url
    current_user.avatar_url = None
    current_user.updated_at = datetime.utcnow()
    db.commit()
    db.refresh(current_user)

    _remove_local_avatar(old_url)

    return {
        "avatar_url": None,
        "user": UserResponse.model_validate(current_user),
    }


@router.get("/me/preferences", response_model=UserResponse)
def get_my_preferences(current_user: User = Depends(get_current_user)):
    return current_user


@router.patch("/me/preferences", response_model=UserResponse)
def update_my_preferences(
    prefs_in: UserPreferencesUpdate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    if prefs_in.preferred_language is not None:
        current_user.preferred_language = prefs_in.preferred_language
    if prefs_in.theme_mode is not None:
        current_user.theme_mode = prefs_in.theme_mode
    if prefs_in.profile_visibility is not None:
        current_user.profile_visibility = prefs_in.profile_visibility
    if prefs_in.notify_study_reminders is not None:
        current_user.notify_study_reminders = prefs_in.notify_study_reminders
    if prefs_in.notify_quiz_reminders is not None:
        current_user.notify_quiz_reminders = prefs_in.notify_quiz_reminders
    if prefs_in.notify_learning_updates is not None:
        current_user.notify_learning_updates = prefs_in.notify_learning_updates
    if prefs_in.allow_email_discovery is not None:
        current_user.allow_email_discovery = prefs_in.allow_email_discovery
    if prefs_in.allow_phone_discovery is not None:
        current_user.allow_phone_discovery = prefs_in.allow_phone_discovery
    if prefs_in.allow_message_requests is not None:
        current_user.allow_message_requests = prefs_in.allow_message_requests
    if prefs_in.show_online_status is not None:
        current_user.show_online_status = prefs_in.show_online_status
    if prefs_in.notify_messages is not None:
        current_user.notify_messages = prefs_in.notify_messages

    current_user.updated_at = datetime.utcnow()
    db.commit()
    db.refresh(current_user)
    return current_user


@router.post("/me/change-password")
def change_my_password(
    req: ChangePasswordRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    if not verify_password(req.current_password, current_user.hashed_password):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Current password is incorrect.",
        )
    if req.current_password == req.new_password:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="New password must be different from your current password.",
        )

    current_user.hashed_password = get_password_hash(req.new_password)
    current_user.token_version = (current_user.token_version or 1) + 1
    current_user.updated_at = datetime.utcnow()
    db.commit()
    db.refresh(current_user)

    tv = current_user.token_version
    return {
        "status": "success",
        "message": "Password updated successfully.",
        "token_version": tv,
        "access_token": create_access_token(subject=current_user.id, role=current_user.role, token_version=tv),
        "refresh_token": create_refresh_token(subject=current_user.id, role=current_user.role, token_version=tv),
    }


@router.get("/me/sessions", response_model=SessionStatusResponse)
def get_my_session_status(current_user: User = Depends(get_current_user)):
    return SessionStatusResponse(
        user_id=current_user.id,
        email=current_user.email,
        role=current_user.role,
        token_version=current_user.token_version or 1,
        last_active=current_user.last_active,
        created_at=current_user.created_at,
    )


@router.post("/me/sessions/revoke-others")
def revoke_other_sessions(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    current_user.token_version = (current_user.token_version or 1) + 1
    current_user.last_active = datetime.utcnow()
    db.commit()
    db.refresh(current_user)

    tv = current_user.token_version
    return {
        "status": "success",
        "message": "All other active sessions have been signed out.",
        "token_version": tv,
        "access_token": create_access_token(subject=current_user.id, role=current_user.role, token_version=tv),
        "refresh_token": create_refresh_token(subject=current_user.id, role=current_user.role, token_version=tv),
    }


@router.delete("/me")
def delete_my_account(
    req: DeleteAccountRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    if req.confirmation.strip().upper() != "DELETE":
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Please type DELETE to confirm permanent account deletion.",
        )
    if not verify_password(req.password, current_user.hashed_password):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Incorrect password. Account deletion cancelled.",
        )

    uid = current_user.id
    avatar_to_remove = current_user.avatar_url

    # Clean up dependent records safely in foreign-key order
    for sem in db.query(AcademicSemester).filter(AcademicSemester.student_id == uid).all():
        db.delete(sem)

    db.query(AuthVerificationToken).filter(AuthVerificationToken.user_id == uid).delete(synchronize_session=False)

    # Clean up Student & Teacher Connect messaging records safely
    db.query(InAppNotification).filter(InAppNotification.user_id == uid).delete(synchronize_session=False)
    db.query(InAppNotification).filter(InAppNotification.sender_id == uid).update({InAppNotification.sender_id: None}, synchronize_session=False)
    db.query(UserBlock).filter((UserBlock.blocker_id == uid) | (UserBlock.blocked_id == uid)).delete(synchronize_session=False)
    db.query(AbuseReport).filter((AbuseReport.reporter_id == uid) | (AbuseReport.reported_user_id == uid)).delete(synchronize_session=False)
    db.query(ChatAttachment).filter(ChatAttachment.uploader_id == uid).delete(synchronize_session=False)
    db.query(ChatMessage).filter(ChatMessage.forwarded_from_user_id == uid).update({ChatMessage.forwarded_from_user_id: None}, synchronize_session=False)
    db.query(ChatMessage).filter(ChatMessage.sender_id == uid).delete(synchronize_session=False)
    db.query(ConversationParticipant).filter(ConversationParticipant.user_id == uid).delete(synchronize_session=False)
    for conv in db.query(Conversation).filter(Conversation.created_by_id == uid).all():
        remaining_part = db.query(ConversationParticipant).filter(ConversationParticipant.conversation_id == conv.id).first()
        if remaining_part:
            conv.created_by_id = remaining_part.user_id
        else:
            db.delete(conv)

    db.query(AiAttachment).filter(AiAttachment.student_id == uid).delete(synchronize_session=False)
    for conv in db.query(AiConversation).filter(AiConversation.student_id == uid).all():
        db.delete(conv)

    db.query(StudySession).filter(StudySession.user_id == uid).delete(synchronize_session=False)
    db.query(DailyStudyMetric).filter(DailyStudyMetric.user_id == uid).delete(synchronize_session=False)
    db.query(TopicPerformance).filter(TopicPerformance.user_id == uid).delete(synchronize_session=False)
    db.query(Achievement).filter(Achievement.user_id == uid).delete(synchronize_session=False)

    db.query(LessonProgress).filter(LessonProgress.student_id == uid).delete(synchronize_session=False)
    db.query(Enrollment).filter(Enrollment.student_id == uid).delete(synchronize_session=False)
    db.query(DocumentReadingProgress).filter(DocumentReadingProgress.student_id == uid).delete(synchronize_session=False)
    db.query(DocumentBookmark).filter(DocumentBookmark.student_id == uid).delete(synchronize_session=False)
    db.query(Document).filter(Document.uploader_id == uid).update({Document.uploader_id: None}, synchronize_session=False)

    for attempt in db.query(QuizAttempt).filter(QuizAttempt.student_id == uid).all():
        db.delete(attempt)

    db.query(StudyTask).filter(StudyTask.student_id == uid).delete(synchronize_session=False)
    for deck in db.query(FlashcardDeck).filter(FlashcardDeck.student_id == uid).all():
        db.delete(deck)

    db.query(VideoProgress).filter(VideoProgress.student_id == uid).delete(synchronize_session=False)
    db.query(VideoBookmark).filter(VideoBookmark.student_id == uid).delete(synchronize_session=False)

    # Clean up teacher-authored courses safely if any
    teacher_courses = db.query(Course).filter(Course.teacher_id == uid).all()
    for course in teacher_courses:
        lesson_ids = [l.id for m in course.modules for l in m.lessons]
        if lesson_ids:
            db.query(Video).filter(Video.lesson_id.in_(lesson_ids)).update({Video.lesson_id: None}, synchronize_session=False)
            db.query(LessonProgress).filter(LessonProgress.lesson_id.in_(lesson_ids)).delete(synchronize_session=False)
        db.query(Video).filter(Video.course_id == course.id).update({Video.course_id: None}, synchronize_session=False)
        db.query(Quiz).filter(Quiz.course_id == course.id).update({Quiz.course_id: None}, synchronize_session=False)
        db.delete(course)

    db.delete(current_user)
    db.commit()

    _remove_local_avatar(avatar_to_remove)

    return {"status": "deleted", "message": "Your account and personal learning data have been deleted."}


@router.get("/", response_model=List[UserResponse])
def list_users(
    skip: int = 0,
    limit: int = 100,
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    return db.query(User).offset(skip).limit(limit).all()


@router.get("/{user_id}", response_model=UserResponse)
def get_user(
    user_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    if current_user.id != user_id and current_user.role != "admin":
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Not authorized")
    user = db.query(User).filter(User.id == user_id).first()
    if not user:
        raise HTTPException(status_code=404, detail="User not found")
    return user
