import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool
from app.main import app
from app.database.session import Base, get_db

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

def test_course_flow():
    # 1. Register Teacher
    t_res = client.post("/api/v1/auth/register", json={"email": "teacher@smartlearn.ai", "full_name": "Dr. Teacher", "password": "pass123password", "role": "teacher"})
    assert t_res.status_code == 201

    # Login Teacher
    t_login = client.post("/api/v1/auth/login", json={"email": "teacher@smartlearn.ai", "password": "pass123password"})
    t_token = t_login.json()["access_token"]
    t_headers = {"Authorization": f"Bearer {t_token}"}

    # 2. Create Course as Teacher
    c_res = client.post(
        "/api/v1/courses/",
        json={"title": "Full-Stack AI Architecture", "description": "Master FastAPI, Flutter, and pgvector RAG.", "level": "Advanced"},
        headers=t_headers
    )
    assert c_res.status_code == 201
    course_id = c_res.json()["id"]

    # 3. Register Student & Enroll
    s_res = client.post("/api/v1/auth/register", json={"email": "student@smartlearn.ai", "full_name": "Student A", "password": "pass123password", "role": "student"})
    assert s_res.status_code == 201

    s_login = client.post("/api/v1/auth/login", json={"email": "student@smartlearn.ai", "password": "pass123password"})
    s_token = s_login.json()["access_token"]
    s_headers = {"Authorization": f"Bearer {s_token}"}

    enroll_res = client.post(f"/api/v1/courses/{course_id}/enroll", headers=s_headers)
    assert enroll_res.status_code == 200
    assert enroll_res.json()["course_id"] == course_id
