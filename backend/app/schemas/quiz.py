from pydantic import BaseModel, ConfigDict
from typing import List, Optional
from datetime import datetime

class QuizOptionBase(BaseModel):
    id: int
    option_text: str

class QuizOptionWithAnswer(QuizOptionBase):
    is_correct: bool
    model_config = ConfigDict(from_attributes=True)

class QuizQuestionResponse(BaseModel):
    id: int
    question_text: str
    question_type: str
    marks: float
    order: int
    options: List[QuizOptionBase] = []
    explanation: Optional[str] = None
    model_config = ConfigDict(from_attributes=True)

class QuizResponse(BaseModel):
    id: int
    course_id: Optional[int] = None
    title: str
    instructions: Optional[str] = None
    time_limit_minutes: int
    pass_percentage: float
    questions: List[QuizQuestionResponse] = []
    model_config = ConfigDict(from_attributes=True)

class AnswerSubmission(BaseModel):
    question_id: int
    selected_option_id: Optional[int] = None
    text_answer: Optional[str] = None

class QuizSubmission(BaseModel):
    answers: List[AnswerSubmission]

class QuizAttemptResponse(BaseModel):
    id: int
    quiz_id: int
    student_id: int
    started_at: Optional[datetime] = None
    submitted_at: Optional[datetime] = None
    score: float
    max_score: float
    percentage: float
    is_passed: bool
    model_config = ConfigDict(from_attributes=True)
