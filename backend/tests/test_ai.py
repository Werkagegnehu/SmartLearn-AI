import os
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


@pytest.fixture(autouse=True)
def isolated_ai_db():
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


client = TestClient(app)


def test_ai_chat_flow():
    client.post(
        "/api/v1/auth/register",
        json={"email": "ai_user@smartlearn.ai", "full_name": "AI User", "password": "pass123password", "role": "student"},
    )
    token = client.post(
        "/api/v1/auth/login",
        json={"email": "ai_user@smartlearn.ai", "password": "pass123password"},
    ).json()["access_token"]
    headers = {"Authorization": f"Bearer {token}"}

    chat_res = client.post(
        "/api/v1/ai/chat",
        json={"message": "Can you explain backpropagation?", "provider": "openai", "model": "gpt-4o"},
        headers=headers,
    )
    assert chat_res.status_code == 200
    c_data = chat_res.json()
    assert "conversation_id" in c_data
    assert "gpt-4o" in c_data["message"]["content"]
    assert "backpropagation" in c_data["message"]["content"]


def test_ai_multilingual_amharic_flow():
    token = client.post(
        "/api/v1/auth/login",
        json={"email": "ai_user@smartlearn.ai", "password": "pass123password"},
    ).json()["access_token"]
    headers = {"Authorization": f"Bearer {token}"}

    res = client.post(
        "/api/v1/ai/chat",
        json={"message": "ሰላም አስተማሪ፣ ስለ ፊዚክስ ትምህርት አስረዳኝ", "provider": "gemini", "model": "gemini-2.5-flash"},
        headers=headers,
    )
    assert res.status_code == 200
    content = res.json()["message"]["content"]
    assert "አማርኛ" in content or "የትምህርት ሚኒስቴር" in content


def test_ai_photomath_equation_solver():
    token = client.post(
        "/api/v1/auth/login",
        json={"email": "ai_user@smartlearn.ai", "password": "pass123password"},
    ).json()["access_token"]
    headers = {"Authorization": f"Bearer {token}"}

    res = client.post(
        "/api/v1/ai/chat",
        json={"message": "solve 2x^2 + 5x - 12 = 0", "provider": "photomath", "model": "photomath-step-solver"},
        headers=headers,
    )
    assert res.status_code == 200
    content = res.json()["message"]["content"]
    assert "Photomath" in content
    assert "Quadratic Formula" in content


def test_ai_deepseek_r1_reasoning():
    token = client.post(
        "/api/v1/auth/login",
        json={"email": "ai_user@smartlearn.ai", "password": "pass123password"},
    ).json()["access_token"]
    headers = {"Authorization": f"Bearer {token}"}

    res = client.post(
        "/api/v1/ai/chat",
        json={"message": "Prove recurrence relation $T(n) = 2T(n/2) + n$", "provider": "deepseek", "model": "deepseek-r1"},
        headers=headers,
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
    assert "openrouter" in provider_ids
    assert "deepseek" in provider_ids
    assert "gemini" in provider_ids
    assert "openai" in provider_ids
    assert "claude" in provider_ids
    openrouter = next(p for p in providers if p["id"] == "openrouter")
    assert "openai/gpt-4o" in openrouter["models"]


def test_openrouter_factory_registration(monkeypatch):
    from app.ai.factory import get_ai_provider
    from app.ai.real_providers import OpenRouterProvider

    monkeypatch.setenv("OPENROUTER_API_KEY", "")
    with pytest.raises(ValueError) as excinfo:
        get_ai_provider("openrouter")
    assert "OPENROUTER_API_KEY is not configured" in str(excinfo.value)

    monkeypatch.setenv("OPENROUTER_API_KEY", "sk-or-v1-mocktestkey")
    provider = get_ai_provider("openrouter")
    assert isinstance(provider, OpenRouterProvider)
    assert provider.api_key == "sk-or-v1-mocktestkey"


def test_openrouter_missing_key_chat_endpoint(monkeypatch):
    client.post(
        "/api/v1/auth/register",
        json={"email": "or_test_user@smartlearn.ai", "full_name": "OR User", "password": "pass123password", "role": "student"},
    )
    login_res = client.post(
        "/api/v1/auth/login",
        json={"email": "or_test_user@smartlearn.ai", "password": "pass123password"},
    ).json()
    token = login_res["access_token"]
    headers = {"Authorization": f"Bearer {token}"}

    monkeypatch.setenv("OPENROUTER_API_KEY", "")
    res = client.post(
        "/api/v1/ai/chat",
        json={"message": "Explain friction", "provider": "openrouter", "model": "openai/gpt-4o"},
        headers=headers,
    )
    assert res.status_code == 502
    assert "OPENROUTER_API_KEY is not configured" in res.json()["detail"]


def test_openrouter_live_chat_endpoint():
    if not os.getenv("OPENROUTER_API_KEY"):
        pytest.skip("OPENROUTER_API_KEY is not set in environment")

    client.post(
        "/api/v1/auth/register",
        json={"email": "live_or_user@smartlearn.ai", "full_name": "Live OR User", "password": "pass123password", "role": "student"},
    )
    login_res = client.post(
        "/api/v1/auth/login",
        json={"email": "live_or_user@smartlearn.ai", "password": "pass123password"},
    ).json()
    token = login_res["access_token"]
    headers = {"Authorization": f"Bearer {token}"}

    res = client.post(
        "/api/v1/ai/chat",
        json={
            "message": "State Newton first law of motion briefly.",
            "provider": "openrouter",
            "model": "openai/gpt-4o",
        },
        headers=headers,
    )
    if res.status_code == 502 and "402" in res.text:
        pytest.skip("OpenRouter API key credits exhausted (HTTP 402) in local environment.")
    assert res.status_code == 200, f"Expected 200 but got {res.status_code}: {res.text}"
    content = res.json()["message"]["content"]
    assert len(content) > 10
    assert "mock fallback" not in content.lower()
    assert "rest" in content.lower() or "motion" in content.lower() or "inertia" in content.lower()
