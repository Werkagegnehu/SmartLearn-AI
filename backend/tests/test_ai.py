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

def test_ai_chat_flow():
    # Register & Login
    client.post("/api/v1/auth/register", json={"email": "ai_user@smartlearn.ai", "full_name": "AI User", "password": "pass123password", "role": "student"})
    token = client.post("/api/v1/auth/login", json={"email": "ai_user@smartlearn.ai", "password": "pass123password"}).json()["access_token"]
    headers = {"Authorization": f"Bearer {token}"}

    # Start new chat
    chat_res = client.post(
        "/api/v1/ai/chat",
        json={"message": "Can you explain backpropagation?", "provider": "openai", "model": "gpt-4o"},
        headers=headers
    )
    assert chat_res.status_code == 200
    c_data = chat_res.json()
    assert "conversation_id" in c_data
    assert "Mock gpt-4o Response" in c_data["message"]["content"]
    assert "backpropagation" in c_data["message"]["content"]
