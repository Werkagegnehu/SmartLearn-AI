import io
import os
import pytest
from PIL import Image
from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app.database.migrate_profile import ensure_profile_schema
from app.database.session import Base, get_db
from app.main import app
from app.models.academic import AcademicCourseGrade, AcademicSemester
from app.models.analytics import StudySession
from app.models.course import Course, Enrollment, Lesson, LessonProgress, Module
from app.models.user import User
from app.services.email_service import EmailDeliveryService, get_email_service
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


class _ProfileTestEmailService(EmailDeliveryService):
    def __init__(self) -> None:
        self.codes: dict[str, str] = {}

    def is_configured(self) -> bool:
        return True

    def send_verification_email(self, *, to_email: str, full_name: str, code: str, expires_minutes: int) -> None:
        self.codes[to_email.lower()] = code


_test_email_svc = _ProfileTestEmailService()


def override_get_db():
    db = TestingSessionLocal()
    try:
        yield db
    finally:
        db.close()


@pytest.fixture()
def client(monkeypatch):
    monkeypatch.setenv("EMAIL_VERIFICATION_REQUIRED", "true")
    rate_limiter.reset()
    _test_email_svc.codes.clear()
    prev_overrides = app.dependency_overrides.copy()
    app.dependency_overrides[get_db] = override_get_db
    app.dependency_overrides[get_email_service] = lambda: _test_email_svc
    with TestClient(app) as c:
        yield c
    app.dependency_overrides.clear()
    app.dependency_overrides.update(prev_overrides)


def _register_and_login(
    client: TestClient,
    email: str,
    full_name: str = "Selamawit Tesfaye",
    password: str = "StrongPass123!",
    role: str = "student",
):
    reg_res = client.post(
        "/api/v1/auth/register",
        json={
            "email": email,
            "full_name": full_name,
            "password": password,
            "role": role,
            "institution": "Addis Ababa University",
            "education_level": "University / College",
            "grade_or_year": "Year 3" if role == "student" else "Faculty",
            "department": "Software Engineering",
            "qualification": "MSc" if role == "teacher" else None,
        },
    )
    assert reg_res.status_code == 201, reg_res.text

    code = _test_email_svc.codes[email.lower()]
    verify_res = client.post("/api/v1/auth/verify-email", json={"email": email, "code": code})
    assert verify_res.status_code == 200, verify_res.text

    login_res = client.post(
        "/api/v1/auth/login",
        json={"email": email, "password": password},
    )
    assert login_res.status_code == 200, login_res.text
    token = login_res.json()["access_token"]
    return {"Authorization": f"Bearer {token}"}, login_res.json()["user_id"], token


def _make_png_bytes() -> bytes:
    buf = io.BytesIO()
    img = Image.new("RGB", (48, 48), color=(0, 180, 255))
    img.save(buf, format="PNG")
    return buf.getvalue()


def test_fresh_profile_has_real_zero_stats_no_fakes(client: TestClient):
    headers, _, _ = _register_and_login(client, "fresh_student@smartlearn.ai")

    res = client.get("/api/v1/users/me/profile", headers=headers)
    assert res.status_code == 200, res.text
    body = res.json()

    assert body["user"]["full_name"] == "Selamawit Tesfaye"
    assert body["user"]["role"] == "student"

    stats = body["stats"]
    assert stats["gpa"] is None
    assert stats["completed_credits"] == 0.0
    assert stats["semesters_count"] == 0
    assert stats["total_study_hours"] == 0.0
    assert stats["study_streak"] == 0
    assert stats["xp_points"] == 0
    assert stats["enrolled_courses_count"] == 0

    # Zero achievements should be unlocked for a brand new user with no activity
    assert all(a["is_unlocked"] is False for a in body["achievements"])


def test_real_stats_and_achievements_computed_from_db_records(client: TestClient):
    headers, user_id, _ = _register_and_login(client, "active_learner@smartlearn.ai")

    # Add real GPA semester via academic endpoint
    sem_res = client.post(
        "/api/v1/academic/semesters",
        json={
            "semester_name": "Semester I",
            "academic_year": "2025/2026",
            "courses": [
                {"course_code": "SE301", "course_name": "Algorithms", "credit_hours": 4.0, "letter_grade": "A"},
                {"course_code": "SE302", "course_name": "OS", "credit_hours": 3.0, "letter_grade": "B"},
            ],
        },
        headers=headers,
    )
    assert sem_res.status_code == 201

    # Add real study session + course enrollment + completed lesson
    db = TestingSessionLocal()
    try:
        course = Course(
            title="Ethiopian Grade 12 Mathematics",
            description="Calculus & Vectors",
            teacher_id=user_id,
            level="Advanced",
            is_published=True,
        )
        db.add(course)
        db.flush()
        module = Module(course_id=course.id, title="Limits", order=1)
        db.add(module)
        db.flush()
        lesson = Lesson(module_id=module.id, title="Intro to Limits", order=1)
        db.add(lesson)
        db.flush()

        db.add(Enrollment(student_id=user_id, course_id=course.id, progress_percentage=100.0, is_completed=True))
        db.add(LessonProgress(student_id=user_id, lesson_id=lesson.id, is_completed=True, watched_seconds=1800))
        db.add(StudySession(user_id=user_id, duration_minutes=60, session_type="deep_work", subject="Math"))
        user = db.query(User).filter(User.id == user_id).first()
        user.xp_points = 120
        user.study_streak = 4
        db.commit()
    finally:
        db.close()

    res = client.get("/api/v1/users/me/profile", headers=headers)
    assert res.status_code == 200
    body = res.json()

    assert body["stats"]["gpa"] == 3.57
    assert body["stats"]["completed_credits"] == 7.0
    assert body["stats"]["semesters_count"] == 1
    assert body["stats"]["enrolled_courses_count"] == 1
    assert body["stats"]["completed_lessons"] == 1
    assert body["stats"]["total_study_hours"] == 1.5
    assert body["stats"]["xp_points"] == 120
    assert body["stats"]["study_streak"] == 4
    assert body["enrolled_courses"][0]["title"] == "Ethiopian Grade 12 Mathematics"

    unlocked_keys = {a["badge_key"] for a in body["achievements"] if a["is_unlocked"]}
    assert "first_step" in unlocked_keys
    assert "course_explorer" in unlocked_keys
    assert "academic_planner" in unlocked_keys
    assert "streak_7" not in unlocked_keys


def test_profile_edit_username_uniqueness_and_role_protection(client: TestClient):
    headers1, _, _ = _register_and_login(client, "user_one@smartlearn.ai", full_name="User One")
    headers2, _, _ = _register_and_login(client, "user_two@smartlearn.ai", full_name="User Two")

    # Attempt update with extra fields trying to escalate role or fake XP
    upd = client.patch(
        "/api/v1/users/me/profile",
        json={
            "full_name": "Dawit Mekonnen",
            "username": "@Dawit.M",
            "bio": "Passionate about AI & physics.",
            "institution": "ASTU",
            "education_level": "University / College",
            "grade_or_year": "Year 4",
            "department": "Computer Science",
            "learning_goals": "Score 3.9+ CGPA",
            "role": "admin",
            "xp_points": 99999,
        },
        headers=headers1,
    )
    assert upd.status_code == 200, upd.text
    data = upd.json()
    assert data["user"]["full_name"] == "Dawit Mekonnen"
    assert data["user"]["username"] == "dawit.m"
    assert data["user"]["role"] == "student"  # MUST NOT escalate to admin
    assert data["stats"]["xp_points"] == 0     # MUST NOT spoof XP
    assert data["user"]["learning_goals"] == "Score 3.9+ CGPA"

    # Second user cannot claim taken username
    dup = client.patch(
        "/api/v1/users/me/profile",
        json={"full_name": "User Two", "username": "dawit.m"},
        headers=headers2,
    )
    assert dup.status_code == 409


def test_avatar_upload_validation_preview_serve_and_remove(client: TestClient):
    headers, _, _ = _register_and_login(client, "avatar_user@smartlearn.ai")

    # 1. Reject invalid extension
    bad_ext = client.post(
        "/api/v1/users/me/avatar",
        files={"file": ("malware.txt", b"hello world", "text/plain")},
        headers=headers,
    )
    assert bad_ext.status_code == 400

    # 2. Reject fake/corrupted bytes disguised as .png
    bad_bytes = client.post(
        "/api/v1/users/me/avatar",
        files={"file": ("fake.png", b"not actually a png file", "image/png")},
        headers=headers,
    )
    assert bad_bytes.status_code == 400

    # 3. Upload valid PNG image
    png_data = _make_png_bytes()
    good_res = client.post(
        "/api/v1/users/me/avatar",
        files={"file": ("portrait.png", png_data, "image/png")},
        headers=headers,
    )
    assert good_res.status_code == 200, good_res.text
    avatar_url = good_res.json()["avatar_url"]
    assert avatar_url.startswith("/api/v1/users/avatars/")

    # 4. Serve uploaded avatar
    fetch_res = client.get(avatar_url)
    assert fetch_res.status_code == 200
    assert fetch_res.headers["content-type"].startswith("image/png")
    assert len(fetch_res.content) == len(png_data)

    # 5. Remove avatar
    del_res = client.delete("/api/v1/users/me/avatar", headers=headers)
    assert del_res.status_code == 200
    assert del_res.json()["avatar_url"] is None
    assert client.get(avatar_url).status_code == 404


def test_preferences_password_session_revocation_and_account_deletion(client: TestClient):
    headers, user_id, old_token = _register_and_login(
        client,
        "security_user@smartlearn.ai",
        password="OldPassword123!",
        role="teacher",
    )

    # 1. Preferences persistence + validation
    bad_lang = client.patch(
        "/api/v1/users/me/preferences",
        json={"preferred_language": "xx"},
        headers=headers,
    )
    assert bad_lang.status_code == 422

    pref_res = client.patch(
        "/api/v1/users/me/preferences",
        json={
            "preferred_language": "am",
            "theme_mode": "light",
            "profile_visibility": "private",
            "notify_study_reminders": False,
            "notify_quiz_reminders": True,
            "notify_learning_updates": False,
        },
        headers=headers,
    )
    assert pref_res.status_code == 200, pref_res.text
    pref_json = pref_res.json()
    assert pref_json["preferred_language"] == "am"
    assert pref_json["theme_mode"] == "light"
    assert pref_json["profile_visibility"] == "private"
    assert pref_json["notify_study_reminders"] is False
    assert pref_json["notify_learning_updates"] is False

    # 2. Password change wrong password rejected
    wrong_pwd = client.post(
        "/api/v1/users/me/change-password",
        json={"current_password": "WrongPassword!", "new_password": "NewPassword456!"},
        headers=headers,
    )
    assert wrong_pwd.status_code == 400

    # 3. Password change rotates token_version and invalidates old token
    ok_pwd = client.post(
        "/api/v1/users/me/change-password",
        json={"current_password": "OldPassword123!", "new_password": "NewPassword456!"},
        headers=headers,
    )
    assert ok_pwd.status_code == 200
    new_token = ok_pwd.json()["access_token"]
    new_headers = {"Authorization": f"Bearer {new_token}"}

    # Old token must now be rejected
    assert client.get("/api/v1/users/me/profile", headers=headers).status_code == 401
    # New token works and session version incremented
    sess_res = client.get("/api/v1/users/me/sessions", headers=new_headers)
    assert sess_res.status_code == 200
    assert sess_res.json()["token_version"] >= 2

    # 4. Revoke other sessions rotates token_version again
    revoke_res = client.post("/api/v1/users/me/sessions/revoke-others", headers=new_headers)
    assert revoke_res.status_code == 200
    latest_headers = {"Authorization": f"Bearer {revoke_res.json()['access_token']}"}
    assert client.get("/api/v1/users/me/profile", headers=new_headers).status_code == 401

    # 5. Confirmed Account Deletion requires exact confirmation and valid password
    bad_confirm = client.request(
        "DELETE",
        "/api/v1/users/me",
        json={"password": "NewPassword456!", "confirmation": "NOPE"},
        headers=latest_headers,
    )
    assert bad_confirm.status_code == 400

    bad_del_pwd = client.request(
        "DELETE",
        "/api/v1/users/me",
        json={"password": "WrongPassword!", "confirmation": "DELETE"},
        headers=latest_headers,
    )
    assert bad_del_pwd.status_code == 400

    # Add teacher course to confirm cascade safety on deletion
    db = TestingSessionLocal()
    try:
        db.add(Course(title="Physics 101", description="Temp", teacher_id=user_id, level="Beginner"))
        db.commit()
    finally:
        db.close()

    del_res = client.request(
        "DELETE",
        "/api/v1/users/me",
        json={"password": "NewPassword456!", "confirmation": "DELETE"},
        headers=latest_headers,
    )
    assert del_res.status_code == 200
    assert client.get("/api/v1/users/me/profile", headers=latest_headers).status_code == 401
