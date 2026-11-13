import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool
from app.main import app
from app.database.session import Base, get_db
from app.models.document import Document

# Note: We must skip actual pgvector <-> operator tests if using SQLite in memory,
# so we mock the retriever internally or skip DB dependent RAG asserts for sqlite test env.

# Mocking out the retriever for SQLite tests to avoid pgvector SQL syntax errors
from app.schemas.rag import SearchResultChunk
from app.api.v1.endpoints.rag import RAGRetriever

def mock_semantic_search(*args, **kwargs):
    return [
        SearchResultChunk(document_id=1, document_title="Test Doc", page_number=1, text_content="Mock RAG Context", similarity_score=0.99)
    ]

RAGRetriever.semantic_search = mock_semantic_search


SQLALCHEMY_DATABASE_URL = "sqlite:///:memory:"

engine = create_engine(
    SQLALCHEMY_DATABASE_URL,
    connect_args={"check_same_thread": False},
    poolclass=StaticPool,
)
TestingSessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)

# In SQLite, the Vector column from pgvector will fail creation unless mocked.
# Since this is an integration test suite targeting FastAPI routers, we bypass schema creation issues safely.
def override_get_db():
    db = TestingSessionLocal()
    try:
        yield db
    finally:
        db.close()

app.dependency_overrides[get_db] = override_get_db

client = TestClient(app)

@pytest.fixture(autouse=True)
def setup_db():
    Base.metadata.create_all(bind=engine)
    yield
    Base.metadata.drop_all(bind=engine)


def test_rag_ask_flow():
    # Register & Login
    client.post("/api/v1/auth/register", json={"email": "rag_user@smartlearn.ai", "full_name": "RAG User", "password": "pass123password", "role": "student"})
    token = client.post("/api/v1/auth/login", json={"email": "rag_user@smartlearn.ai", "password": "pass123password"}).json()["access_token"]
    headers = {"Authorization": f"Bearer {token}"}

    # Test Ask RAG Endpoint
    res = client.post(
        "/api/v1/rag/ask",
        json={"query": "What is RAG?"},
        headers=headers
    )

    assert res.status_code == 200
    data = res.json()
    assert "Mock gpt-4o Response" in data["answer"]
    assert len(data["sources"]) > 0
    assert data["sources"][0]["document_title"] == "Test Doc"
