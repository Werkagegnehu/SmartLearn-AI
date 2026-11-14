import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool
from app.main import app
from app.database.session import Base, get_db
from app.services.curriculum_seed import seed_ethiopian_curriculum

SQLALCHEMY_DATABASE_URL = "sqlite:///:memory:"

engine = create_engine(
    SQLALCHEMY_DATABASE_URL,
    connect_args={"check_same_thread": False},
    poolclass=StaticPool,
)
TestingSessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)

def override_get_db():
    db = TestingSessionLocal()
    try:
        yield db
    finally:
        db.close()

client = TestClient(app)

def test_ethiopian_curriculum_catalog():
    app.dependency_overrides[get_db] = override_get_db
    Base.metadata.create_all(bind=engine)
    
    # Seed curriculum into testing DB
    db = TestingSessionLocal()
    seed_ethiopian_curriculum(db)
    db.close()

    # 1. Fetch Grade 12 Natural Science Subjects
    res = client.get("/api/v1/curriculum/subjects?grade_level=Grade 12&stream=Natural Science")
    assert res.status_code == 200
    subjects = res.json()
    assert len(subjects) >= 2
    subject_names = [s["name"] for s in subjects]
    assert any("Mathematics" in name for name in subject_names)
    assert any("Physics" in name for name in subject_names)

    # 2. Inspect Subject Detail with Units & Competencies
    math_g12 = next(s for s in subjects if "Mathematics" in s["name"])
    detail_res = client.get(f"/api/v1/curriculum/subjects/{math_g12['id']}")
    assert detail_res.status_code == 200
    detail = detail_res.json()
    assert len(detail["units"]) >= 3
    unit_titles = [u["title"] for u in detail["units"]]
    assert any("Calculus" in t or "Limits" in t for t in unit_titles)
    assert len(detail["resources"]) > 0

    # 3. University Programs & Modular Courses
    prog_res = client.get("/api/v1/curriculum/universities/programs?department=Computer Science")
    assert prog_res.status_code == 200
    progs = prog_res.json()
    assert len(progs) >= 1
    cs_prog = progs[0]
    assert cs_prog["degree_type"] == "BSc"

    # Courses for Computer Science
    courses_res = client.get(f"/api/v1/curriculum/universities/programs/{cs_prog['id']}/courses")
    assert courses_res.status_code == 200
    courses = courses_res.json()
    course_codes = [c["course_code"] for c in courses]
    assert "CoSc2011" in course_codes # Data Structures & Algorithms
    dsa = next(c for c in courses if c["course_code"] == "CoSc2011")
    assert dsa["credit_hours"] == 4.0
