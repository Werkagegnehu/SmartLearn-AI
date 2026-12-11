import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool
from app.main import app
from app.database.session import Base, get_db
from app.models.quiz import Quiz, QuizQuestion, QuizOption

SQLALCHEMY_DATABASE_URL = "sqlite:///:memory:"

engine = create_engine(
    SQLALCHEMY_DATABASE_URL,
    connect_args={"check_same_thread": False},
    poolclass=StaticPool,
)
TestingSessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)

client = TestClient(app)


@pytest.fixture(autouse=True)
def isolated_quizzes_db():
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


def test_quiz_grading_flow():
    db = TestingSessionLocal()
    quiz = Quiz(
        title="AI & Machine Learning Assessment",
        time_limit_minutes=10,
        pass_percentage=50.0,
        status="published",
        is_published=True,
    )
    db.add(quiz)
    db.flush()

    q1 = QuizQuestion(
        quiz_id=quiz.id,
        question_text="What is the main function of backpropagation?",
        question_type="single_choice",
        marks=10.0,
        explanation="Backpropagation computes gradients via chain rule.",
    )
    db.add(q1)
    db.flush()

    opt1 = QuizOption(
        question_id=q1.id,
        option_text="Calculate gradients of loss w.r.t weights",
        is_correct=True,
    )
    opt2 = QuizOption(
        question_id=q1.id,
        option_text="Initialize weights randomly",
        is_correct=False,
    )
    db.add_all([opt1, opt2])
    db.commit()
    quiz_id = quiz.id
    q1_id = q1.id
    opt1_id = opt1.id
    db.close()

    client.post(
        "/api/v1/auth/register",
        json={
            "email": "examinee@smartlearn.ai",
            "full_name": "Examinee",
            "password": "pass123password",
            "role": "student",
        },
    )
    token = client.post(
        "/api/v1/auth/login",
        json={"email": "examinee@smartlearn.ai", "password": "pass123password"},
    ).json()["access_token"]
    headers = {"Authorization": f"Bearer {token}"}

    # Unauthenticated access rejected
    assert client.get(f"/api/v1/quizzes/{quiz_id}").status_code == 401

    # Student GET quiz must NOT leak is_correct or explanation before submit
    detail = client.get(f"/api/v1/quizzes/{quiz_id}", headers=headers)
    assert detail.status_code == 200
    d_json = detail.json()
    assert "explanation" not in d_json["questions"][0]
    assert "is_correct" not in d_json["questions"][0]["options"][0]

    # Submit correct answer -> explanation unlocked in attempt response
    sub_res = client.post(
        f"/api/v1/quizzes/{quiz_id}/submit",
        json={"answers": [{"question_id": q1_id, "selected_option_id": opt1_id}]},
        headers=headers,
    )
    assert sub_res.status_code == 200
    res_data = sub_res.json()
    assert res_data["score"] == 10.0
    assert res_data["percentage"] == 100.0
    assert res_data["is_passed"] is True
    assert "chain rule" in res_data["answers"][0]["explanation"]


def test_teacher_assign_grading_queue_unpublish_and_delete():
    from app.models.course import Course, CourseAssignment, Enrollment
    from app.models.user import User
    from app.services.security import get_password_hash

    db = TestingSessionLocal()
    teacher = User(
        email="qt@smartlearn.ai",
        full_name="Quiz Teacher",
        username="quiz_teacher",
        hashed_password=get_password_hash("Pass1234!"),
        role="teacher",
        is_active=True,
        is_verified=True,
        verification_status="APPROVED",
    )
    student = User(
        email="qs@smartlearn.ai",
        full_name="Quiz Student",
        username="quiz_student",
        hashed_password=get_password_hash("Pass1234!"),
        role="student",
        is_active=True,
        is_verified=True,
        verification_status="APPROVED",
    )
    db.add_all([teacher, student])
    db.flush()

    course = Course(
        title="Physics 101",
        description="Mechanics",
        level="Grade 11",
        teacher_id=teacher.id,
        is_published=True,
    )
    db.add(course)
    db.flush()
    db.add(CourseAssignment(course_id=course.id, teacher_id=teacher.id, role_in_course="primary", is_active=True))
    db.add(Enrollment(course_id=course.id, student_id=student.id, status="active"))
    db.commit()
    cid = course.id
    db.close()

    t_tok = client.post(
        "/api/v1/auth/login",
        json={"email": "qt@smartlearn.ai", "password": "Pass1234!"},
    ).json()["access_token"]
    s_tok = client.post(
        "/api/v1/auth/login",
        json={"email": "qs@smartlearn.ai", "password": "Pass1234!"},
    ).json()["access_token"]
    t_h = {"Authorization": f"Bearer {t_tok}"}
    s_h = {"Authorization": f"Bearer {s_tok}"}

    # Teacher creates draft quiz with short answer
    created = client.post(
        "/api/v1/quizzes/",
        json={
            "course_id": cid,
            "title": "Newton Laws Check",
            "pass_percentage": 60.0,
            "max_attempts": 1,
            "questions": [
                {
                    "question_text": "State Newton's Second Law.",
                    "question_type": "short_answer",
                    "marks": 5.0,
                    "correct_answer_text": "F = ma",
                }
            ],
        },
        headers=t_h,
    )
    assert created.status_code == 201, created.text
    qid = created.json()["id"]
    assert created.json()["course_title"] == "Physics 101"

    # Publish and assign with 2 attempts
    assert client.post(f"/api/v1/quizzes/{qid}/approve", headers=t_h).status_code == 200
    assert (
        client.post(
            f"/api/v1/quizzes/{qid}/assign",
            json={"course_id": cid, "max_attempts": 2},
            headers=t_h,
        ).status_code
        == 201
    )

    # Student sees enriched quiz metadata
    stu_list = client.get("/api/v1/quizzes/", headers=s_h)
    assert stu_list.status_code == 200
    match = next(q for q in stu_list.json() if q["id"] == qid)
    assert match["course_title"] == "Physics 101"
    assert match["effective_max_attempts"] == 2
    assert match["can_attempt"] is True

    sa_qid = match["questions"][0]["id"]
    sub = client.post(
        f"/api/v1/quizzes/{qid}/submit",
        json={"answers": [{"question_id": sa_qid, "text_answer": "Force equals mass times acceleration"}]},
        headers=s_h,
    )
    assert sub.status_code == 200
    att_id = sub.json()["id"]
    assert sub.json()["quiz_title"] == "Newton Laws Check"
    assert sub.json()["status"] == "needs_review"

    # Teacher sees submission in grading queue and grades using teacher_feedback
    queue = client.get("/api/v1/quizzes/teacher/grading-queue?status_filter=needs_review", headers=t_h)
    assert queue.status_code == 200
    assert any(a["id"] == att_id for a in queue.json())
    ans_id = sub.json()["answers"][0]["id"]
    graded = client.post(
        f"/api/v1/quizzes/attempts/{att_id}/grade",
        json={
            "grades": [{"answer_id": ans_id, "marks_obtained": 5.0, "teacher_comment": "Clear answer"}],
            "teacher_feedback": "Well explained!",
        },
        headers=t_h,
    )
    assert graded.status_code == 200
    assert graded.json()["teacher_feedback"] == "Well explained!"
    assert graded.json()["status"] == "graded"

    # Unpublish and soft-delete cleanly
    unpub = client.post(f"/api/v1/quizzes/{qid}/unpublish", headers=t_h)
    assert unpub.status_code == 200
    assert unpub.json()["is_published"] is False
    assert client.delete(f"/api/v1/quizzes/{qid}", headers=t_h).status_code == 200
    assert client.get(f"/api/v1/quizzes/{qid}", headers=s_h).status_code == 404
