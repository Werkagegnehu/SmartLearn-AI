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

client = TestClient(app)


@pytest.fixture(autouse=True)
def isolated_study_db():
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


def test_study_planner_and_flashcards():
    client.post(
        "/api/v1/auth/register",
        json={"email": "study_user@smartlearn.ai", "full_name": "Study User", "password": "pass123password", "role": "student"},
    )
    token = client.post(
        "/api/v1/auth/login",
        json={"email": "study_user@smartlearn.ai", "password": "pass123password"},
    ).json()["access_token"]
    headers = {"Authorization": f"Bearer {token}"}

    task_res = client.post(
        "/api/v1/study/tasks",
        json={"title": "Review AI Chapter", "priority": "High"},
        headers=headers,
    )
    assert task_res.status_code == 201
    task_id = task_res.json()["id"]

    comp_res = client.put(f"/api/v1/study/tasks/{task_id}/complete", headers=headers)
    assert comp_res.status_code == 200
    assert comp_res.json()["is_completed"] is True

    deck_res = client.post(
        "/api/v1/study/decks",
        json={"title": "FastAPI Terms", "description": "Backend study"},
        headers=headers,
    )
    assert deck_res.status_code == 201
    deck_id = deck_res.json()["id"]

    card_res = client.post(
        "/api/v1/study/flashcards",
        json={
            "deck_id": deck_id,
            "front_content": "What is dependency injection in FastAPI?",
            "back_content": "Depends()",
        },
        headers=headers,
    )
    assert card_res.status_code == 201
    card_id = card_res.json()["id"]

    rev_res = client.post(
        f"/api/v1/study/flashcards/{card_id}/review",
        json={"quality": 5},
        headers=headers,
    )
    assert rev_res.status_code == 200
    assert rev_res.json()["next_review_date"] is not None
