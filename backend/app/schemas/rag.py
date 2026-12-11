from pydantic import BaseModel
from typing import List, Optional

class SearchQuery(BaseModel):
    query: str
    top_k: int = 5
    document_id: Optional[int] = None

class SearchResultChunk(BaseModel):
    document_id: int
    document_title: str
    page_number: int
    text_content: str
    similarity_score: float

class RAGAnswerRequest(BaseModel):
    query: str
    document_id: Optional[int] = None
    provider: str = "openrouter"
    model: str = "openai/gpt-4o"

class RAGAnswerResponse(BaseModel):
    answer: str
    sources: List[SearchResultChunk]
