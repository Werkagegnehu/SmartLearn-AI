import enum

from sqlalchemy import Boolean, Column, DateTime, ForeignKey, Integer, String, Text, UniqueConstraint
from sqlalchemy.orm import relationship
from sqlalchemy.sql import func

from app.database.session import Base


class VideoSourceType(str, enum.Enum):
    YOUTUBE = "youtube"
    YOUTUBE_PLAYLIST = "youtube_playlist"
    DIRECT_MEDIA = "direct_media"
    BACKEND_HOSTED = "backend_hosted"
    EXTERNAL_WEBPAGE = "external_webpage"
    INVALID = "invalid"


class VideoDownloadPermission(str, enum.Enum):
    NONE = "none"
    ENROLLED_STUDENTS = "enrolled_students"
    ALL_AUTHENTICATED = "all_authenticated"


class VideoSource(Base):
    __tablename__ = "video_sources"

    id = Column(Integer, primary_key=True, index=True)
    slug = Column(String(120), unique=True, nullable=False, index=True)
    name = Column(String(220), nullable=False, index=True)
    source_type = Column(String(48), default="playlist", nullable=False, index=True)  # channel, playlist, platform, collection, video
    source_url = Column(String(1000), nullable=False)
    provider = Column(String(64), default="youtube", nullable=False, index=True)
    external_id = Column(String(160), nullable=True, index=True)
    owner_name = Column(String(200), nullable=True)
    grade_scope = Column(String(120), nullable=True)
    stream_scope = Column(String(120), nullable=True)
    subject_scope = Column(String(160), nullable=True)
    department_scope = Column(String(160), nullable=True)
    language = Column(String(64), default="English", nullable=False)
    description = Column(Text, nullable=True)
    access_conditions = Column(Text, nullable=True)
    verification_status = Column(String(80), default="Verified Source", nullable=False)
    http_status_code = Column(Integer, nullable=True)
    last_verified_at = Column(DateTime(timezone=True), nullable=True)
    is_official = Column(Boolean, default=True, nullable=False)
    is_active = Column(Boolean, default=True, nullable=False, index=True)
    is_international_reference = Column(Boolean, default=False, nullable=False)
    display_order = Column(Integer, default=1, nullable=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), server_default=func.now(), onupdate=func.now())

    lessons = relationship("Video", back_populates="source")


class Video(Base):
    __tablename__ = "videos"

    id = Column(Integer, primary_key=True, index=True)
    title = Column(String, nullable=False, index=True)
    description = Column(Text, nullable=True)
    youtube_url = Column(String, nullable=False)
    source_url = Column(String(1000), nullable=True)
    provider = Column(String(64), default="youtube", nullable=False, index=True)
    source_type = Column(String(32), default=VideoSourceType.YOUTUBE.value, nullable=False, index=True)
    youtube_video_id = Column(String, nullable=False)
    external_video_id = Column(String(64), nullable=True, index=True)
    playlist_id = Column(String(120), nullable=True, index=True)
    thumbnail_url = Column(String, nullable=True)
    duration_seconds = Column(Integer, nullable=True, default=None)
    channel_title = Column(String, default="SmartLearn Academy")
    category = Column(String, default="Education")
    grade_level = Column(String, default="Grade 9", index=True)
    subject = Column(String, nullable=True, index=True)
    unit_title = Column(String, nullable=True)
    department_name = Column(String(160), nullable=True, index=True)
    language = Column(String, default="English")
    is_verified = Column(Boolean, default=True)
    published = Column(Boolean, default=True, nullable=False, index=True)
    is_embeddable = Column(Boolean, default=True, nullable=False)
    is_available = Column(Boolean, default=True, nullable=False, index=True)
    download_permission = Column(String(32), default=VideoDownloadPermission.NONE.value, nullable=False)
    media_storage_path = Column(String(500), nullable=True)
    media_mime_type = Column(String(120), nullable=True)
    media_file_size = Column(Integer, nullable=True)
    embed_check_status = Column(String(48), default="url_format_only", nullable=False)
    embed_check_http_status = Column(Integer, nullable=True)
    last_checked_at = Column(DateTime(timezone=True), nullable=True)
    is_international_reference = Column(Boolean, default=False, nullable=False)
    transcript_text = Column(Text, nullable=True)
    transcript_source = Column(String(120), nullable=True)

    # Hierarchical & legacy foreign keys
    source_id = Column(Integer, ForeignKey("video_sources.id", ondelete="SET NULL"), nullable=True, index=True)
    grade_id = Column(Integer, ForeignKey("library_grades.id", ondelete="SET NULL"), nullable=True, index=True)
    stream_id = Column(Integer, ForeignKey("library_streams.id", ondelete="SET NULL"), nullable=True, index=True)
    subject_id = Column(Integer, ForeignKey("library_subjects.id", ondelete="SET NULL"), nullable=True, index=True)
    curriculum_subject_id = Column(Integer, ForeignKey("curriculum_subjects.id", ondelete="SET NULL", use_alter=True, name="fk_vid_curr_subj"), nullable=True, index=True)
    unit_id = Column(Integer, ForeignKey("curriculum_units.id", ondelete="SET NULL", use_alter=True, name="fk_vid_curr_unit"), nullable=True, index=True)
    curriculum_lesson_id = Column(Integer, ForeignKey("curriculum_lessons.id", ondelete="SET NULL", use_alter=True, name="fk_vid_curr_lesson"), nullable=True, index=True)
    institution_id = Column(Integer, ForeignKey("institutions.id", ondelete="SET NULL"), nullable=True, index=True)
    faculty_id = Column(Integer, ForeignKey("library_faculties.id", ondelete="SET NULL"), nullable=True, index=True)
    department_id = Column(Integer, ForeignKey("library_departments.id", ondelete="SET NULL"), nullable=True, index=True)
    academic_year_id = Column(Integer, ForeignKey("library_academic_years.id", ondelete="SET NULL"), nullable=True, index=True)
    semester_id = Column(Integer, ForeignKey("library_semesters.id", ondelete="SET NULL"), nullable=True, index=True)
    library_course_id = Column(Integer, ForeignKey("library_courses.id", ondelete="SET NULL"), nullable=True, index=True)

    course_id = Column(Integer, ForeignKey("courses.id"), nullable=True)
    lesson_id = Column(Integer, ForeignKey("lessons.id"), nullable=True)
    order = Column(Integer, default=1)
    is_featured = Column(Boolean, default=False)
    view_count = Column(Integer, default=0)
    deleted_at = Column(DateTime(timezone=True), nullable=True, index=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), server_default=func.now(), onupdate=func.now())

    source = relationship("VideoSource", back_populates="lessons")
    grade = relationship("Grade")
    stream = relationship("Stream")
    library_subject = relationship("Subject")
    institution = relationship("Institution")
    faculty = relationship("Faculty")
    department = relationship("Department")
    academic_year = relationship("AcademicYear")
    semester = relationship("Semester")
    library_course = relationship("LibraryCourse")
    course = relationship("Course")
    lesson = relationship("Lesson")
    progress_records = relationship("VideoProgress", back_populates="video", cascade="all, delete-orphan")
    bookmarks = relationship("VideoBookmark", back_populates="video", cascade="all, delete-orphan")


# Domain alias so `from app.models.video import VideoLesson` shares the single mapped `videos` table
VideoLesson = Video


class VideoProgress(Base):
    __tablename__ = "video_progress"
    __table_args__ = (
        UniqueConstraint("student_id", "video_id", name="uq_video_progress_student_video"),
    )

    id = Column(Integer, primary_key=True, index=True)
    student_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    video_id = Column(Integer, ForeignKey("videos.id", ondelete="CASCADE"), nullable=False, index=True)
    current_position_seconds = Column(Integer, default=0, nullable=False)
    total_seconds = Column(Integer, nullable=True, default=None)
    is_completed = Column(Boolean, default=False, nullable=False)
    is_favorite = Column(Boolean, default=False, nullable=False)
    last_watched_at = Column(DateTime(timezone=True), server_default=func.now(), onupdate=func.now())
    updated_at = Column(DateTime(timezone=True), server_default=func.now(), onupdate=func.now())

    video = relationship("Video", back_populates="progress_records")
    student = relationship("User")


class VideoBookmark(Base):
    __tablename__ = "video_bookmarks"

    id = Column(Integer, primary_key=True, index=True)
    student_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    video_id = Column(Integer, ForeignKey("videos.id", ondelete="CASCADE"), nullable=False, index=True)
    timestamp_seconds = Column(Integer, default=0, nullable=False)
    title = Column(String, nullable=False)
    note = Column(Text, nullable=True)
    is_favorite = Column(Boolean, default=False, nullable=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), server_default=func.now(), onupdate=func.now())

    video = relationship("Video", back_populates="bookmarks")
    student = relationship("User")
