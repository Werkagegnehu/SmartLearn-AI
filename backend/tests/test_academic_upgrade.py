"""
test_academic_upgrade.py — comprehensive tests for the new academic grading upgrade.

Covers:
1. Grade 9/10 school subject calculator
2. Subject target planner (achievable, unachievable)
3. University semester GPA (withdrawn courses excluded)
4. University CGPA (unequal-credit semesters)
5. GPA target (achievable and unachievable)
6. Academic records list and auth protection
7. Grading scales endpoint
8. Admin grading scale CRUD
9. PDF export returns 404 for missing record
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
def use_test_db():
    prev = app.dependency_overrides.copy()

    def override():
        db = TestingSessionLocal()
        try:
            yield db
        finally:
            db.close()

    app.dependency_overrides[get_db] = override
    yield
    app.dependency_overrides = prev


def _register_student(email: str) -> dict:
    """Create student directly in DB (bypasses email verification cross-test pollution)."""
    db = TestingSessionLocal()
    try:
        user = User(
            email=email,
            full_name="Upgrade Test",
            username=email.split("@")[0],
            hashed_password=get_password_hash("Test@1234pass"),
            role="student",
            is_active=True,
            is_verified=True,
        )
        db.add(user)
        db.commit()
    finally:
        db.close()
    resp = client.post("/api/v1/auth/login", json={"email": email, "password": "Test@1234pass"})
    token = resp.json()["access_token"]
    return {"Authorization": f"Bearer {token}"}


def _create_admin(email: str) -> dict:
    """Create admin directly in DB (registration API blocks admin role)."""
    db = TestingSessionLocal()
    try:
        admin = User(
            email=email,
            full_name="Admin User",
            username=email.split("@")[0],
            hashed_password=get_password_hash("AdminPass123!"),
            role="admin",
            is_active=True,
            is_verified=True,
        )
        db.add(admin)
        db.commit()
    finally:
        db.close()
    resp = client.post("/api/v1/auth/login", json={"email": email, "password": "AdminPass123!"})
    token = resp.json()["access_token"]
    return {"Authorization": f"Bearer {token}"}


# ─── 1. School Subject Calculator ────────────────────────────────────────────

class TestSchoolCalculator:
    def test_grade9_subject_calculation(self):
        headers = _register_student("school_calc_1@smartlearn.ai")
        res = client.post(
            "/api/v1/academic/school/calculate",
            json={
                "subject_name": "Mathematics",
                "grade_level": "Grade 9",
                "academic_year": "2025/2026",
                "term": "Semester I",
                "assessments": [
                    {"name": "Midterm", "assessment_type": "midterm", "obtained_marks": 72.0, "max_marks": 100.0, "weight": 30.0, "is_completed": True},
                    {"name": "Final Exam", "assessment_type": "final_exam", "obtained_marks": 85.0, "max_marks": 100.0, "weight": 40.0, "is_completed": True},
                    {"name": "Assignment", "assessment_type": "assignment", "obtained_marks": 18.0, "max_marks": 20.0, "weight": 30.0, "is_completed": True},
                ],
            },
            headers=headers,
        )
        assert res.status_code == 200, f"Expected 200, got {res.status_code}: {res.text[:300]}"
        body = res.json()
        assert "weighted_percentage" in body
        assert body["weighted_percentage"] > 0
        assert body["subject_name"] == "Mathematics"
        assert "Personal academic calculation" in body.get("disclaimer", "")

    def test_grade12_ns_subject(self):
        headers = _register_student("school_calc_2@smartlearn.ai")
        res = client.post(
            "/api/v1/academic/school/calculate",
            json={
                "subject_name": "Physics",
                "grade_level": "Grade 12",
                "stream": "Natural Science",
                "academic_year": "2025/2026",
                "term": "Semester II",
                "assessments": [
                    {"name": "Quiz 1", "assessment_type": "quiz", "obtained_marks": 8.0, "max_marks": 10.0, "weight": 10.0, "is_completed": True},
                    {"name": "Final", "assessment_type": "final_exam", "obtained_marks": 78.0, "max_marks": 100.0, "weight": 60.0, "is_completed": True},
                    {"name": "Midterm", "assessment_type": "midterm", "obtained_marks": 65.0, "max_marks": 100.0, "weight": 30.0, "is_completed": True},
                ],
            },
            headers=headers,
        )
        assert res.status_code == 200, f"Expected 200, got {res.status_code}: {res.text[:300]}"
        body = res.json()
        assert body["grade_level"] == "Grade 12"
        assert body["stream"] == "Natural Science"


# ─── 2. Subject Target Planner ───────────────────────────────────────────────

class TestSubjectTarget:
    def test_target_achievable(self):
        """Completed 45% of a 50% weight midterm. Target 70%. Remaining 50% weight."""
        headers = _register_student("target_achieved@smartlearn.ai")
        res = client.post(
            "/api/v1/academic/school/target",
            json={
                "subject_name": "History",
                # earned_weighted_pct = 90/100 * 50 = 45
                "earned_weighted_pct": 45.0,
                "completed_weight": 50.0,
                "remaining_weight": 50.0,
                "target_percentage": 70.0,
            },
            headers=headers,
        )
        assert res.status_code == 200, f"Expected 200, got {res.status_code}: {res.text[:300]}"
        body = res.json()
        assert body["feasibility_status"] in ("achievable", "achieved", "already_achieved")

    def test_target_unachievable(self):
        """Completed only 7% (10/100 × 70% weight). Target 95%. Only 30% remaining."""
        headers = _register_student("target_unachievable@smartlearn.ai")
        res = client.post(
            "/api/v1/academic/school/target",
            json={
                "subject_name": "Chemistry",
                # earned_weighted_pct = 10/100 * 70 = 7
                "earned_weighted_pct": 7.0,
                "completed_weight": 70.0,
                "remaining_weight": 30.0,
                "target_percentage": 95.0,
            },
            headers=headers,
        )
        assert res.status_code == 200, f"Expected 200, got {res.status_code}: {res.text[:300]}"
        body = res.json()
        assert body["feasibility_status"] == "unachievable"


# ─── 3. University Semester GPA ──────────────────────────────────────────────

class TestUniversitySemesterGpa:
    def test_semester_gpa_excludes_withdrawn(self):
        headers = _register_student("uni_gpa_1@smartlearn.ai")
        res = client.post(
            "/api/v1/academic/university/semester-gpa",
            json={
                "semester_name": "Fall 2025",
                "academic_year": "2025/2026",
                "courses": [
                    {"code": "CS101", "title": "Intro CS", "credit_hours": 3.0, "letter_grade": "A", "grade_status": "completed"},
                    {"code": "MATH101", "title": "Calculus", "credit_hours": 4.0, "letter_grade": "B", "grade_status": "completed"},
                    {"code": "ENG101", "title": "English", "credit_hours": 2.0, "letter_grade": "W", "grade_status": "withdrawn"},
                ],
            },
            headers=headers,
        )
        assert res.status_code == 200, f"Expected 200, got {res.status_code}: {res.text[:300]}"
        body = res.json()
        # W course excluded from GPA calculation
        assert body["gpa_credits"] == pytest.approx(7.0, abs=0.01)
        # (4*3 + 3*4)/(3+4) = 24/7 ≈ 3.43
        assert body["semester_gpa"] == pytest.approx(3.43, abs=0.05)


# ─── 4. University CGPA ──────────────────────────────────────────────────────

class TestUniversityCgpa:
    def test_cgpa_unequal_credits(self):
        headers = _register_student("uni_cgpa_1@smartlearn.ai")
        res = client.post(
            "/api/v1/academic/university/cgpa",
            json={
                "semester_results": [
                    {"semester_name": "Sem 1", "academic_year": "2024/2025", "gpa_credits": 15.0, "total_grade_points": 57.0, "semester_gpa": 3.80},
                    {"semester_name": "Sem 2", "academic_year": "2024/2025", "gpa_credits": 18.0, "total_grade_points": 61.2, "semester_gpa": 3.40},
                ],
            },
            headers=headers,
        )
        assert res.status_code == 200, f"Expected 200, got {res.status_code}: {res.text[:300]}"
        body = res.json()
        # Total points = 118.2, total credits = 33 → CGPA = 3.58
        assert body["cumulative_gpa"] == pytest.approx(3.58, abs=0.05)
        assert body["total_gpa_credits"] == pytest.approx(33.0, abs=0.01)


# ─── 5. GPA Target ───────────────────────────────────────────────────────────

class TestGpaTarget:
    def test_achievable(self):
        headers = _register_student("gpa_tgt_ok@smartlearn.ai")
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
        assert res.status_code == 200, f"Expected 200, got {res.status_code}: {res.text[:300]}"
        body = res.json()
        assert body["required_future_gpa"] == pytest.approx(4.0, abs=0.01)
        assert body["feasibility_status"] in ("achievable", "exactly_achievable")

    def test_unachievable(self):
        headers = _register_student("gpa_tgt_no@smartlearn.ai")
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
        assert res.status_code == 200, f"Expected 200, got {res.status_code}: {res.text[:300]}"
        body = res.json()
        assert body["required_future_gpa"] > 4.0
        assert body["feasibility_status"] == "unachievable"


# ─── 6. Academic Records ─────────────────────────────────────────────────────

class TestAcademicRecords:
    def test_records_empty_new_user(self):
        headers = _register_student("records_new@smartlearn.ai")
        res = client.get("/api/v1/academic/records", headers=headers)
        assert res.status_code == 200
        assert isinstance(res.json(), list)

    def test_records_requires_auth(self):
        res = client.get("/api/v1/academic/records")
        assert res.status_code in (401, 403)

    def test_record_pdf_404_for_missing(self):
        headers = _register_student("pdf_404@smartlearn.ai")
        res = client.get("/api/v1/academic/records/99999999/export-pdf", headers=headers)
        assert res.status_code == 404


# ─── 7. Grading Scales ───────────────────────────────────────────────────────

class TestGradingScales:
    def test_grading_scales_list(self):
        headers = _register_student("scales_list@smartlearn.ai")
        res = client.get("/api/v1/academic/grading-scales", headers=headers)
        assert res.status_code == 200
        assert isinstance(res.json(), list)

    def test_admin_create_grading_scale(self):
        headers = _create_admin("admin_scales@smartlearn.ai")
        res = client.post(
            "/api/v1/academic/admin/grading-scales",
            json={
                "code": "TEST-4.0",
                "name": "Test Scale 4.0",
                "education_level_scope": "university",
                "max_grade_point": 4.0,
                "is_default": False,
                "boundaries": [
                    {"letter_grade": "A", "min_percent": 90.0, "max_percent": 100.0, "grade_point": 4.0, "display_order": 1},
                    {"letter_grade": "B", "min_percent": 80.0, "max_percent": 89.9, "grade_point": 3.0, "display_order": 2},
                ],
            },
            headers=headers,
        )
        assert res.status_code in (200, 201), f"Expected 200/201, got {res.status_code}: {res.text[:300]}"
        body = res.json()
        assert body["code"] == "TEST-4.0"

    def test_student_cannot_create_grading_scale(self):
        headers = _register_student("student_scales@smartlearn.ai")
        res = client.post(
            "/api/v1/academic/admin/grading-scales",
            json={
                "code": "HACK-99",
                "name": "Hacker Scale",
                "education_level_scope": "university",
                "max_grade_point": 99.0,
            },
            headers=headers,
        )
        assert res.status_code in (401, 403)


class TestHierarchyEndpoints:
    def test_hierarchy_grades_returns_200_with_grade_number(self):
        from app.models.library import EducationLevel, Grade
        db = TestingSessionLocal()
        try:
            lvl = EducationLevel(
                slug="high_school_test",
                name="High School Test",
                short_name="High School",
                subtitle="Grades 9-10",
                display_order=1,
                is_active=True,
            )
            db.add(lvl)
            db.flush()
            db.add(Grade(education_level_id=lvl.id, slug="grade_9_t", name="Grade 9", grade_number=9, display_order=1))
            db.add(Grade(education_level_id=lvl.id, slug="grade_10_t", name="Grade 10", grade_number=10, display_order=2))
            db.commit()
            lvl_id = lvl.id
        finally:
            db.close()

        headers = _register_student("hierarchy_grades@smartlearn.ai")
        res = client.get(f"/api/v1/academic/hierarchy/grades?education_level_id={lvl_id}", headers=headers)
        assert res.status_code == 200, res.text
        data = res.json()
        assert len(data) == 2
        assert [g["level_number"] for g in data] == [9, 10]

    def test_save_school_and_university_records(self):
        headers = _register_student("save_records_user@smartlearn.ai")
        s_res = client.post(
            "/api/v1/academic/school/calculate",
            json={
                "subject_name": "Biology",
                "grade_level": "Grade 9",
                "academic_year": "2025/2026",
                "term": "Semester I",
                "assessments": [
                    {"name": "Final Exam", "assessment_type": "final_exam", "obtained_marks": 88.0, "max_marks": 100.0, "weight": 100.0, "is_completed": True},
                ],
                "save_record": True,
            },
            headers=headers,
        )
        assert s_res.status_code == 200, s_res.text
        assert s_res.json()["saved_record_id"] is not None

        u_res = client.post(
            "/api/v1/academic/university/semester-gpa",
            json={
                "semester_name": "Semester I",
                "academic_year": "2025/2026",
                "courses": [
                    {"code": "BIOL101", "title": "General Biology", "credit_hours": 3.0, "letter_grade": "A"},
                ],
                "save_record": True,
            },
            headers=headers,
        )
        assert u_res.status_code == 200, u_res.text
        assert u_res.json()["saved_record_id"] is not None

        recs = client.get("/api/v1/academic/records", headers=headers)
        assert recs.status_code == 200
        assert len(recs.json()) >= 2
