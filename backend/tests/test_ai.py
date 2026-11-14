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
    assert "gpt-4o" in c_data["message"]["content"]
    assert "backpropagation" in c_data["message"]["content"]

def test_ai_multilingual_amharic_flow():
    token = client.post("/api/v1/auth/login", json={"email": "ai_user@smartlearn.ai", "password": "pass123password"}).json()["access_token"]
    headers = {"Authorization": f"Bearer {token}"}

    res = client.post(
        "/api/v1/ai/chat",
        json={"message": "ሰላም አስተማሪ፣ ስለ ፊዚክስ ትምህርት አስረዳኝ", "provider": "gemini", "model": "gemini-2.5-flash"},
        headers=headers
    )
    assert res.status_code == 200
    content = res.json()["message"]["content"]
    assert "አማርኛ" in content or "የትምህርት ሚኒስቴር" in content

def test_ai_photomath_equation_solver():
    token = client.post("/api/v1/auth/login", json={"email": "ai_user@smartlearn.ai", "password": "pass123password"}).json()["access_token"]
    headers = {"Authorization": f"Bearer {token}"}

    res = client.post(
        "/api/v1/ai/chat",
        json={"message": "solve 2x^2 + 5x - 12 = 0", "provider": "photomath", "model": "photomath-step-solver"},
        headers=headers
    )
    assert res.status_code == 200
    content = res.json()["message"]["content"]
    assert "Photomath" in content
    assert "Quadratic Formula" in content

def test_ai_deepseek_r1_reasoning():
    token = client.post("/api/v1/auth/login", json={"email": "ai_user@smartlearn.ai", "password": "pass123password"}).json()["access_token"]
    headers = {"Authorization": f"Bearer {token}"}

    res = client.post(
        "/api/v1/ai/chat",
        json={"message": "Prove recurrence relation $T(n) = 2T(n/2) + n$", "provider": "deepseek", "model": "deepseek-r1"},
        headers=headers
    )
    assert res.status_code == 200
    content = res.json()["message"]["content"]
    assert "DeepSeek R1 Thinking Process" in content
    assert "Master Theorem" in content

def test_ai_providers_list():
    res = client.get("/api/v1/ai/providers")
    assert res.status_code == 200
    providers = res.json()
    provider_ids = [p["id"] for p in providers]
    assert "deepseek" in provider_ids
    assert "gemini" in provider_ids
    assert "openai" in provider_ids
    assert "claude" in provider_ids
