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

Base.metadata.create_all(bind=engine)

def override_get_db():
    db = TestingSessionLocal()
    try:
        yield db
    finally:
        db.close()

app.dependency_overrides[get_db] = override_get_db

client = TestClient(app)

def test_quiz_grading_flow():
    app.dependency_overrides[get_db] = override_get_db
    Base.metadata.create_all(bind=engine)
    # Setup test quiz in DB
    db = TestingSessionLocal()
    quiz = Quiz(title="AI & Machine Learning Assessment", time_limit_minutes=10, pass_percentage=50.0)
    db.add(quiz)
    db.flush()

    q1 = QuizQuestion(quiz_id=quiz.id, question_text="What is the main function of backpropagation?", marks=10.0)
    db.add(q1)
    db.flush()

    opt1 = QuizOption(question_id=q1.id, option_text="Calculate gradients of loss w.r.t weights", is_correct=True)
    opt2 = QuizOption(question_id=q1.id, option_text="Initialize weights randomly", is_correct=False)
    db.add_all([opt1, opt2])
    db.commit()
    quiz_id = quiz.id
    q1_id = q1.id
    opt1_id = opt1.id
    db.close()

    # Register & Login Student
    s_res = client.post("/api/v1/auth/register", json={"email": "examinee@smartlearn.ai", "full_name": "Examinee", "password": "pass123password", "role": "student"})
    token = client.post("/api/v1/auth/login", json={"email": "examinee@smartlearn.ai", "password": "pass123password"}).json()["access_token"]
    headers = {"Authorization": f"Bearer {token}"}

    # Submit Correct Answer
    sub_res = client.post(
        f"/api/v1/quizzes/{quiz_id}/submit",
        json={"answers": [{"question_id": q1_id, "selected_option_id": opt1_id}]},
        headers=headers
    )
    assert sub_res.status_code == 200
    res_data = sub_res.json()
    assert res_data["score"] == 10.0
    assert res_data["percentage"] == 100.0
    assert res_data["is_passed"] == True
