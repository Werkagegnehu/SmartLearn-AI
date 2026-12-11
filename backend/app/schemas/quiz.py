from datetime import datetime
from typing import List, Optional
from pydantic import BaseModel, ConfigDict, Field


class QuizOptionBase(BaseModel):
    id: int
    option_text: str
    model_config = ConfigDict(from_attributes=True)


class QuizOptionCreate(BaseModel):
    option_text: str = Field(..., min_length=1, max_length=1000)
    is_correct: bool = False


class QuizOptionWithAnswer(QuizOptionBase):
    is_correct: bool
    model_config = ConfigDict(from_attributes=True)


class QuizQuestionResponse(BaseModel):
    """Student-safe quiz question response (NO answers or explanations before submission)."""
    id: int
    question_text: str
    question_type: str
    marks: float
    order: int
    options: List[QuizOptionBase] = []
    model_config = ConfigDict(from_attributes=True)


class TeacherQuizQuestionResponse(BaseModel):
    id: int
    question_text: str
    question_type: str
    marks: float
    order: int
    explanation: Optional[str] = None
    correct_answer_text: Optional[str] = None
    source_reference: Optional[str] = None
    is_ai_generated: bool = False
    options: List[QuizOptionWithAnswer] = []
    model_config = ConfigDict(from_attributes=True)


class QuizQuestionCreate(BaseModel):
    question_text: str = Field(..., min_length=2, max_length=3000)
    question_type: str = "single_choice"  # single_choice, multiple_choice, true_false, short_answer
    marks: float = Field(default=1.0, gt=0)
    explanation: Optional[str] = None
    correct_answer_text: Optional[str] = None
    source_reference: Optional[str] = None
    order: int = 1
    options: List[QuizOptionCreate] = Field(default_factory=list)


class QuizCreateRequest(BaseModel):
    course_id: Optional[int] = None
    curriculum_subject_id: Optional[int] = None
    curriculum_unit_id: Optional[int] = None
    curriculum_lesson_id: Optional[int] = None
    title: str = Field(..., min_length=2, max_length=200)
    instructions: Optional[str] = None
    topic: Optional[str] = None
    grade_level: Optional[str] = None
    difficulty: str = "medium"
    language: str = "en"
    source_reference: Optional[str] = None
    time_limit_minutes: int = Field(default=15, ge=1, le=240)
    pass_percentage: float = Field(default=70.0, ge=0.0, le=100.0)
    max_attempts: int = Field(default=1, ge=1, le=20)
    due_at: Optional[datetime] = None
    show_answers_after_submit: bool = True
    questions: List[QuizQuestionCreate] = Field(default_factory=list)


class QuizUpdateRequest(BaseModel):
    course_id: Optional[int] = None
    curriculum_subject_id: Optional[int] = None
    curriculum_unit_id: Optional[int] = None
    curriculum_lesson_id: Optional[int] = None
    title: Optional[str] = None
    instructions: Optional[str] = None
    topic: Optional[str] = None
    grade_level: Optional[str] = None
    difficulty: Optional[str] = None
    language: Optional[str] = None
    source_reference: Optional[str] = None
    time_limit_minutes: Optional[int] = Field(default=None, ge=1, le=240)
    pass_percentage: Optional[float] = Field(default=None, ge=0.0, le=100.0)
    max_attempts: Optional[int] = Field(default=None, ge=1, le=20)
    scheduled_start_at: Optional[datetime] = None
    due_at: Optional[datetime] = None
    show_answers_after_submit: Optional[bool] = None
    change_summary: Optional[str] = None
    questions: Optional[List[QuizQuestionCreate]] = None


class AiQuizGenerateRequest(BaseModel):
    course_id: int
    topic: str = Field(..., min_length=2, max_length=200)
    grade_level: Optional[str] = None
    difficulty: str = "medium"  # easy, medium, hard
    question_count: int = Field(default=5, ge=1, le=20)
    language: str = "en"  # en, am, om, ti
    source_material: Optional[str] = Field(default=None, max_length=6000)
    source_resource_id: Optional[int] = None
    include_short_answer: bool = True
    include_true_false: bool = True
    provider: Optional[str] = None
    model: Optional[str] = None


class QuizAssignRequest(BaseModel):
    course_id: Optional[int] = None
    group_id: Optional[int] = None
    scheduled_at: Optional[datetime] = None
    due_at: Optional[datetime] = None
    max_attempts: int = Field(default=1, ge=1, le=20)


class QuizResponse(BaseModel):
    """Student-facing published quiz payload (no answers leaked)."""
    id: int
    course_id: Optional[int] = None
    course_title: Optional[str] = None
    teacher_name: Optional[str] = None
    title: str
    instructions: Optional[str] = None
    topic: Optional[str] = None
    grade_level: Optional[str] = None
    difficulty: str = "medium"
    language: str = "en"
    status: str = "published"
    time_limit_minutes: int
    pass_percentage: float
    max_attempts: int = 1
    due_at: Optional[datetime] = None
    attempts_used: int = 0
    effective_max_attempts: int = 1
    effective_due_at: Optional[datetime] = None
    last_attempt_id: Optional[int] = None
    last_attempt_status: Optional[str] = None
    last_attempt_percentage: Optional[float] = None
    can_attempt: bool = True
    questions: List[QuizQuestionResponse] = []
    model_config = ConfigDict(from_attributes=True)


class TeacherQuizResponse(BaseModel):
    id: int
    course_id: Optional[int] = None
    course_title: Optional[str] = None
    created_by_teacher_id: Optional[int] = None
    title: str
    instructions: Optional[str] = None
    topic: Optional[str] = None
    grade_level: Optional[str] = None
    difficulty: str = "medium"
    language: str = "en"
    source_reference: Optional[str] = None
    status: str = "draft"
    is_published: bool = False
    is_ai_generated: bool = False
    version_number: int = 1
    time_limit_minutes: int
    pass_percentage: float
    max_attempts: int = 1
    due_at: Optional[datetime] = None
    show_answers_after_submit: bool = True
    submissions_count: int = 0
    pending_reviews_count: int = 0
    assigned_targets_summary: List[str] = Field(default_factory=list)
    questions: List[TeacherQuizQuestionResponse] = []
    created_at: Optional[datetime] = None
    model_config = ConfigDict(from_attributes=True)


class AnswerSubmission(BaseModel):
    question_id: int
    selected_option_id: Optional[int] = None
    text_answer: Optional[str] = None


class QuizSubmission(BaseModel):
    answers: List[AnswerSubmission]


class QuizAttemptAnswerDetail(BaseModel):
    id: int
    question_id: int
    question_text: Optional[str] = None
    question_type: Optional[str] = None
    selected_option_id: Optional[int] = None
    text_answer: Optional[str] = None
    marks_obtained: float
    max_marks: float = 1.0
    is_correct: Optional[bool] = None
    needs_manual_review: bool = False
    teacher_comment: Optional[str] = None
    explanation: Optional[str] = None
    correct_answer_text: Optional[str] = None


class QuizAttemptResponse(BaseModel):
    id: int
    quiz_id: int
    quiz_title: Optional[str] = None
    course_title: Optional[str] = None
    student_id: int
    student_name: Optional[str] = None
    status: str = "submitted"
    started_at: Optional[datetime] = None
    submitted_at: Optional[datetime] = None
    score: float
    max_score: float
    percentage: float
    is_passed: bool
    teacher_feedback: Optional[str] = None
    answers: List[QuizAttemptAnswerDetail] = []
    model_config = ConfigDict(from_attributes=True)


class QuizGradeItem(BaseModel):
    answer_id: int
    marks_obtained: float = Field(..., ge=0)
    is_correct: Optional[bool] = None
    teacher_comment: Optional[str] = None


class QuizAttemptGradeRequest(BaseModel):
    grades: List[QuizGradeItem]
    teacher_feedback: Optional[str] = None
    overall_feedback: Optional[str] = None
