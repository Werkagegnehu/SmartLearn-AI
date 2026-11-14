import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool
from app.main import app
from app.database.session import Base, get_db
from app.models.user import User
from bootstrap_admin import bootstrap_admin

SQLALCHEMY_DATABASE_URL = "sqlite:///:memory:"

engine = create_engine(
    SQLALCHEMY_DATABASE_URL,
    connect_args={"check_same_thread": False},
    poolclass=StaticPool,
)
TestingSessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)

Base.metadata.create_all(bind=engine)

def override_get_db():
    db = TestingSessionLocal()
    try:
        yield db
    finally:
        db.close()

app.dependency_overrides[get_db] = override_get_db

client = TestClient(app)

def test_student_and_teacher_registration():
    # 1. Student Registration
    res_s = client.post(
        "/api/v1/auth/register",
        json={
            "email": "ethio_student@smartlearn.ai",
            "full_name": "Abebe Bikila",
            "password": "securepassword123",
            "role": "student",
            "institution": "Bole Secondary School",
            "education_level": "Grade 12",
            "grade_or_year": "2025/2026",
            "department": "Natural Science"
        }
    )
    assert res_s.status_code == 201
    s_data = res_s.json()
    assert s_data["email"] == "ethio_student@smartlearn.ai"
    assert s_data["role"] == "student"
    assert s_data["department"] == "Natural Science"

    # 2. Teacher Registration
    res_t = client.post(
        "/api/v1/auth/register",
        json={
            "email": "ethio_teacher@smartlearn.ai",
            "full_name": "Dr. Aster Awoke",
            "password": "securepassword123",
            "role": "teacher",
            "institution": "Addis Ababa University",
            "department": "Physics",
            "qualification": "PhD"
        }
    )
    assert res_t.status_code == 201
    t_data = res_t.json()
    assert t_data["email"] == "ethio_teacher@smartlearn.ai"
    assert t_data["role"] == "teacher"
    assert t_data["qualification"] == "PhD"

def test_admin_registration_blocked():
    # Public registration MUST reject administrator role
    res = client.post(
        "/api/v1/auth/register",
        json={
            "email": "malicious_admin@smartlearn.ai",
            "full_name": "Hacker",
            "password": "hackedpassword123",
            "role": "admin"
        }
    )
    assert res.status_code in [400, 403]
    detail = res.json()["detail"].lower()
    assert "admin" in detail

def test_invalid_credentials_rejected():
    res = client.post(
        "/api/v1/auth/login",
        json={
            "email": "ethio_student@smartlearn.ai",
            "password": "wrong_password_999"
        }
    )
    assert res.status_code == 401
    assert "Invalid email or password" in res.json()["detail"]

def test_login_returns_role_and_user_id():
    res = client.post(
        "/api/v1/auth/login",
        json={
            "email": "ethio_student@smartlearn.ai",
            "password": "securepassword123"
        }
    )
    assert res.status_code == 200
    data = res.json()
    assert "access_token" in data
    assert data["role"] == "student"
    assert "user_id" in data
