from pydantic import BaseModel, ConfigDict
from typing import Optional, List
from datetime import datetime

class InstitutionBase(BaseModel):
    name: str
    code: str
    institution_type: str = "Ministry"
    city: str = "Addis Ababa"
    country: str = "Ethiopia"
    website: Optional[str] = None
    is_verified: bool = True

class InstitutionCreate(InstitutionBase):
    pass

class InstitutionResponse(InstitutionBase):
    id: int
    created_at: Optional[datetime] = None
    model_config = ConfigDict(from_attributes=True)

class CurriculumLessonResponse(BaseModel):
    id: int
    unit_id: int
    lesson_number: int
    title: str
    content_summary: Optional[str] = None
    key_concepts: Optional[str] = None
    learning_outcomes: Optional[str] = None
    model_config = ConfigDict(from_attributes=True)

class CurriculumUnitResponse(BaseModel):
    id: int
    subject_id: int
    unit_number: int
    title: str
    description: Optional[str] = None
    competencies: Optional[str] = None
    estimated_periods: int = 14
    lessons: List[CurriculumLessonResponse] = []
    model_config = ConfigDict(from_attributes=True)

class CurriculumResourceBase(BaseModel):
    title: str
    author: str = "Ethiopian Ministry of Education / Faculty"
    resource_type: str = "Textbook"
    resource_url: str
    file_path: Optional[str] = None
    file_size_mb: Optional[float] = 2.5
    thumbnail_url: Optional[str] = None
    language: str = "en"
    publication_year: int = 2024
    license: str = "Official MoE Open Access / Educational Fair Use"
    verification_status: str = "Verified Official"
    quality_rating: float = 4.9

class CurriculumResourceCreate(CurriculumResourceBase):
    subject_id: Optional[int] = None
    university_course_id: Optional[int] = None
    unit_id: Optional[int] = None

class CurriculumResourceResponse(CurriculumResourceBase):
    id: int
    subject_id: Optional[int] = None
    university_course_id: Optional[int] = None
    unit_id: Optional[int] = None
    download_count: int = 0
    created_at: Optional[datetime] = None
    model_config = ConfigDict(from_attributes=True)

class CurriculumSubjectBase(BaseModel):
    name: str
    code: str
    grade_level: str
    stream: str = "General"
    description: Optional[str] = None
    learning_objectives: Optional[str] = None
    icon: Optional[str] = None
    color_hex: Optional[str] = "#4338CA"
    order_index: int = 1
    is_official: bool = True
    verification_status: str = "Verified MoE"

class CurriculumSubjectResponse(CurriculumSubjectBase):
    id: int
    curriculum_version_id: int
    resources_count: int = 0
    units_count: int = 0
    model_config = ConfigDict(from_attributes=True)

class CurriculumSubjectDetailResponse(CurriculumSubjectBase):
    id: int
    curriculum_version_id: int
    units: List[CurriculumUnitResponse] = []
    resources: List[CurriculumResourceResponse] = []
    model_config = ConfigDict(from_attributes=True)

class UniversityCourseBase(BaseModel):
    course_code: str
    course_title: str
    credit_hours: float = 3.0
    lecture_hours: int = 3
    lab_hours: int = 2
    year_level: int = 1
    semester: int = 1
    prerequisites: Optional[str] = None
    course_description: Optional[str] = None
    syllabus: Optional[str] = None
    learning_outcomes: Optional[str] = None
    is_common_course: bool = False

class UniversityCourseResponse(UniversityCourseBase):
    id: int
    program_id: int
    resources: List[CurriculumResourceResponse] = []
    model_config = ConfigDict(from_attributes=True)

class UniversityProgramResponse(BaseModel):
    id: int
    institution_id: int
    faculty_or_college: str
    department: str
    degree_type: str = "BSc"
    duration_years: int = 4
    total_credit_hours: float = 138.0
    description: Optional[str] = None
    courses: List[UniversityCourseResponse] = []
    model_config = ConfigDict(from_attributes=True)

class CurriculumVersionResponse(BaseModel):
    id: int
    institution_id: int
    version_code: str
    title: str
    education_level: str
    effective_year: str
    status: str
    description: Optional[str] = None
    subjects: List[CurriculumSubjectResponse] = []
    model_config = ConfigDict(from_attributes=True)
