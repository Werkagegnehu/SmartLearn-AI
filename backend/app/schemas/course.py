from datetime import datetime
from typing import List, Optional
from pydantic import BaseModel, ConfigDict


class CategoryBase(BaseModel):
    name: str
    description: Optional[str] = None
    icon: Optional[str] = None


class CategoryResponse(CategoryBase):
    id: int
    model_config = ConfigDict(from_attributes=True)


class LessonBase(BaseModel):
    title: str
    content: Optional[str] = None
    youtube_url: Optional[str] = None
    youtube_video_id: Optional[str] = None
    duration_minutes: int = 10
    order: int = 1
    is_preview: bool = False
    notes: Optional[str] = None


class LessonCreate(LessonBase):
    module_id: int


class LessonUpdate(BaseModel):
    title: Optional[str] = None
    content: Optional[str] = None
    youtube_url: Optional[str] = None
    youtube_video_id: Optional[str] = None
    duration_minutes: Optional[int] = None
    order: Optional[int] = None
    is_preview: Optional[bool] = None
    notes: Optional[str] = None


class LessonResponse(LessonBase):
    id: int
    module_id: int
    is_completed: bool = False
    model_config = ConfigDict(from_attributes=True)


class ModuleBase(BaseModel):
    title: str
    description: Optional[str] = None
    order: int = 1


class ModuleCreate(ModuleBase):
    course_id: int


class ModuleResponse(ModuleBase):
    id: int
    course_id: int
    lessons: List[LessonResponse] = []
    model_config = ConfigDict(from_attributes=True)


class CourseBase(BaseModel):
    title: str
    description: str
    level: str = "Beginner"
    category_id: Optional[int] = None
    thumbnail_url: Optional[str] = None
    rating: float = 4.8
    enrollment_count: int = 0
    estimated_hours: float = 10.0
    prerequisites: Optional[str] = None
    tags: Optional[str] = None
    curriculum_subject_id: Optional[int] = None
    grade_level: Optional[str] = None
    stream: Optional[str] = None


class CourseCreate(CourseBase):
    teacher_id: Optional[int] = None
    co_teacher_ids: List[int] = []
    is_published: bool = True


class CourseUpdate(BaseModel):
    title: Optional[str] = None
    description: Optional[str] = None
    level: Optional[str] = None
    category_id: Optional[int] = None
    thumbnail_url: Optional[str] = None
    estimated_hours: Optional[float] = None
    prerequisites: Optional[str] = None
    tags: Optional[str] = None
    curriculum_subject_id: Optional[int] = None
    grade_level: Optional[str] = None
    stream: Optional[str] = None
    is_published: Optional[bool] = None
    teacher_id: Optional[int] = None


class CourseTeacherSummary(BaseModel):
    id: int
    full_name: str
    username: Optional[str] = None
    avatar_url: Optional[str] = None
    institution: Optional[str] = None
    department: Optional[str] = None
    role_in_course: str = "primary"
    verification_status: str = "APPROVED"


class CourseResponse(CourseBase):
    id: int
    teacher_id: int
    is_published: bool
    deleted_at: Optional[datetime] = None
    created_at: Optional[datetime] = None
    modules: List[ModuleResponse] = []
    is_enrolled: bool = False
    progress_percentage: float = 0.0
    teacher_name: Optional[str] = None
    assigned_teachers: List[CourseTeacherSummary] = []
    model_config = ConfigDict(from_attributes=True)


class CourseAssignTeacherRequest(BaseModel):
    teacher_id: int
    role_in_course: str = "primary"  # primary, co_teacher


class AdminEnrollStudentRequest(BaseModel):
    student_id: int


class CourseAssignmentRequestCreate(BaseModel):
    reason: Optional[str] = None


class CourseAssignmentRequestResponse(BaseModel):
    id: int
    teacher_id: int
    teacher_name: Optional[str] = None
    course_id: int
    course_title: Optional[str] = None
    reason: Optional[str] = None
    status: str
    review_note: Optional[str] = None
    created_at: Optional[datetime] = None
    reviewed_at: Optional[datetime] = None
    model_config = ConfigDict(from_attributes=True)


class ContentIssueReportCreate(BaseModel):
    course_id: Optional[int] = None
    video_id: Optional[int] = None
    reason: str
    details: Optional[str] = None


class EnrollmentResponse(BaseModel):
    id: int
    course_id: int
    student_id: int
    status: str = "active"
    enrolled_at: Optional[datetime] = None
    is_completed: bool = False
    progress_percentage: float = 0.0
    model_config = ConfigDict(from_attributes=True)


class LessonProgressUpdate(BaseModel):
    is_completed: bool
    watched_seconds: int = 0
