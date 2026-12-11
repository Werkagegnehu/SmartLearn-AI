from datetime import datetime
from typing import List, Optional

from pydantic import BaseModel, ConfigDict, Field


class EducationLevelResponse(BaseModel):
    id: int
    slug: str
    name: str
    short_name: str
    subtitle: Optional[str] = None
    description: Optional[str] = None
    icon: str
    accent_color: str
    display_order: int
    subjects_count: int = 0
    institutions_count: int = 0
    resources_count: int = 0
    model_config = ConfigDict(from_attributes=True)


class StreamResponse(BaseModel):
    id: int
    education_level_id: int
    slug: str
    name: str
    description: Optional[str] = None
    icon: str
    accent_color: str
    display_order: int
    model_config = ConfigDict(from_attributes=True)


class GradeResponse(BaseModel):
    id: int
    education_level_id: int
    slug: str
    name: str
    grade_number: int
    description: Optional[str] = None
    display_order: int
    subjects_count: int = 0
    model_config = ConfigDict(from_attributes=True)


class SubjectResponse(BaseModel):
    id: int
    education_level_id: int
    grade_id: int
    stream_id: Optional[int] = None
    legacy_curriculum_subject_id: Optional[int] = None
    code: str
    name: str
    description: Optional[str] = None
    curriculum_edition: str = "2023 MoE Edition"
    is_optional: bool = False
    is_available: bool = True
    icon: str
    color_hex: str
    display_order: int
    is_official: bool
    grade_name: Optional[str] = None
    stream_name: Optional[str] = None
    resources_count: int = 0
    has_textbook: bool = False
    model_config = ConfigDict(from_attributes=True)


class SubjectConfigUpdate(BaseModel):
    curriculum_edition: Optional[str] = Field(default=None, max_length=80)
    is_optional: Optional[bool] = None
    is_available: Optional[bool] = None
    description: Optional[str] = None


class SubjectCreate(BaseModel):
    education_level_id: int
    grade_id: int
    stream_id: Optional[int] = None
    code: str = Field(..., min_length=2, max_length=64)
    name: str = Field(..., min_length=2, max_length=160)
    description: Optional[str] = None
    curriculum_edition: str = "2023 MoE Edition"
    is_optional: bool = False
    is_available: bool = True
    icon: str = "menu_book"
    color_hex: str = "#2563EB"
    is_official: bool = True


class LibraryInstitutionCreate(BaseModel):
    name: str = Field(..., min_length=2, max_length=200)
    code: str = Field(..., min_length=2, max_length=32)
    institution_type: str = "Public University"
    city: str = "Addis Ababa"
    country: str = "Ethiopia"
    website: Optional[str] = None


class LibraryInstitutionResponse(BaseModel):
    id: int
    name: str
    code: str
    institution_type: str
    city: str
    country: str
    website: Optional[str] = None
    is_verified: bool
    faculties_count: int = 0
    model_config = ConfigDict(from_attributes=True)


class FacultyCreate(BaseModel):
    institution_id: int
    name: str = Field(..., min_length=2, max_length=200)
    code: Optional[str] = None
    description: Optional[str] = None


class FacultyResponse(BaseModel):
    id: int
    institution_id: int
    name: str
    code: Optional[str] = None
    description: Optional[str] = None
    display_order: int
    departments_count: int = 0
    model_config = ConfigDict(from_attributes=True)


class DepartmentCreate(BaseModel):
    institution_id: int
    faculty_id: int
    program_type: str = "Undergraduate"
    name: str = Field(..., min_length=2, max_length=200)
    code: Optional[str] = None
    degree_awarded: str = "BSc"
    duration_years: int = Field(default=4, ge=1, le=8)
    description: Optional[str] = None


class DepartmentResponse(BaseModel):
    id: int
    institution_id: int
    faculty_id: int
    program_type: str
    name: str
    code: Optional[str] = None
    degree_awarded: str
    duration_years: int
    description: Optional[str] = None
    courses_count: int = 0
    model_config = ConfigDict(from_attributes=True)


class AcademicYearCreate(BaseModel):
    department_id: int
    year_number: int = Field(..., ge=1, le=10)
    name: str = Field(..., min_length=2, max_length=120)


class AcademicYearResponse(BaseModel):
    id: int
    department_id: int
    year_number: int
    name: str
    display_order: int
    model_config = ConfigDict(from_attributes=True)


class SemesterCreate(BaseModel):
    academic_year_id: int
    semester_number: int = Field(..., ge=1, le=4)
    name: str = Field(..., min_length=2, max_length=80)


class SemesterResponse(BaseModel):
    id: int
    academic_year_id: int
    semester_number: int
    name: str
    display_order: int
    model_config = ConfigDict(from_attributes=True)


class LibraryCourseCreate(BaseModel):
    department_id: int
    academic_year_id: int
    semester_id: int
    code: str = Field(..., min_length=2, max_length=64)
    title: str = Field(..., min_length=2, max_length=220)
    credit_hours: float = Field(default=3.0, ge=0.5, le=20.0)
    description: Optional[str] = None
    prerequisites: Optional[str] = None
    is_common_course: bool = False


class LibraryCourseResponse(BaseModel):
    id: int
    department_id: int
    academic_year_id: int
    semester_id: int
    legacy_university_course_id: Optional[int] = None
    code: str
    title: str
    credit_hours: float
    description: Optional[str] = None
    prerequisites: Optional[str] = None
    is_common_course: bool
    resources_count: int = 0
    model_config = ConfigDict(from_attributes=True)


class ResourceCategoryResponse(BaseModel):
    id: int
    slug: str
    name: str
    scope: str
    icon: str
    display_order: int
    model_config = ConfigDict(from_attributes=True)


class ResourceSourceCreate(BaseModel):
    slug: Optional[str] = Field(default=None, max_length=80)
    name: str = Field(..., min_length=2, max_length=200)
    source_type: str = Field(default="ethiopian_curriculum", max_length=48)
    collection_url: str = Field(..., min_length=8, max_length=1000)
    owner_organization: Optional[str] = Field(default=None, max_length=200)
    license_summary: str = Field(default="Verify license before redistribution", max_length=200)
    access_conditions: Optional[str] = None
    verification_status: str = Field(default="Verified Collection", max_length=64)
    description: Optional[str] = None
    is_official: bool = True
    is_active: bool = True
    display_order: int = 1


class ResourceSourceUpdate(BaseModel):
    name: Optional[str] = Field(default=None, min_length=2, max_length=200)
    source_type: Optional[str] = Field(default=None, max_length=48)
    collection_url: Optional[str] = Field(default=None, min_length=8, max_length=1000)
    owner_organization: Optional[str] = Field(default=None, max_length=200)
    license_summary: Optional[str] = Field(default=None, max_length=200)
    access_conditions: Optional[str] = None
    verification_status: Optional[str] = Field(default=None, max_length=64)
    description: Optional[str] = None
    is_official: Optional[bool] = None
    is_active: Optional[bool] = None
    display_order: Optional[int] = None


class ResourceSourceResponse(BaseModel):
    id: int
    slug: str
    name: str
    source_type: str
    collection_url: str
    owner_organization: Optional[str] = None
    license_summary: str
    access_conditions: Optional[str] = None
    verification_status: str
    http_status_code: Optional[int] = None
    last_verified_at: Optional[datetime] = None
    description: Optional[str] = None
    is_official: bool
    is_active: bool
    display_order: int
    resources_count: int = 0
    created_at: Optional[datetime] = None
    model_config = ConfigDict(from_attributes=True)


class DisciplineSummaryResponse(BaseModel):
    slug: str
    name: str
    resources_count: int = 0


class LibraryResourceCreate(BaseModel):
    title: str = Field(..., min_length=2, max_length=255)
    author: str = Field(default="Unknown", max_length=200)
    edition: Optional[str] = Field(default=None, max_length=80)
    language: str = Field(default="en", max_length=32)
    source: Optional[str] = Field(default=None, max_length=200)
    source_id: Optional[int] = None
    license: Optional[str] = Field(default=None, max_length=160)
    discipline: Optional[str] = Field(default=None, max_length=120)
    publication_year: Optional[int] = Field(default=None, ge=1500, le=2100)
    description: Optional[str] = None
    category_id: int
    education_level_id: Optional[int] = None
    grade_id: Optional[int] = None
    stream_id: Optional[int] = None
    subject_id: Optional[int] = None
    institution_id: Optional[int] = None
    faculty_id: Optional[int] = None
    department_id: Optional[int] = None
    academic_year_id: Optional[int] = None
    semester_id: Optional[int] = None
    course_id: Optional[int] = None
    resource_kind: str = "url"
    resource_type: Optional[str] = Field(default=None, max_length=32)
    external_url: Optional[str] = None
    pages_count: int = Field(default=1, ge=1, le=10000)
    is_download_permitted: bool = True
    is_published: bool = True
    is_authorized: bool = True
    is_sample: bool = False
    allow_duplicate: bool = False
    verification_status: str = "Official Link"


class AdminUrlImportRequest(BaseModel):
    url: str = Field(..., min_length=8, max_length=1000)
    title: str = Field(..., min_length=2, max_length=255)
    author: str = Field(default="Unknown", max_length=200)
    edition: Optional[str] = Field(default=None, max_length=80)
    language: str = Field(default="en", max_length=32)
    source: Optional[str] = Field(default=None, max_length=200)
    source_id: Optional[int] = None
    license: Optional[str] = Field(default=None, max_length=160)
    discipline: Optional[str] = Field(default=None, max_length=120)
    publication_year: Optional[int] = Field(default=None, ge=1500, le=2100)
    description: Optional[str] = None
    category_id: int
    grade_id: Optional[int] = None
    stream_id: Optional[int] = None
    subject_id: Optional[int] = None
    course_id: Optional[int] = None
    resource_type: Optional[str] = Field(default=None, max_length=32)
    is_download_permitted: bool = True
    is_published: bool = True
    allow_duplicate: bool = False


class LibraryResourceUpdate(BaseModel):
    title: Optional[str] = Field(default=None, min_length=2, max_length=255)
    author: Optional[str] = Field(default=None, max_length=200)
    edition: Optional[str] = Field(default=None, max_length=80)
    language: Optional[str] = Field(default=None, max_length=32)
    source: Optional[str] = Field(default=None, max_length=200)
    source_id: Optional[int] = None
    license: Optional[str] = Field(default=None, max_length=160)
    discipline: Optional[str] = Field(default=None, max_length=120)
    publication_year: Optional[int] = Field(default=None, ge=1500, le=2100)
    description: Optional[str] = None
    category_id: Optional[int] = None
    grade_id: Optional[int] = None
    stream_id: Optional[int] = None
    subject_id: Optional[int] = None
    course_id: Optional[int] = None
    resource_type: Optional[str] = Field(default=None, max_length=32)
    external_url: Optional[str] = None
    is_download_permitted: Optional[bool] = None
    is_published: Optional[bool] = None
    verification_status: Optional[str] = None


class LibraryResourceResponse(BaseModel):
    id: int
    title: str
    author: str
    edition: Optional[str] = None
    language: str
    source: Optional[str] = None
    source_id: Optional[int] = None
    source_name: Optional[str] = None
    source_collection_url: Optional[str] = None
    license: Optional[str] = None
    discipline: Optional[str] = None
    publication_year: Optional[int] = None
    description: Optional[str] = None
    category_id: int
    category_slug: Optional[str] = None
    category_name: Optional[str] = None
    education_level_id: Optional[int] = None
    education_level_slug: Optional[str] = None
    grade_id: Optional[int] = None
    grade_name: Optional[str] = None
    stream_id: Optional[int] = None
    stream_name: Optional[str] = None
    subject_id: Optional[int] = None
    subject_name: Optional[str] = None
    institution_id: Optional[int] = None
    institution_name: Optional[str] = None
    faculty_id: Optional[int] = None
    department_id: Optional[int] = None
    academic_year_id: Optional[int] = None
    semester_id: Optional[int] = None
    course_id: Optional[int] = None
    course_code: Optional[str] = None
    course_title: Optional[str] = None
    resource_kind: str
    resource_type: str = "PDF"
    mime_type: Optional[str] = None
    content_hash: Optional[str] = None
    has_file: bool = False
    file_url: Optional[str] = None
    thumbnail_url: Optional[str] = None
    external_url: Optional[str] = None
    file_size_bytes: int = 0
    file_size_mb: float = 0.0
    pages_count: int = 1
    is_download_permitted: bool
    is_published: bool
    is_authorized: bool
    is_sample: bool
    verification_status: str
    download_count: int = 0
    is_bookmarked: bool = False
    is_favorite: bool = False
    current_page: int = 1
    progress_percentage: float = 0.0
    is_completed: bool = False
    created_at: Optional[datetime] = None
    updated_at: Optional[datetime] = None
    model_config = ConfigDict(from_attributes=True)


class PaginatedResourceResponse(BaseModel):
    items: List[LibraryResourceResponse]
    total: int
    limit: int
    offset: int
    has_more: bool


class ResourcePageTextResponse(BaseModel):
    resource_id: int
    page_number: int
    total_pages: int
    text_content: str
    has_pdf_file: bool = False
    has_extracted_text: bool = False
    is_scanned_without_ocr: bool = False
    extraction_notice: Optional[str] = None


class ResourceTextSearchHit(BaseModel):
    page_number: int
    snippet: str


class ResourceTextSearchResponse(BaseModel):
    resource_id: int
    query: str
    has_extracted_text: bool = False
    is_scanned_without_ocr: bool = False
    hits: List[ResourceTextSearchHit] = []


class FavoriteToggleRequest(BaseModel):
    is_favorite: bool = True


class BookmarkCreateRequest(BaseModel):
    page_number: int = Field(default=1, ge=1)
    is_favorite: bool = True
    note: Optional[str] = Field(default=None, max_length=500)


class BookmarkItemResponse(BaseModel):
    id: int
    resource_id: int
    page_number: int
    is_favorite: bool
    note: Optional[str] = None
    created_at: Optional[datetime] = None
    resource: Optional[LibraryResourceResponse] = None
    model_config = ConfigDict(from_attributes=True)


class ReadingProgressRequest(BaseModel):
    current_page: int = Field(..., ge=1)
    total_pages: int = Field(default=1, ge=1)
    is_completed: Optional[bool] = None


class ReadingProgressResponse(BaseModel):
    resource_id: int
    current_page: int
    total_pages: int
    progress_percentage: float
    is_completed: bool
    last_opened_at: Optional[datetime] = None


class AskResourceAiRequest(BaseModel):
    question: str = Field(..., min_length=2, max_length=2000)
    page_number: Optional[int] = Field(default=None, ge=1)
    provider: Optional[str] = "openrouter"
    model: Optional[str] = "openai/gpt-4o"


class AskResourceAiResponse(BaseModel):
    answer: str
    resource_id: int
    resource_title: str
    page_number: Optional[int] = None
    used_extracted_text: bool = False
    is_scanned_without_ocr: bool = False


class BulkUploadItemResult(BaseModel):
    filename: str
    resource: Optional[LibraryResourceResponse] = None
    is_duplicate: bool = False
    error: Optional[str] = None


class BulkUploadResponse(BaseModel):
    uploaded_count: int
    duplicate_count: int = 0
    failed_count: int
    results: List[BulkUploadItemResult]


class AppCategoryResponse(BaseModel):
    id: int
    slug: str
    name: str
    subtitle: Optional[str] = None
    icon: str
    accent_color: str
    display_order: int
    app_count: int = 0
    model_config = ConfigDict(from_attributes=True)


class EducationalAppCurriculumLinkInput(BaseModel):
    grade_id: Optional[int] = None
    stream_id: Optional[int] = None
    subject_id: Optional[int] = None


class EducationalAppCurriculumLinkResponse(BaseModel):
    id: int
    grade_id: Optional[int] = None
    grade_number: Optional[int] = None
    grade_name: Optional[str] = None
    stream_id: Optional[int] = None
    stream_name: Optional[str] = None
    subject_id: Optional[int] = None
    subject_name: Optional[str] = None
    model_config = ConfigDict(from_attributes=True)


class EducationalAppCreate(BaseModel):
    name: str = Field(..., min_length=2, max_length=200)
    developer: Optional[str] = Field(default=None, max_length=160)
    description: str = Field(..., min_length=8)
    category: Optional[str] = Field(default=None, max_length=120)
    category_slug: str = Field(..., min_length=2, max_length=64)
    icon_url: Optional[str] = Field(default=None, max_length=1000)
    icon_name: str = Field(default="apps", max_length=64)
    accent_color: str = Field(default="#2563EB", max_length=32)
    android_package_name: str = Field(..., min_length=3, max_length=200)
    play_store_url: Optional[str] = Field(default=None, max_length=1000)
    ios_app_store_url: Optional[str] = Field(default=None, max_length=1000)
    web_alternative_url: Optional[str] = Field(default=None, max_length=1000)
    supports_grade_9: bool = False
    supports_grade_10: bool = False
    supports_grade_11: bool = False
    supports_grade_12: bool = False
    supports_natural_science: bool = False
    supports_social_science: bool = False
    disclaimer_note: Optional[str] = Field(default=None, max_length=500)
    published: bool = True
    display_order: int = 1
    curriculum_links: List[EducationalAppCurriculumLinkInput] = []


class EducationalAppUpdate(BaseModel):
    name: Optional[str] = Field(default=None, min_length=2, max_length=200)
    developer: Optional[str] = Field(default=None, max_length=160)
    description: Optional[str] = Field(default=None, min_length=8)
    category: Optional[str] = Field(default=None, max_length=120)
    category_slug: Optional[str] = Field(default=None, max_length=64)
    icon_url: Optional[str] = Field(default=None, max_length=1000)
    icon_name: Optional[str] = Field(default=None, max_length=64)
    accent_color: Optional[str] = Field(default=None, max_length=32)
    android_package_name: Optional[str] = Field(default=None, min_length=3, max_length=200)
    play_store_url: Optional[str] = Field(default=None, max_length=1000)
    ios_app_store_url: Optional[str] = Field(default=None, max_length=1000)
    web_alternative_url: Optional[str] = Field(default=None, max_length=1000)
    supports_grade_9: Optional[bool] = None
    supports_grade_10: Optional[bool] = None
    supports_grade_11: Optional[bool] = None
    supports_grade_12: Optional[bool] = None
    supports_natural_science: Optional[bool] = None
    supports_social_science: Optional[bool] = None
    disclaimer_note: Optional[str] = Field(default=None, max_length=500)
    published: Optional[bool] = None
    display_order: Optional[int] = None
    curriculum_links: Optional[List[EducationalAppCurriculumLinkInput]] = None


class EducationalAppResponse(BaseModel):
    id: int
    name: str
    developer: Optional[str] = None
    description: str
    category: str
    category_slug: str
    icon_url: Optional[str] = None
    icon_name: str = "apps"
    accent_color: str = "#2563EB"
    android_package_name: str
    play_store_url: str
    ios_app_store_url: Optional[str] = None
    web_alternative_url: Optional[str] = None
    supports_grade_9: bool = False
    supports_grade_10: bool = False
    supports_grade_11: bool = False
    supports_grade_12: bool = False
    supports_natural_science: bool = False
    supports_social_science: bool = False
    disclaimer_note: Optional[str] = None
    published: bool = True
    display_order: int = 1
    is_favorite: bool = False
    last_opened_at: Optional[datetime] = None
    open_count: int = 0
    curriculum_links: List[EducationalAppCurriculumLinkResponse] = []
    created_at: Optional[datetime] = None
    updated_at: Optional[datetime] = None
    model_config = ConfigDict(from_attributes=True)


class AppFavoriteRequest(BaseModel):
    is_favorite: bool = True


class UnifiedLibrarySearchResponse(BaseModel):
    query: str
    total_resources: int = 0
    resources: List[LibraryResourceResponse] = []
    subjects: List[SubjectResponse] = []
    courses: List[LibraryCourseResponse] = []
    apps: List[EducationalAppResponse] = []
    sources: List[ResourceSourceResponse] = []
