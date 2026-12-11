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

client = TestClient(app)


@pytest.fixture(autouse=True)
def isolated_courses_db():
    Base.metadata.create_all(bind=engine)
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


def test_course_flow():
    # 1. Create Admin in DB + Register Approved Teacher
    db = TestingSessionLocal()
    admin = User(
        email="course_admin@smartlearn.ai",
        full_name="Platform Admin",
        hashed_password=get_password_hash("AdminPass123!"),
        role="admin",
        is_active=True,
        is_verified=True,
        verification_status="APPROVED",
    )
    db.add(admin)
    db.commit()
    db.close()

    a_token = client.post(
        "/api/v1/auth/login",
        json={"email": "course_admin@smartlearn.ai", "password": "AdminPass123!"},
    ).json()["access_token"]
    a_headers = {"Authorization": f"Bearer {a_token}"}

    t_res = client.post(
        "/api/v1/auth/register",
        json={
            "email": "teacher@smartlearn.ai",
            "full_name": "Dr. Teacher",
            "password": "pass123password",
            "role": "teacher",
        },
    )
    assert t_res.status_code == 201
    teacher_id = t_res.json()["id"]

    t_token = client.post(
        "/api/v1/auth/login",
        json={"email": "teacher@smartlearn.ai", "password": "pass123password"},
    ).json()["access_token"]
    t_headers = {"Authorization": f"Bearer {t_token}"}

    # Approve teacher first
    assert client.post(f"/api/v1/admin/teacher-verifications/{teacher_id}/approve", json={}, headers=a_headers).status_code == 200

    # Teacher CANNOT create a course directly (Admin-only)
    forbidden_res = client.post(
        "/api/v1/courses/",
        json={"title": "Teacher Unauthorized Course", "description": "Blocked", "level": "Advanced"},
        headers=t_headers,
    )
    assert forbidden_res.status_code == 403

    # 2. Admin creates & publishes Course and assigns Approved Teacher
    c_res = client.post(
        "/api/v1/courses/",
        json={
            "title": "Full-Stack AI Architecture",
            "description": "Master FastAPI, Flutter, and pgvector RAG.",
            "level": "Advanced",
            "is_published": True,
            "assigned_teacher_id": teacher_id,
        },
        headers=a_headers,
    )
    assert c_res.status_code == 201
    course_id = c_res.json()["id"]

    # 3. Register Student & Enroll
    s_res = client.post(
        "/api/v1/auth/register",
        json={
            "email": "student@smartlearn.ai",
            "full_name": "Student A",
            "password": "pass123password",
            "role": "student",
        },
    )
    assert s_res.status_code == 201

    s_token = client.post(
        "/api/v1/auth/login",
        json={"email": "student@smartlearn.ai", "password": "pass123password"},
    ).json()["access_token"]
    s_headers = {"Authorization": f"Bearer {s_token}"}

    enroll_res = client.post(f"/api/v1/courses/{course_id}/enroll", headers=s_headers)
    assert enroll_res.status_code == 200
    assert enroll_res.json()["course_id"] == course_id

    # Assigned teacher sees student in course roster
    roster = client.get(f"/api/v1/courses/{course_id}/students", headers=t_headers)
    assert roster.status_code == 200
    assert any(st["full_name"] == "Student A" for st in roster.json())
