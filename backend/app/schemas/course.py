from pydantic import BaseModel, ConfigDict
from typing import List, Optional
from datetime import datetime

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

class CourseCreate(CourseBase):
    pass

class CourseResponse(CourseBase):
    id: int
    teacher_id: int
    is_published: bool
    created_at: Optional[datetime] = None
    modules: List[ModuleResponse] = []
    is_enrolled: bool = False
    progress_percentage: float = 0.0
    model_config = ConfigDict(from_attributes=True)

class EnrollmentResponse(BaseModel):
    id: int
    course_id: int
    student_id: int
    enrolled_at: Optional[datetime] = None
    is_completed: bool = False
    progress_percentage: float = 0.0
    model_config = ConfigDict(from_attributes=True)

class LessonProgressUpdate(BaseModel):
    is_completed: bool
    watched_seconds: int = 0
