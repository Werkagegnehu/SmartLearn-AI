from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session
from app.database.session import get_db
from app.models.user import User
from app.models.document import Document
from app.models.rag import DocumentChunk
from app.schemas.rag import SearchQuery, SearchResultChunk, RAGAnswerRequest, RAGAnswerResponse
from app.api.deps import get_current_user, get_current_active_teacher_or_admin
from app.rag.embeddings import get_embedding_provider
from app.rag.retriever import RAGRetriever
from app.ai.factory import get_ai_provider

router = APIRouter()

@router.post("/ingest/{document_id}", status_code=status.HTTP_202_ACCEPTED)
def ingest_document_for_rag(
    document_id: int,
    db: Session = Depends(get_db),
    teacher: User = Depends(get_current_active_teacher_or_admin)
):
    """
    Trigger mock pipeline to chunk and embed a document for pgvector RAG semantic search.
    """
    doc = db.query(Document).filter(Document.id == document_id).first()
    if not doc:
        raise HTTPException(status_code=404, detail="Document not found")

    # Mocking extraction, chunking, and embedding logic
    embedder = get_embedding_provider()

    # Clean previous chunks if any
    db.query(DocumentChunk).filter(DocumentChunk.document_id == document_id).delete()

    mock_texts = [
        "Vector embeddings allow models to understand the semantic meaning of text.",
        "PostgreSQL pgvector extension enables fast similarity search (HNSW/IVFFlat).",
        "RAG (Retrieval-Augmented Generation) prevents AI hallucination by grounding answers in retrieved context."
    ]

    for i, txt in enumerate(mock_texts):
        chunk = DocumentChunk(
            document_id=doc.id,
            page_number=i + 1,
            chunk_index=i,
            text_content=txt,
            embedding=embedder.generate_embedding(txt)
        )
        db.add(chunk)

    db.commit()
    return {"status": "success", "message": f"Document {doc.title} ingested and vectorized successfully."}

@router.post("/search", response_model=list[SearchResultChunk])
def semantic_search(
    req: SearchQuery,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    retriever = RAGRetriever(db)
    return retriever.semantic_search(query=req.query, top_k=req.top_k, document_id=req.document_id)

@router.post("/ask", response_model=RAGAnswerResponse)
def ask_document_rag(
    req: RAGAnswerRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    # 1. Retrieve Context
    retriever = RAGRetriever(db)
    sources = retriever.semantic_search(query=req.query, top_k=3, document_id=req.document_id)

    # 2. Build Context String
    context_str = "\n\n".join([f"[Source: {s.document_title}, Page: {s.page_number}]: {s.text_content}" for s in sources])

    # 3. Prompt AI
    system_prompt = "You are an AI Tutor. Answer the user's question ONLY using the provided Context. Always cite the Source and Page number in your answer."
    user_prompt = f"Context:\n{context_str}\n\nQuestion: {req.query}"

    messages = [
        {"role": "system", "content": system_prompt},
        {"role": "user", "content": user_prompt}
    ]

    ai_provider = get_ai_provider(req.provider)
    answer = ai_provider.generate_response(req.model, messages)

    return RAGAnswerResponse(
        answer=answer,
        sources=sources
    )
