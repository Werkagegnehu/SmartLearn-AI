from pydantic import BaseModel, ConfigDict
from typing import List, Optional
from datetime import datetime

class StudyTaskBase(BaseModel):
    title: str
    description: Optional[str] = None
    due_date: Optional[datetime] = None
    priority: str = "Medium"

class StudyTaskCreate(StudyTaskBase):
    pass

class StudyTaskResponse(StudyTaskBase):
    id: int
    student_id: int
    is_completed: bool
    created_at: Optional[datetime] = None
    model_config = ConfigDict(from_attributes=True)

class FlashcardBase(BaseModel):
    front_content: str
    back_content: str

class FlashcardCreate(FlashcardBase):
    deck_id: int

class FlashcardResponse(FlashcardBase):
    id: int
    deck_id: int
    next_review_date: Optional[datetime] = None
    model_config = ConfigDict(from_attributes=True)

class FlashcardDeckBase(BaseModel):
    title: str
    description: Optional[str] = None

class FlashcardDeckCreate(FlashcardDeckBase):
    pass

class FlashcardDeckResponse(FlashcardDeckBase):
    id: int
    student_id: int
    created_at: Optional[datetime] = None
    cards: List[FlashcardResponse] = []
    model_config = ConfigDict(from_attributes=True)

class FlashcardReviewSubmit(BaseModel):
    quality: int # 0 to 5, where 0 is complete blackout, 5 is perfect response
