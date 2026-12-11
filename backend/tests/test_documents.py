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

client = TestClient(app)


@pytest.fixture(autouse=True)
def isolated_documents_db():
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

def test_document_flow():
    # Register Student
    s_res = client.post("/api/v1/auth/register", json={"email": "reader@smartlearn.ai", "full_name": "Reader Student", "password": "pass123password", "role": "student"})
    assert s_res.status_code == 201

    s_login = client.post("/api/v1/auth/login", json={"email": "reader@smartlearn.ai", "password": "pass123password"})
    token = s_login.json()["access_token"]
    headers = {"Authorization": f"Bearer {token}"}

    # Create Document
    doc_res = client.post(
        "/api/v1/documents/",
        json={"title": "PostgreSQL 18 Architecture Guide.pdf", "category": "Database Systems", "file_path": "/docs/pg18.pdf", "file_size_mb": 4.5, "pages_count": 120},
        headers=headers
    )
    assert doc_res.status_code == 201
    doc_id = doc_res.json()["id"]

    # Update Progress
    prog_res = client.post(
        f"/api/v1/documents/{doc_id}/progress",
        json={"current_page": 25, "total_pages": 120, "is_completed": False},
        headers=headers
    )
    assert prog_res.status_code == 200
    assert prog_res.json()["current_page"] == 25
