from datetime import datetime
from typing import List, Optional

from pydantic import BaseModel, ConfigDict, Field


class VideoSourceResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    slug: str
    name: str
    source_type: str
    source_url: str
    provider: str
    external_id: Optional[str] = None
    owner_name: Optional[str] = None
    grade_scope: Optional[str] = None
    stream_scope: Optional[str] = None
    subject_scope: Optional[str] = None
    department_scope: Optional[str] = None
    language: str
    description: Optional[str] = None
    access_conditions: Optional[str] = None
    verification_status: str
    http_status_code: Optional[int] = None
    last_verified_at: Optional[datetime] = None
    is_official: bool
    is_active: bool
    is_international_reference: bool
    display_order: int
    lessons_count: int = 0


class VideoSourceCreateRequest(BaseModel):
    name: str = Field(..., min_length=2, max_length=220)
    source_type: str = Field("playlist", max_length=48)
    source_url: str = Field(..., min_length=8, max_length=1000)
    provider: str = Field("youtube", max_length=64)
    external_id: Optional[str] = None
    owner_name: Optional[str] = None
    grade_scope: Optional[str] = None
    stream_scope: Optional[str] = None
    subject_scope: Optional[str] = None
    department_scope: Optional[str] = None
    language: str = "English"
    description: Optional[str] = None
    access_conditions: Optional[str] = None
    is_international_reference: bool = False


class VideoBookmarkResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    timestamp_seconds: int
    title: str
    note: Optional[str] = None
    is_favorite: bool = False
    created_at: Optional[datetime] = None


class VideoLessonResponse(BaseModel):
    id: int
    title: str
    description: Optional[str] = None
    youtube_url: str
    source_url: str
    provider: str
    youtube_video_id: str
    external_video_id: str
    playlist_id: Optional[str] = None
    source_type: str
    thumbnail_url: Optional[str] = None
    duration_seconds: Optional[int] = None
    channel_title: Optional[str] = None
    category: Optional[str] = None
    grade_level: Optional[str] = None
    subject: Optional[str] = None
    unit_title: Optional[str] = None
    department_name: Optional[str] = None
    language: str = "English"

    source_id: Optional[int] = None
    source_name: Optional[str] = None
    grade_id: Optional[int] = None
    grade_name: Optional[str] = None
    stream_id: Optional[int] = None
    stream_name: Optional[str] = None
    subject_id: Optional[int] = None
    subject_name: Optional[str] = None
    institution_id: Optional[int] = None
    institution_name: Optional[str] = None
    faculty_id: Optional[int] = None
    faculty_name: Optional[str] = None
    department_id: Optional[int] = None
    academic_year_id: Optional[int] = None
    academic_year_name: Optional[str] = None
    semester_id: Optional[int] = None
    semester_name: Optional[str] = None
    library_course_id: Optional[int] = None
    course_code: Optional[str] = None
    course_title: Optional[str] = None
    course_id: Optional[int] = None

    is_verified: bool = True
    published: bool = True
    is_embeddable: bool = True
    is_available: bool = True
    is_international_reference: bool = False
    has_transcript: bool = False
    download_permission: str = "none"
    download_allowed: bool = False
    media_mime_type: Optional[str] = None
    media_file_size: Optional[int] = None
    embed_check_status: str = "url_format_only"
    embed_check_http_status: Optional[int] = None
    last_checked_at: Optional[datetime] = None
    view_count: int = 0

    current_position_seconds: int = 0
    progress_percentage: float = 0.0
    is_completed: bool = False
    is_favorite: bool = False
    last_watched_at: Optional[datetime] = None
    created_at: Optional[datetime] = None
    updated_at: Optional[datetime] = None


class VideoPlaybackResponse(BaseModel):
    video_id: int
    title: str
    source_type: str
    provider: str
    playback_url: Optional[str] = None
    stream_url: Optional[str] = None
    fallback_external_url: Optional[str] = None
    youtube_video_id: Optional[str] = None
    playlist_id: Optional[str] = None
    mime_type: Optional[str] = None
    file_size_bytes: Optional[int] = None
    duration_seconds: Optional[int] = None
    supports_byte_range: bool = False
    is_embeddable: bool = True
    embed_check_status: str = "url_format_only"
    is_available: bool = True
    download_permission: str = "none"
    download_allowed: bool = False
    download_url: Optional[str] = None
    resume_position_seconds: int = 0
    progress_percentage: float = 0.0
    is_completed: bool = False
    last_watched_at: Optional[datetime] = None
    status_message: Optional[str] = None


class VideoProgressResponse(BaseModel):
    student_id: int
    video_id: int
    current_position_seconds: int = 0
    total_seconds: Optional[int] = None
    progress_percentage: float = 0.0
    is_completed: bool = False
    is_favorite: bool = False
    last_watched_at: Optional[datetime] = None


class VideoLessonCreateRequest(BaseModel):
    title: str = Field(..., min_length=2, max_length=255)
    description: Optional[str] = None
    source_url: Optional[str] = None
    youtube_url: Optional[str] = None
    source_type: Optional[str] = None
    provider: Optional[str] = None
    playlist_id: Optional[str] = None
    channel_title: Optional[str] = None
    category: Optional[str] = None
    grade_level: Optional[str] = None
    subject: Optional[str] = None
    unit_title: Optional[str] = None
    department_name: Optional[str] = None
    language: str = "English"
    duration_seconds: Optional[int] = None
    thumbnail_url: Optional[str] = None
    transcript_text: Optional[str] = None
    download_permission: str = "none"
    media_token: Optional[str] = None

    source_id: Optional[int] = None
    grade_id: Optional[int] = None
    stream_id: Optional[int] = None
    subject_id: Optional[int] = None
    institution_id: Optional[int] = None
    faculty_id: Optional[int] = None
    department_id: Optional[int] = None
    academic_year_id: Optional[int] = None
    semester_id: Optional[int] = None
    library_course_id: Optional[int] = None
    course_id: Optional[int] = None
    lesson_id: Optional[int] = None
    order: int = 1
    published: bool = True
    is_embeddable: bool = True
    is_available: bool = True
    is_international_reference: bool = False
    validate_remote: bool = False


class VideoLessonBulkImportRequest(BaseModel):
    lessons: List[VideoLessonCreateRequest]
    skip_duplicates: bool = True
    validate_remote: bool = False


class VideoLessonUpdateRequest(BaseModel):
    title: Optional[str] = None
    description: Optional[str] = None
    source_url: Optional[str] = None
    source_type: Optional[str] = None
    playlist_id: Optional[str] = None
    channel_title: Optional[str] = None
    grade_id: Optional[int] = None
    stream_id: Optional[int] = None
    subject_id: Optional[int] = None
    grade_level: Optional[str] = None
    subject: Optional[str] = None
    unit_title: Optional[str] = None
    institution_id: Optional[int] = None
    faculty_id: Optional[int] = None
    department_id: Optional[int] = None
    department_name: Optional[str] = None
    academic_year_id: Optional[int] = None
    semester_id: Optional[int] = None
    library_course_id: Optional[int] = None
    course_id: Optional[int] = None
    language: Optional[str] = None
    thumbnail_url: Optional[str] = None
    duration_seconds: Optional[int] = None
    transcript_text: Optional[str] = None
    download_permission: Optional[str] = None
    media_token: Optional[str] = None
    published: Optional[bool] = None
    is_embeddable: Optional[bool] = None
    is_available: Optional[bool] = None
    is_international_reference: Optional[bool] = None


class VideoUrlValidateRequest(BaseModel):
    url: str = Field(..., min_length=8, max_length=1000)


class VideoUrlValidateResponse(BaseModel):
    url: str
    is_safe_public_url: bool
    source_type: str
    provider: str
    external_video_id: Optional[str] = None
    playlist_id: Optional[str] = None
    is_reachable: Optional[bool] = None
    http_status_code: Optional[int] = None
    detected_title: Optional[str] = None
    detected_author: Optional[str] = None
    detected_thumbnail_url: Optional[str] = None
    is_embeddable: bool = True
    embed_check_status: str = "url_format_only"
    message: str


class VideoFavoriteRequest(BaseModel):
    is_favorite: bool = True


class VideoAskAiRequest(BaseModel):
    mode: str = Field("explain", max_length=40)  # explain, revision_questions, quiz, custom
    question: Optional[str] = Field(None, max_length=1500)
    provider: Optional[str] = "openrouter"
    model: Optional[str] = "openai/gpt-4o"


class VideoAskAiResponse(BaseModel):
    video_id: int
    video_title: str
    mode: str
    answer: str
    has_transcript: bool
    used_transcript: bool
    transcript_notice: str
