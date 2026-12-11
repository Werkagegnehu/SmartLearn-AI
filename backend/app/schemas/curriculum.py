from datetime import datetime
from typing import Any, Dict, List, Optional

from pydantic import BaseModel, ConfigDict, Field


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


class CurriculumGradeSummary(BaseModel):
    id: int
    slug: str
    name: str
    grade_number: int
    description: Optional[str] = None
    requires_stream: bool = False
    subjects_count: int = 0
    published_subjects_count: int = 0


class CurriculumStreamSummary(BaseModel):
    id: int
    slug: str
    name: str
    description: Optional[str] = None
    icon: str = "science"
    accent_color: str = "#0891B2"


class PracticeQuestionItem(BaseModel):
    question: str
    options: List[str] = []
    correct_index: int = 0
    explanation: Optional[str] = None


class CurriculumResourceBase(BaseModel):
    title: str
    author: str = "Ethiopian Ministry of Education / Faculty"
    resource_type: str = "Official Textbook Webpage"
    resource_category: str = "external_website"  # direct_pdf, uploaded_pdf, textbook_webpage, external_website, video_lesson
    resource_url: str
    file_path: Optional[str] = None
    file_size_mb: Optional[float] = 0.0
    thumbnail_url: Optional[str] = None
    language: str = "en"
    publication_year: int = 2024
    license: str = "Verify official license"
    verification_status: str = "Pending Verification"
    quality_rating: float = 4.9


class CurriculumResourceCreate(CurriculumResourceBase):
    subject_id: Optional[int] = None
    university_course_id: Optional[int] = None
    unit_id: Optional[int] = None
    source_id: Optional[int] = None


class CurriculumResourceResponse(CurriculumResourceBase):
    id: int
    subject_id: Optional[int] = None
    university_course_id: Optional[int] = None
    unit_id: Optional[int] = None
    library_resource_id: Optional[int] = None
    source_id: Optional[int] = None
    is_verified: bool = False
    is_published: bool = True
    is_archived: bool = False
    http_status_code: Optional[int] = None
    last_verified_at: Optional[datetime] = None
    has_file: bool = False
    file_url: Optional[str] = None
    is_download_permitted: bool = True
    pages_count: int = 1
    current_page: int = 1
    progress_percentage: float = 0.0
    edition: Optional[str] = None
    download_count: int = 0
    created_at: Optional[datetime] = None
    model_config = ConfigDict(from_attributes=True)


class CurriculumVideoSummary(BaseModel):
    id: int
    title: str
    description: Optional[str] = None
    youtube_url: str
    youtube_video_id: str = ""
    source_type: str = "youtube"
    thumbnail_url: Optional[str] = None
    duration_seconds: Optional[int] = None
    channel_title: str = "SmartLearn Academy"
    grade_level: Optional[str] = None
    subject: Optional[str] = None
    unit_title: Optional[str] = None
    unit_id: Optional[int] = None
    language: str = "English"
    is_verified: bool = True
    published: bool = True


class CurriculumQuizSummary(BaseModel):
    id: int
    title: str
    topic: Optional[str] = None
    difficulty: str = "medium"
    time_limit_minutes: int = 15
    pass_percentage: float = 70.0
    max_attempts: int = 1
    questions_count: int = 0
    status: str = "published"
    is_published: bool = True
    curriculum_subject_id: Optional[int] = None
    curriculum_unit_id: Optional[int] = None


class CurriculumLessonResponse(BaseModel):
    id: int
    unit_id: int
    lesson_number: int
    title: str
    content_summary: Optional[str] = None
    content_body: Optional[str] = None
    key_concepts: Optional[str] = None
    learning_outcomes: Optional[str] = None
    textbook_pages: Optional[str] = None
    practice_questions: List[PracticeQuestionItem] = []
    video_id: Optional[int] = None
    resource_id: Optional[int] = None
    library_resource_id: Optional[int] = None
    quiz_id: Optional[int] = None
    estimated_minutes: int = 20
    is_published: bool = True
    is_archived: bool = False
    is_completed: bool = False
    watched_seconds: int = 0
    last_position_seconds: int = 0
    prev_lesson_id: Optional[int] = None
    next_lesson_id: Optional[int] = None
    linked_resource: Optional[CurriculumResourceResponse] = None
    linked_video: Optional[CurriculumVideoSummary] = None
    linked_quiz: Optional[CurriculumQuizSummary] = None
    model_config = ConfigDict(from_attributes=True)


class CurriculumUnitResponse(BaseModel):
    id: int
    subject_id: int
    unit_number: int
    title: str
    description: Optional[str] = None
    learning_objectives: Optional[str] = None
    competencies: Optional[str] = None
    textbook_chapter: Optional[str] = None
    textbook_page_range: Optional[str] = None
    estimated_periods: int = 14
    is_published: bool = True
    is_archived: bool = False
    lessons: List[CurriculumLessonResponse] = []
    completed_lessons_count: int = 0
    resources: List[CurriculumResourceResponse] = []
    videos: List[CurriculumVideoSummary] = []
    quizzes: List[CurriculumQuizSummary] = []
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
    verification_status: str = "Curriculum Catalog Mapped"


class CurriculumSubjectResponse(CurriculumSubjectBase):
    id: int
    curriculum_version_id: int
    curriculum_version_code: Optional[str] = None
    curriculum_version_title: Optional[str] = None
    grade_id: Optional[int] = None
    stream_id: Optional[int] = None
    library_subject_id: Optional[int] = None
    is_common: bool = False
    is_published: bool = True
    is_archived: bool = False
    resources_count: int = 0
    units_count: int = 0
    lessons_count: int = 0
    verified_textbooks_count: int = 0
    web_resources_count: int = 0
    videos_count: int = 0
    quizzes_count: int = 0
    has_approved_content: bool = False
    progress_percentage: float = 0.0
    is_enrolled: bool = False
    model_config = ConfigDict(from_attributes=True)


class CurriculumContinueItem(BaseModel):
    item_type: str  # "lesson", "textbook", "subject"
    subject_id: int
    subject_name: str
    grade_level: str
    stream: str = "General"
    unit_id: Optional[int] = None
    unit_title: Optional[str] = None
    lesson_id: Optional[int] = None
    library_resource_id: Optional[int] = None
    title: str
    subtitle: str
    progress_percentage: float = 0.0


class CurriculumSubjectDetailResponse(CurriculumSubjectResponse):
    units: List[CurriculumUnitResponse] = []
    resources: List[CurriculumResourceResponse] = []
    textbooks: List[CurriculumResourceResponse] = []
    web_resources: List[CurriculumResourceResponse] = []
    videos: List[CurriculumVideoSummary] = []
    quizzes: List[CurriculumQuizSummary] = []
    continue_lesson: Optional[CurriculumLessonResponse] = None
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
    education_level_id: Optional[int] = None
    version_code: str
    title: str
    education_level: str
    effective_year: str
    effective_from: Optional[datetime] = None
    status: str
    is_default: bool = False
    description: Optional[str] = None
    subjects_count: int = 0
    model_config = ConfigDict(from_attributes=True)


class CurriculumEnrollmentResponse(BaseModel):
    id: int
    student_id: int
    subject_id: Optional[int] = None
    university_course_id: Optional[int] = None
    course_id: Optional[int] = None
    enrolled_at: Optional[datetime] = None
    is_completed: bool = False
    progress_percentage: float = 0.0
    model_config = ConfigDict(from_attributes=True)


class CurriculumEnrollmentStatus(BaseModel):
    is_enrolled: bool
    is_completed: bool = False
    progress_percentage: float = 0.0
    enrolled_at: Optional[datetime] = None


class LessonProgressRequest(BaseModel):
    is_completed: bool = True
    watched_seconds: int = 0
    last_position_seconds: int = 0


class UnifiedSearchResultItem(BaseModel):
    id: int
    category: str
    title: str
    subtitle: str
    badge: Optional[str] = None
    grade_or_level: Optional[str] = None
    target_type: str
    target_id: int
    parent_id: Optional[int] = None


class UnifiedSearchResponse(BaseModel):
    query: str
    total_results: int
    results: List[UnifiedSearchResultItem]


class TvetSectorResponse(BaseModel):
    id: str
    title: str
    icon: str
    description: str
    qualifications: List[str]
    programs: List[str]


# ==========================================
# ADMIN CURRICULUM MANAGER SCHEMAS
# ==========================================

class CurriculumVersionCreate(BaseModel):
    institution_id: Optional[int] = None
    education_level_id: Optional[int] = None
    version_code: str = Field(..., min_length=2, max_length=64)
    title: str = Field(..., min_length=2, max_length=200)
    education_level: str = "Secondary & Preparatory (Grades 9-12)"
    effective_year: str = "2023/2024 - Present"
    status: str = "Active"
    is_default: bool = False
    description: Optional[str] = None


class CurriculumVersionUpdate(BaseModel):
    title: Optional[str] = None
    effective_year: Optional[str] = None
    status: Optional[str] = None
    is_default: Optional[bool] = None
    description: Optional[str] = None


class CurriculumSubjectCreate(BaseModel):
    name: str = Field(..., min_length=2, max_length=160)
    code: str = Field(..., min_length=2, max_length=64)
    grade_level: str
    stream: str = "General"
    curriculum_version_id: Optional[int] = None
    description: Optional[str] = None
    learning_objectives: Optional[str] = None
    icon: str = "menu_book"
    color_hex: str = "#4338CA"
    order_index: int = 1
    is_common: bool = False
    is_official: bool = True
    is_published: bool = True


class CurriculumSubjectUpdate(BaseModel):
    name: Optional[str] = None
    code: Optional[str] = None
    grade_level: Optional[str] = None
    stream: Optional[str] = None
    curriculum_version_id: Optional[int] = None
    description: Optional[str] = None
    learning_objectives: Optional[str] = None
    icon: Optional[str] = None
    color_hex: Optional[str] = None
    order_index: Optional[int] = None
    is_common: Optional[bool] = None
    is_published: Optional[bool] = None
    is_archived: Optional[bool] = None
    verification_status: Optional[str] = None


class ReorderIdsRequest(BaseModel):
    ordered_ids: List[int] = Field(..., min_length=1)


class CurriculumUnitCreate(BaseModel):
    unit_number: int = Field(..., ge=1)
    title: str = Field(..., min_length=2, max_length=255)
    description: Optional[str] = None
    learning_objectives: Optional[str] = None
    competencies: Optional[str] = None
    textbook_chapter: Optional[str] = None
    textbook_page_range: Optional[str] = None
    estimated_periods: int = Field(default=12, ge=1, le=120)
    is_published: bool = True


class CurriculumUnitUpdate(BaseModel):
    unit_number: Optional[int] = Field(default=None, ge=1)
    title: Optional[str] = None
    description: Optional[str] = None
    learning_objectives: Optional[str] = None
    competencies: Optional[str] = None
    textbook_chapter: Optional[str] = None
    textbook_page_range: Optional[str] = None
    estimated_periods: Optional[int] = Field(default=None, ge=1, le=120)
    is_published: Optional[bool] = None
    is_archived: Optional[bool] = None


class CurriculumLessonCreate(BaseModel):
    lesson_number: int = Field(..., ge=1)
    title: str = Field(..., min_length=2, max_length=255)
    content_summary: Optional[str] = None
    content_body: Optional[str] = None
    key_concepts: Optional[str] = None
    learning_outcomes: Optional[str] = None
    textbook_pages: Optional[str] = None
    practice_questions: List[PracticeQuestionItem] = []
    video_id: Optional[int] = None
    resource_id: Optional[int] = None
    quiz_id: Optional[int] = None
    estimated_minutes: int = Field(default=20, ge=1, le=240)
    is_published: bool = True


class CurriculumLessonUpdate(BaseModel):
    lesson_number: Optional[int] = Field(default=None, ge=1)
    title: Optional[str] = None
    content_summary: Optional[str] = None
    content_body: Optional[str] = None
    key_concepts: Optional[str] = None
    learning_outcomes: Optional[str] = None
    textbook_pages: Optional[str] = None
    practice_questions: Optional[List[PracticeQuestionItem]] = None
    video_id: Optional[int] = None
    resource_id: Optional[int] = None
    quiz_id: Optional[int] = None
    estimated_minutes: Optional[int] = Field(default=None, ge=1, le=240)
    is_published: Optional[bool] = None
    is_archived: Optional[bool] = None


class VerifyUrlRequest(BaseModel):
    url: str = Field(..., min_length=8, max_length=1000)
    expected_category: str = "direct_pdf"


class VerifyUrlResponse(BaseModel):
    is_valid: bool
    is_pdf: bool
    http_status_code: Optional[int] = None
    mime_type: Optional[str] = None
    pages_count: Optional[int] = None
    file_size_bytes: Optional[int] = None
    content_hash: Optional[str] = None
    final_url: str
    error: Optional[str] = None
    verified_at: datetime


class DirectPdfResourceCreate(BaseModel):
    subject_id: int
    unit_id: Optional[int] = None
    source_id: Optional[int] = None
    title: str = Field(..., min_length=2, max_length=255)
    author: str = "Ethiopian Ministry of Education"
    edition: Optional[str] = "2023 MoE Edition"
    language: str = "en"
    publication_year: int = 2024
    license: str = "Official MoE / Authorized Open Educational Access"
    resource_url: str = Field(..., min_length=8, max_length=1000)
    import_to_server: bool = True
    is_download_permitted: bool = True
    is_published: bool = True


class WebResourceCreate(BaseModel):
    subject_id: int
    unit_id: Optional[int] = None
    source_id: Optional[int] = None
    title: str = Field(..., min_length=2, max_length=255)
    author: str = "Ethiopian Ministry of Education"
    resource_category: str = "textbook_webpage"  # textbook_webpage or external_website
    resource_url: str = Field(..., min_length=8, max_length=1000)
    language: str = "en"
    publication_year: int = 2024
    license: str = "External Reference — Verify Terms on Portal"
    verify_reachability: bool = True
    is_published: bool = True


class CurriculumResourceUpdate(BaseModel):
    title: Optional[str] = None
    author: Optional[str] = None
    unit_id: Optional[int] = None
    source_id: Optional[int] = None
    language: Optional[str] = None
    publication_year: Optional[int] = None
    license: Optional[str] = None
    is_published: Optional[bool] = None
    is_archived: Optional[bool] = None
    is_verified: Optional[bool] = None
    verification_status: Optional[str] = None


class ReplaceResourceRequest(BaseModel):
    new_title: Optional[str] = None
    new_url: Optional[str] = None
    new_edition: Optional[str] = None
    archive_old: bool = True


class CoverageSubjectItem(BaseModel):
    subject_id: int
    code: str
    name: str
    grade_level: str
    stream: str
    is_common: bool = False
    is_published: bool = True
    units_count: int = 0
    lessons_count: int = 0
    verified_textbooks_count: int = 0
    web_resources_count: int = 0
    videos_count: int = 0
    quizzes_count: int = 0
    broken_links_count: int = 0
    missing_items: List[str] = []


class CoverageReportResponse(BaseModel):
    total_subjects: int
    subjects_with_units: int
    subjects_with_lessons: int
    subjects_with_verified_textbooks: int
    subjects_with_videos: int
    subjects_with_quizzes: int
    broken_links_total: int
    groups: Dict[str, List[CoverageSubjectItem]]
    items: List[CoverageSubjectItem]


class CurriculumBulkImportRow(BaseModel):
    grade_level: str
    stream: Optional[str] = None
    subject_code: str
    subject_name: str
    unit_number: Optional[int] = None
    unit_title: Optional[str] = None
    unit_objectives: Optional[str] = None
    textbook_chapter: Optional[str] = None
    textbook_page_range: Optional[str] = None
    lesson_number: Optional[int] = None
    lesson_title: Optional[str] = None
    learning_outcomes: Optional[str] = None
    content_body: Optional[str] = None
    key_concepts: Optional[str] = None
    textbook_pages: Optional[str] = None


class CurriculumBulkImportRequest(BaseModel):
    format: str = "json"  # "json" or "csv"
    rows: List[CurriculumBulkImportRow] = []
    csv_text: Optional[str] = None


class CurriculumBulkImportResult(BaseModel):
    total_rows: int
    subjects_created_or_matched: int
    units_created_or_updated: int
    lessons_created_or_updated: int
    errors: List[str] = []
