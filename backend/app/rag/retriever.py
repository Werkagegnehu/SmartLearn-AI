from sqlalchemy.orm import Session
from app.models.rag import DocumentChunk
from app.models.document import Document
from app.rag.embeddings import get_embedding_provider
from app.schemas.rag import SearchResultChunk
from typing import List

class RAGRetriever:
    def __init__(self, db: Session):
        self.db = db
        self.embedder = get_embedding_provider()

    def semantic_search(self, query: str, top_k: int = 5, document_id: int = None) -> List[SearchResultChunk]:
        # 1. Generate query embedding
        query_vector = self.embedder.generate_embedding(query)

        # 2. Perform vector similarity search using pgvector (L2 distance or cosine)
        # Using L2 distance (`<->`) as standard example for pgvector.
        db_query = self.db.query(DocumentChunk, Document.title).join(Document)

        if document_id:
            db_query = db_query.filter(DocumentChunk.document_id == document_id)

        # Retrieve top K chunks ordered by embedding distance
        results = db_query.order_by(DocumentChunk.embedding.l2_distance(query_vector)).limit(top_k).all()

        formatted_results = []
        for chunk, title in results:
            # Fake similarity score based on mock behavior for demo
            formatted_results.append(
                SearchResultChunk(
                    document_id=chunk.document_id,
                    document_title=title,
                    page_number=chunk.page_number,
                    text_content=chunk.text_content,
                    similarity_score=0.95
                )
            )

        return formatted_results
