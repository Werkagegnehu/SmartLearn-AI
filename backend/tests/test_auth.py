import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app.database.migrate_profile import ensure_profile_schema
from app.database.session import Base, get_db
from app.main import app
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


def override_get_db():
    db = TestingSessionLocal()
    try:
        yield db
    finally:
        db.close()


class _CaptureEmailService(EmailDeliveryService):
    def __init__(self) -> None:
        self.sent: list[dict] = []

    def is_configured(self) -> bool:
        return True

    def send_verification_email(self, *, to_email: str, full_name: str, code: str, expires_minutes: int) -> None:
        self.sent.append({"type": "verify", "to": to_email, "code": code})

    def send_password_reset_email(self, *, to_email: str, full_name: str, code: str, expires_minutes: int) -> None:
        self.sent.append({"type": "reset", "to": to_email, "code": code})


_email_sink = _CaptureEmailService()


@pytest.fixture()
def client(monkeypatch):
    monkeypatch.setenv("EMAIL_VERIFICATION_REQUIRED", "true")
    rate_limiter.reset()
    _email_sink.sent.clear()
    prev = app.dependency_overrides.copy()
    app.dependency_overrides[get_db] = override_get_db
    app.dependency_overrides[get_email_service] = lambda: _email_sink
    with TestClient(app) as c:
        yield c
    app.dependency_overrides.clear()
    app.dependency_overrides.update(prev)


def test_student_and_teacher_registration(client: TestClient):
    # 1. Student Registration (creates unverified inactive account until code confirmed)
    res_s = client.post(
        "/api/v1/auth/register",
        json={
            "email": "ethio_student@smartlearn.ai",
            "full_name": "Abebe Bikila",
            "password": "securepassword123",
            "password_confirm": "securepassword123",
            "role": "student",
            "institution": "Bole Secondary School",
            "education_level": "Grade 12",
            "grade_or_year": "2025/2026",
            "department": "Natural Science",
        },
    )
    assert res_s.status_code == 201, res_s.text
    s_data = res_s.json()
    assert s_data["email"] == "ethio_student@smartlearn.ai"
    assert s_data["role"] == "student"
    assert s_data["department"] == "Natural Science"
    assert s_data["is_verified"] is False
    assert s_data["is_active"] is False

    # Verify email ownership
    s_code = next(m["code"] for m in reversed(_email_sink.sent) if m["to"] == "ethio_student@smartlearn.ai")
    ver_s = client.post("/api/v1/auth/verify-email", json={"email": "ethio_student@smartlearn.ai", "code": s_code})
    assert ver_s.status_code == 200
    assert ver_s.json()["user"]["is_verified"] is True

    # 2. Teacher Registration
    res_t = client.post(
        "/api/v1/auth/register",
        json={
            "email": "ethio_teacher@smartlearn.ai",
            "full_name": "Dr. Aster Awoke",
            "password": "securepassword123",
            "password_confirm": "securepassword123",
            "role": "teacher",
            "institution": "Addis Ababa University",
            "department": "Physics",
            "qualification": "PhD",
        },
    )
    assert res_t.status_code == 201, res_t.text
    t_data = res_t.json()
    assert t_data["email"] == "ethio_teacher@smartlearn.ai"
    assert t_data["role"] == "teacher"
    assert t_data["qualification"] == "PhD"


def test_admin_registration_blocked(client: TestClient):
    res = client.post(
        "/api/v1/auth/register",
        json={
            "email": "malicious_admin@smartlearn.ai",
            "full_name": "Hacker",
            "password": "hackedpassword123",
            "role": "admin",
        },
    )
    assert res.status_code in [400, 403]
    detail = res.json()["detail"].lower()
    assert "admin" in detail


def test_invalid_credentials_rejected(client: TestClient):
    res = client.post(
        "/api/v1/auth/login",
        json={
            "email": "ethio_student@smartlearn.ai",
            "password": "wrong_password_999",
        },
    )
    assert res.status_code == 401
    assert "Invalid email or password" in res.json()["detail"]


def test_login_returns_role_and_user_id(client: TestClient):
    res = client.post(
        "/api/v1/auth/login",
        json={
            "email": "ethio_student@smartlearn.ai",
            "password": "securepassword123",
        },
    )
    assert res.status_code == 200
    data = res.json()
    assert "access_token" in data
    assert data["role"] == "student"
    assert "user_id" in data
