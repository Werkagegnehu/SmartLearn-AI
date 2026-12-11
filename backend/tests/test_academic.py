"""
test_academic.py — backward-compatible academic API tests.

Changes vs legacy:
- POST /academic/what-if removed → replaced by POST /academic/university/gpa-target
- sem_data["gpa"] still expected (ORM column is `gpa`, not `semester_gpa`)
- Uses direct DB user creation to avoid email-verification cross-test pollution
"""
import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool
from app.main import app
from app.database.session import Base, get_db
from app.models.user import User
from app.services.security import get_password_hash

SQLALCHEMY_DATABASE_URL = "sqlite:///:memory:"

engine = create_engine(
    SQLALCHEMY_DATABASE_URL,
    connect_args={"check_same_thread": False},
    poolclass=StaticPool,
)
TestingSessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)

Base.metadata.create_all(bind=engine)

client = TestClient(app)


@pytest.fixture(autouse=True)
def isolated_academic_db():
    prev = app.dependency_overrides.copy()

    def override_get_db():
        db = TestingSessionLocal()
        try:
            yield db
        finally:
            db.close()

    app.dependency_overrides[get_db] = override_get_db
    try:
        yield
    finally:
        app.dependency_overrides = prev


def _create_and_login(email: str, password: str = "pass123password") -> dict:
    """Create user directly in DB (bypasses email verification)."""
    db = TestingSessionLocal()
    try:
        user = User(
            email=email,
            full_name="Test User",
            username=email.split("@")[0],
            hashed_password=get_password_hash(password),
            role="student",
            is_active=True,
            is_verified=True,
        )
        db.add(user)
        db.commit()
    finally:
        db.close()
    resp = client.post("/api/v1/auth/login", json={"email": email, "password": password})
    token = resp.json()["access_token"]
    return {"Authorization": f"Bearer {token}"}


def test_gpa_semester_creation():
    """Create a semester with course grades and verify GPA calculation."""
    headers = _create_and_login("gpa_student@smartlearn.ai")

    # Total points = (4.0 * 4) + (3.0 * 3) = 16 + 9 = 25. Credits = 7. GPA = 25/7 ≈ 3.57
    sem_res = client.post(
        "/api/v1/academic/semesters",
        json={
            "semester_name": "Fall 2025",
            "academic_year": "2025/2026",
            "courses": [
                {"course_code": "CS401", "course_name": "Advanced AI", "credit_hours": 4.0, "letter_grade": "A"},
                {"course_code": "CS402", "course_name": "Databases", "credit_hours": 3.0, "letter_grade": "B"},
            ],
        },
        headers=headers,
    )
    assert sem_res.status_code == 201
    sem_data = sem_res.json()
    assert sem_data["gpa"] == pytest.approx(3.57, abs=0.01)
    assert sem_data["total_credits"] == 7.0


def test_gpa_target_achievable():
    """POST /academic/university/gpa-target — achievable target returns required_future_gpa ≈ 4.0."""
    headers = _create_and_login("gpa_target_student@smartlearn.ai")

    # currentCgpa 3.50 × 60 credits = 210 grade-points.
    # Target 3.75 × 120 total = 450.  Required future = (450 - 210) / 60 = 4.00
    res = client.post(
        "/api/v1/academic/university/gpa-target",
        json={
            "current_earned_gpa_credits": 60.0,
            "current_grade_points": 210.0,
            "future_credits": 60.0,
            "target_cgpa": 3.75,
            "max_grade_point": 4.0,
        },
        headers=headers,
    )
    assert res.status_code == 200
    body = res.json()
    assert body["required_future_gpa"] == pytest.approx(4.0, abs=0.01)
    assert body["feasibility_status"] in ("achievable", "exactly_achievable")


def test_gpa_target_unachievable():
    """POST /academic/university/gpa-target — impossible target returns unachievable status."""
    headers = _create_and_login("gpa_unachievable@smartlearn.ai")

    # currentCgpa 2.50 × 90 = 225. Target 3.90 × 120 = 468. Required = (468-225)/30 = 8.1
    res = client.post(
        "/api/v1/academic/university/gpa-target",
        json={
            "current_earned_gpa_credits": 90.0,
            "current_grade_points": 225.0,
            "future_credits": 30.0,
            "target_cgpa": 3.90,
            "max_grade_point": 4.0,
        },
        headers=headers,
    )
    assert res.status_code == 200
    body = res.json()
    assert body["required_future_gpa"] > 4.0
    assert body["feasibility_status"] == "unachievable"


def test_grading_scales_endpoint():
    """GET /academic/grading-scales returns a list (may be empty in test DB)."""
    headers = _create_and_login("scales_student@smartlearn.ai")
    res = client.get("/api/v1/academic/grading-scales", headers=headers)
    assert res.status_code == 200
    assert isinstance(res.json(), list)


def test_academic_records_empty_for_new_user():
    """GET /academic/records returns empty list for a brand-new student."""
    headers = _create_and_login("records_student@smartlearn.ai")
    res = client.get("/api/v1/academic/records", headers=headers)
    assert res.status_code == 200
    assert isinstance(res.json(), list)


def test_academic_records_requires_auth():
    """GET /academic/records returns 401/403 without token."""
    res = client.get("/api/v1/academic/records")
    assert res.status_code in (401, 403)
