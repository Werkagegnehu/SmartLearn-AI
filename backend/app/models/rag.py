from sqlalchemy import Column, Integer, String, Text, ForeignKey, JSON
from sqlalchemy.orm import relationship
from app.database.session import Base
from app.core.config import settings

# Resilient Vector definition for PostgreSQL pgvector with SQLite fallback
try:
    from pgvector.sqlalchemy import Vector
    EmbeddingType = Vector(1536)
except Exception:
    EmbeddingType = JSON

class DocumentChunk(Base):
    __tablename__ = "document_chunks"

    id = Column(Integer, primary_key=True, index=True)
    document_id = Column(Integer, ForeignKey("documents.id"), nullable=False)
    page_number = Column(Integer, default=1)
    chunk_index = Column(Integer, default=0)
    text_content = Column(Text, nullable=False)

    # 1536 is standard for modern text-embedding models (OpenAI/Gemini/Claude)
    embedding = Column(EmbeddingType, nullable=True)

    document = relationship("Document")
