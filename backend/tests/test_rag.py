import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool
from app.main import app
from app.database.session import Base, get_db
from app.schemas.rag import SearchResultChunk
from app.api.v1.endpoints.rag import RAGRetriever

SQLALCHEMY_DATABASE_URL = "sqlite:///:memory:"

engine = create_engine(
    SQLALCHEMY_DATABASE_URL,
    connect_args={"check_same_thread": False},
    poolclass=StaticPool,
)
TestingSessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)

client = TestClient(app)


class _StubRagAiProvider:
    def generate_response(self, model, messages, **kwargs):
        return "RAG stands for Retrieval-Augmented Generation grounded in Test Doc (Page 1)."


@pytest.fixture(autouse=True)
def setup_db(monkeypatch):
    Base.metadata.create_all(bind=engine)
    prev = app.dependency_overrides.copy()

    def override_get_db():
        db = TestingSessionLocal()
        try:
            yield db
        finally:
            db.close()

    def mock_semantic_search(*args, **kwargs):
        return [
            SearchResultChunk(
                document_id=1,
                document_title="Test Doc",
                page_number=1,
                text_content="Mock RAG Context",
                similarity_score=0.99,
            )
        ]

    monkeypatch.setattr(RAGRetriever, "semantic_search", mock_semantic_search)
    monkeypatch.setattr("app.api.v1.endpoints.rag.get_ai_provider", lambda name=None: _StubRagAiProvider())
    app.dependency_overrides[get_db] = override_get_db
    try:
        yield
    finally:
        app.dependency_overrides = prev


def test_rag_ask_flow():
    client.post(
        "/api/v1/auth/register",
        json={"email": "rag_user@smartlearn.ai", "full_name": "RAG User", "password": "pass123password", "role": "student"},
    )
    token = client.post(
        "/api/v1/auth/login",
        json={"email": "rag_user@smartlearn.ai", "password": "pass123password"},
    ).json()["access_token"]
    headers = {"Authorization": f"Bearer {token}"}

    res = client.post(
        "/api/v1/rag/ask",
        json={"query": "What is RAG?"},
        headers=headers,
    )

    assert res.status_code == 200
    data = res.json()
    assert "answer" in data
    assert len(data["sources"]) > 0
    assert data["sources"][0]["document_title"] == "Test Doc"
