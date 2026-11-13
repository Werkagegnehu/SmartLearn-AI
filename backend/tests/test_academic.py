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

def test_gpa_and_what_if_flow():
    # Register & Login Student
    s_res = client.post("/api/v1/auth/register", json={"email": "gpa_student@smartlearn.ai", "full_name": "GPA Student", "password": "pass123password", "role": "student"})
    token = client.post("/api/v1/auth/login", json={"email": "gpa_student@smartlearn.ai", "password": "pass123password"}).json()["access_token"]
    headers = {"Authorization": f"Bearer {token}"}

    # Create Semester with Course Grades (A in 4 credit course, B in 3 credit course)
    # Total points = (4.0 * 4) + (3.0 * 3) = 16 + 9 = 25. Total credits = 7. GPA = 25/7 = 3.57
    sem_res = client.post(
        "/api/v1/academic/semesters",
        json={
            "semester_name": "Fall 2025",
            "academic_year": "2025/2026",
            "courses": [
                {"course_code": "CS401", "course_name": "Advanced AI", "credit_hours": 4.0, "letter_grade": "A"},
                {"course_code": "CS402", "course_name": "Databases", "credit_hours": 3.0, "letter_grade": "B"}
            ]
        },
        headers=headers
    )
    assert sem_res.status_code == 201
    sem_data = sem_res.json()
    assert sem_data["gpa"] == 3.57
    assert sem_data["total_credits"] == 7.0

    # What-If Calculator Test
    # Current CGPA 3.5 with 60 credits. Target 3.75 with 60 remaining credits.
    # Required GPA = ((3.75 * 120) - (3.5 * 60)) / 60 = (450 - 210) / 60 = 240 / 60 = 4.0
    whatif_res = client.post(
        "/api/v1/academic/what-if",
        json={
            "current_cgpa": 3.5,
            "completed_credits": 60.0,
            "target_cgpa": 3.75,
            "remaining_credits": 60.0
        }
    )
    assert whatif_res.status_code == 200
    w_data = whatif_res.json()
    assert w_data["required_gpa"] == 4.0
    assert w_data["is_achievable"] == True
