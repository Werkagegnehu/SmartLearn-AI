from pydantic import BaseModel, ConfigDict
from typing import List, Optional
from datetime import datetime

class DocumentBase(BaseModel):
    title: str
    category: str = "General"
    file_path: str
    file_size_mb: float = 1.0
    pages_count: int = 10

class DocumentCreate(DocumentBase):
    pass

class DocumentResponse(DocumentBase):
    id: int
    created_at: Optional[datetime] = None
    current_page: int = 1
    is_completed: bool = False
    progress_percentage: float = 0.0
    model_config = ConfigDict(from_attributes=True)

class ReadingProgressUpdate(BaseModel):
    current_page: int
    total_pages: int
    is_completed: bool = False

class BookmarkCreate(BaseModel):
    page_number: int
    note: Optional[str] = None

class BookmarkResponse(BaseModel):
    id: int
    document_id: int
    page_number: int
    note: Optional[str] = None
    created_at: Optional[datetime] = None
    model_config = ConfigDict(from_attributes=True)
