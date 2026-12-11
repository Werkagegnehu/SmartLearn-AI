from sqlalchemy import (
    Boolean,
    Column,
    DateTime,
    Float,
    ForeignKey,
    Integer,
    String,
    Text,
    UniqueConstraint,
)
from sqlalchemy.orm import relationship
from sqlalchemy.sql import func

from app.database.session import Base
from app.models.curriculum import Institution  # Re-exported normalized Institution model


class EducationLevel(Base):
    __tablename__ = "library_education_levels"

    id = Column(Integer, primary_key=True, index=True)
    slug = Column(String(64), unique=True, nullable=False, index=True)  # preparatory, high_school, university
    name = Column(String(120), nullable=False)  # Preparatory — Grade 11–12
    short_name = Column(String(64), nullable=False)
    subtitle = Column(String(255), nullable=True)
    description = Column(Text, nullable=True)
    icon = Column(String(64), default="school", nullable=False)
    accent_color = Column(String(32), default="#4F46E5", nullable=False)
    display_order = Column(Integer, default=1, nullable=False)
    is_active = Column(Boolean, default=True, nullable=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    streams = relationship("Stream", back_populates="education_level", cascade="all, delete-orphan")
    grades = relationship("Grade", back_populates="education_level", cascade="all, delete-orphan")
    subjects = relationship("Subject", back_populates="education_level", cascade="all, delete-orphan")


class Stream(Base):
    __tablename__ = "library_streams"
    __table_args__ = (
        UniqueConstraint("education_level_id", "slug", name="uq_library_stream_level_slug"),
    )

    id = Column(Integer, primary_key=True, index=True)
    education_level_id = Column(Integer, ForeignKey("library_education_levels.id", ondelete="CASCADE"), nullable=False, index=True)
    slug = Column(String(64), nullable=False, index=True)  # natural_science, social_science
    name = Column(String(120), nullable=False)  # Natural Science, Social Science
    description = Column(Text, nullable=True)
    icon = Column(String(64), default="science", nullable=False)
    accent_color = Column(String(32), default="#0891B2", nullable=False)
    display_order = Column(Integer, default=1, nullable=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    education_level = relationship("EducationLevel", back_populates="streams")
    subjects = relationship("Subject", back_populates="stream")


class Grade(Base):
    __tablename__ = "library_grades"
    __table_args__ = (
        UniqueConstraint("education_level_id", "slug", name="uq_library_grade_level_slug"),
    )

    id = Column(Integer, primary_key=True, index=True)
    education_level_id = Column(Integer, ForeignKey("library_education_levels.id", ondelete="CASCADE"), nullable=False, index=True)
    slug = Column(String(64), nullable=False, index=True)  # grade_9, grade_10, grade_11, grade_12
    name = Column(String(64), nullable=False)  # Grade 9, Grade 10, Grade 11, Grade 12
    grade_number = Column(Integer, nullable=False)
    description = Column(Text, nullable=True)
    display_order = Column(Integer, default=1, nullable=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    education_level = relationship("EducationLevel", back_populates="grades")
    subjects = relationship("Subject", back_populates="grade", cascade="all, delete-orphan")


class Subject(Base):
    __tablename__ = "library_subjects"
    __table_args__ = (
        UniqueConstraint("grade_id", "stream_id", "code", name="uq_library_subject_grade_stream_code"),
    )

    id = Column(Integer, primary_key=True, index=True)
    education_level_id = Column(Integer, ForeignKey("library_education_levels.id", ondelete="CASCADE"), nullable=False, index=True)
    grade_id = Column(Integer, ForeignKey("library_grades.id", ondelete="CASCADE"), nullable=False, index=True)
    stream_id = Column(Integer, ForeignKey("library_streams.id", ondelete="SET NULL"), nullable=True, index=True)
    legacy_curriculum_subject_id = Column(Integer, ForeignKey("curriculum_subjects.id", ondelete="SET NULL"), nullable=True)
    code = Column(String(64), nullable=False, index=True)
    name = Column(String(160), nullable=False, index=True)
    description = Column(Text, nullable=True)
    curriculum_edition = Column(String(80), default="2023 MoE Edition", nullable=False, index=True)
    is_optional = Column(Boolean, default=False, nullable=False)
    is_available = Column(Boolean, default=True, nullable=False)
    icon = Column(String(64), default="menu_book", nullable=False)
    color_hex = Column(String(32), default="#2563EB", nullable=False)
    display_order = Column(Integer, default=1, nullable=False)
    is_official = Column(Boolean, default=True, nullable=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    education_level = relationship("EducationLevel", back_populates="subjects")
    grade = relationship("Grade", back_populates="subjects")
    stream = relationship("Stream", back_populates="subjects")
    resources = relationship("Resource", back_populates="subject", cascade="all, delete-orphan")


class Faculty(Base):
    __tablename__ = "library_faculties"
    __table_args__ = (
        UniqueConstraint("institution_id", "name", name="uq_library_faculty_institution_name"),
    )

    id = Column(Integer, primary_key=True, index=True)
    institution_id = Column(Integer, ForeignKey("institutions.id", ondelete="CASCADE"), nullable=False, index=True)
    name = Column(String(200), nullable=False)
    code = Column(String(64), nullable=True)
    description = Column(Text, nullable=True)
    display_order = Column(Integer, default=1, nullable=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    institution = relationship("Institution")
    departments = relationship("Department", back_populates="faculty", cascade="all, delete-orphan")


class Department(Base):
    __tablename__ = "library_departments"
    __table_args__ = (
        UniqueConstraint("faculty_id", "program_type", "name", name="uq_library_dept_faculty_prog_name"),
    )

    id = Column(Integer, primary_key=True, index=True)
    institution_id = Column(Integer, ForeignKey("institutions.id", ondelete="CASCADE"), nullable=False, index=True)
    faculty_id = Column(Integer, ForeignKey("library_faculties.id", ondelete="CASCADE"), nullable=False, index=True)
    program_type = Column(String(64), nullable=False, default="Undergraduate", index=True)  # Undergraduate, Postgraduate, Diploma / TVET
    name = Column(String(200), nullable=False, index=True)
    code = Column(String(64), nullable=True)
    degree_awarded = Column(String(80), default="BSc", nullable=False)
    duration_years = Column(Integer, default=4, nullable=False)
    description = Column(Text, nullable=True)
    legacy_program_id = Column(Integer, ForeignKey("university_programs.id", ondelete="SET NULL"), nullable=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    institution = relationship("Institution")
    faculty = relationship("Faculty", back_populates="departments")
    academic_years = relationship("AcademicYear", back_populates="department", cascade="all, delete-orphan", order_by="AcademicYear.year_number")
    courses = relationship("LibraryCourse", back_populates="department", cascade="all, delete-orphan")


class AcademicYear(Base):
    __tablename__ = "library_academic_years"
    __table_args__ = (
        UniqueConstraint("department_id", "year_number", name="uq_library_year_dept_num"),
    )

    id = Column(Integer, primary_key=True, index=True)
    department_id = Column(Integer, ForeignKey("library_departments.id", ondelete="CASCADE"), nullable=False, index=True)
    year_number = Column(Integer, nullable=False)  # 1, 2, 3, 4, 5, ...
    name = Column(String(120), nullable=False)  # Freshman / Year 1, Year 2, ...
    display_order = Column(Integer, default=1, nullable=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    department = relationship("Department", back_populates="academic_years")
    semesters = relationship("Semester", back_populates="academic_year", cascade="all, delete-orphan", order_by="Semester.semester_number")


class Semester(Base):
    __tablename__ = "library_semesters"
    __table_args__ = (
        UniqueConstraint("academic_year_id", "semester_number", name="uq_library_semester_year_num"),
    )

    id = Column(Integer, primary_key=True, index=True)
    academic_year_id = Column(Integer, ForeignKey("library_academic_years.id", ondelete="CASCADE"), nullable=False, index=True)
    semester_number = Column(Integer, nullable=False)  # 1, 2, ...
    name = Column(String(80), nullable=False)  # Semester I, Semester II
    display_order = Column(Integer, default=1, nullable=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    academic_year = relationship("AcademicYear", back_populates="semesters")
    courses = relationship("LibraryCourse", back_populates="semester", cascade="all, delete-orphan")


class LibraryCourse(Base):
    __tablename__ = "library_courses"
    __table_args__ = (
        UniqueConstraint("semester_id", "code", name="uq_library_course_semester_code"),
    )

    id = Column(Integer, primary_key=True, index=True)
    department_id = Column(Integer, ForeignKey("library_departments.id", ondelete="CASCADE"), nullable=False, index=True)
    academic_year_id = Column(Integer, ForeignKey("library_academic_years.id", ondelete="CASCADE"), nullable=False, index=True)
    semester_id = Column(Integer, ForeignKey("library_semesters.id", ondelete="CASCADE"), nullable=False, index=True)
    legacy_university_course_id = Column(Integer, ForeignKey("university_courses.id", ondelete="SET NULL"), nullable=True)
    code = Column(String(64), nullable=False, index=True)
    title = Column(String(220), nullable=False, index=True)
    credit_hours = Column(Float, default=3.0, nullable=False)
    description = Column(Text, nullable=True)
    prerequisites = Column(String(255), nullable=True)
    is_common_course = Column(Boolean, default=False, nullable=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    department = relationship("Department", back_populates="courses")
    academic_year = relationship("AcademicYear")
    semester = relationship("Semester", back_populates="courses")
    resources = relationship("Resource", back_populates="course", cascade="all, delete-orphan")


# Convenience alias so `from app.models.library import Course` works without registering a second mapper
Course = LibraryCourse


class ResourceCategory(Base):
    __tablename__ = "library_resource_categories"

    id = Column(Integer, primary_key=True, index=True)
    slug = Column(String(64), unique=True, nullable=False, index=True)
    name = Column(String(120), nullable=False)
    scope = Column(String(32), default="both", nullable=False)  # school, university, both
    icon = Column(String(64), default="description", nullable=False)
    display_order = Column(Integer, default=1, nullable=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    resources = relationship("Resource", back_populates="category")


CANONICAL_RESOURCE_TYPES = (
    "TEXTBOOK",
    "REFERENCE_BOOK",
    "PDF",
    "DOCUMENT",
    "WEBSITE",
    "RESEARCH_PAPER",
    "VIDEO",
    "ANDROID_APP",
)

ONLINE_RESOURCE_DISCIPLINES = (
    "Computer Science",
    "Mathematics",
    "Physics",
    "Chemistry",
    "Biology",
    "Engineering",
    "Medicine and Health Sciences",
    "Business and Economics",
    "Education",
    "Social Sciences",
    "Language and Literature",
)


class ResourceSource(Base):
    __tablename__ = "library_resource_sources"

    id = Column(Integer, primary_key=True, index=True)
    slug = Column(String(80), unique=True, nullable=False, index=True)
    name = Column(String(200), nullable=False, index=True)
    source_type = Column(String(48), default="ethiopian_curriculum", nullable=False, index=True)
    collection_url = Column(String(1000), nullable=False)
    owner_organization = Column(String(200), nullable=True)
    license_summary = Column(String(200), default="Verify license before redistribution", nullable=False)
    access_conditions = Column(Text, nullable=True)
    verification_status = Column(String(64), default="Verified Collection", nullable=False)
    http_status_code = Column(Integer, nullable=True)
    last_verified_at = Column(DateTime(timezone=True), nullable=True)
    description = Column(Text, nullable=True)
    is_official = Column(Boolean, default=True, nullable=False)
    is_active = Column(Boolean, default=True, nullable=False)
    display_order = Column(Integer, default=1, nullable=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), server_default=func.now(), onupdate=func.now())

    resources = relationship("Resource", back_populates="resource_source")


class Resource(Base):
    __tablename__ = "library_resources"

    id = Column(Integer, primary_key=True, index=True)
    title = Column(String(255), nullable=False, index=True)
    author = Column(String(200), default="Unknown", nullable=False)
    edition = Column(String(80), nullable=True)
    language = Column(String(32), default="en", nullable=False)
    source = Column(String(200), nullable=True)
    source_id = Column(Integer, ForeignKey("library_resource_sources.id", ondelete="SET NULL"), nullable=True, index=True)
    license = Column(String(160), nullable=True)
    discipline = Column(String(120), nullable=True, index=True)
    publication_year = Column(Integer, nullable=True)
    description = Column(Text, nullable=True)

    category_id = Column(Integer, ForeignKey("library_resource_categories.id", ondelete="RESTRICT"), nullable=False, index=True)
    education_level_id = Column(Integer, ForeignKey("library_education_levels.id", ondelete="SET NULL"), nullable=True, index=True)
    grade_id = Column(Integer, ForeignKey("library_grades.id", ondelete="SET NULL"), nullable=True, index=True)
    stream_id = Column(Integer, ForeignKey("library_streams.id", ondelete="SET NULL"), nullable=True, index=True)
    subject_id = Column(Integer, ForeignKey("library_subjects.id", ondelete="CASCADE"), nullable=True, index=True)
    unit_id = Column(Integer, ForeignKey("curriculum_units.id", ondelete="SET NULL", use_alter=True, name="fk_lr_unit"), nullable=True, index=True)
    lesson_id = Column(Integer, ForeignKey("curriculum_lessons.id", ondelete="SET NULL", use_alter=True, name="fk_lr_lesson"), nullable=True, index=True)

    institution_id = Column(Integer, ForeignKey("institutions.id", ondelete="SET NULL"), nullable=True, index=True)
    faculty_id = Column(Integer, ForeignKey("library_faculties.id", ondelete="SET NULL"), nullable=True, index=True)
    department_id = Column(Integer, ForeignKey("library_departments.id", ondelete="SET NULL"), nullable=True, index=True)
    academic_year_id = Column(Integer, ForeignKey("library_academic_years.id", ondelete="SET NULL"), nullable=True, index=True)
    semester_id = Column(Integer, ForeignKey("library_semesters.id", ondelete="SET NULL"), nullable=True, index=True)
    course_id = Column(Integer, ForeignKey("library_courses.id", ondelete="CASCADE"), nullable=True, index=True)

    resource_kind = Column(String(32), default="pdf", nullable=False)  # pdf, docx, pptx, video, url, website, notes
    resource_type = Column(String(32), default="PDF", nullable=False, index=True)  # TEXTBOOK, REFERENCE_BOOK, PDF, DOCUMENT, WEBSITE, RESEARCH_PAPER, VIDEO, ANDROID_APP
    stored_file_path = Column(String(500), nullable=True)
    original_filename = Column(String(255), nullable=True)
    mime_type = Column(String(120), nullable=True)
    file_size_bytes = Column(Integer, default=0, nullable=False)
    pages_count = Column(Integer, default=1, nullable=False)
    content_hash = Column(String(64), nullable=True, index=True)
    thumbnail_path = Column(String(500), nullable=True)
    external_url = Column(String(1000), nullable=True)
    extracted_text_json = Column(Text, nullable=True)

    is_download_permitted = Column(Boolean, default=True, nullable=False)
    is_published = Column(Boolean, default=True, nullable=False, index=True)
    is_authorized = Column(Boolean, default=True, nullable=False)
    is_sample = Column(Boolean, default=False, nullable=False)
    is_archived = Column(Boolean, default=False, nullable=False, index=True)
    verification_status = Column(String(80), default="Authorized", nullable=False)
    verification_notes = Column(Text, nullable=True)
    http_status_code = Column(Integer, nullable=True)
    last_verified_at = Column(DateTime(timezone=True), nullable=True)
    version_number = Column(Integer, default=1, nullable=False)
    replaced_by_id = Column(Integer, nullable=True)
    download_count = Column(Integer, default=0, nullable=False)

    uploader_id = Column(Integer, ForeignKey("users.id", ondelete="SET NULL"), nullable=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), server_default=func.now(), onupdate=func.now())

    category = relationship("ResourceCategory", back_populates="resources")
    resource_source = relationship("ResourceSource", back_populates="resources")
    education_level = relationship("EducationLevel")
    grade = relationship("Grade")
    stream = relationship("Stream")
    subject = relationship("Subject", back_populates="resources")
    institution = relationship("Institution")
    faculty = relationship("Faculty")
    department = relationship("Department")
    academic_year = relationship("AcademicYear")
    semester = relationship("Semester")
    course = relationship("LibraryCourse", back_populates="resources")

    bookmarks = relationship("Bookmark", back_populates="resource", cascade="all, delete-orphan")
    favorites = relationship("Favorite", back_populates="resource", cascade="all, delete-orphan")
    reading_progress_records = relationship("ReadingProgress", back_populates="resource", cascade="all, delete-orphan")


class Bookmark(Base):
    __tablename__ = "library_bookmarks"
    __table_args__ = (
        UniqueConstraint("user_id", "resource_id", "page_number", name="uq_library_bookmark_user_res_page"),
    )

    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    resource_id = Column(Integer, ForeignKey("library_resources.id", ondelete="CASCADE"), nullable=False, index=True)
    page_number = Column(Integer, default=1, nullable=False)
    is_favorite = Column(Boolean, default=True, nullable=False)
    note = Column(Text, nullable=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    resource = relationship("Resource", back_populates="bookmarks")


class Favorite(Base):
    __tablename__ = "library_favorites"
    __table_args__ = (
        UniqueConstraint("user_id", "resource_id", name="uq_library_favorite_user_res"),
        UniqueConstraint("user_id", "app_id", name="uq_library_favorite_user_app"),
    )

    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    resource_id = Column(Integer, ForeignKey("library_resources.id", ondelete="CASCADE"), nullable=True, index=True)
    app_id = Column(Integer, ForeignKey("educational_apps.id", ondelete="CASCADE"), nullable=True, index=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    resource = relationship("Resource", back_populates="favorites")
    app = relationship("EducationalApp")


class ReadingProgress(Base):
    __tablename__ = "library_reading_progress"
    __table_args__ = (
        UniqueConstraint("user_id", "resource_id", name="uq_library_progress_user_res"),
    )

    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    resource_id = Column(Integer, ForeignKey("library_resources.id", ondelete="CASCADE"), nullable=False, index=True)
    current_page = Column(Integer, default=1, nullable=False)
    total_pages = Column(Integer, default=1, nullable=False)
    progress_percentage = Column(Float, default=0.0, nullable=False)
    is_completed = Column(Boolean, default=False, nullable=False)
    last_opened_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), server_default=func.now(), onupdate=func.now())

    resource = relationship("Resource", back_populates="reading_progress_records")


class AppStoreCategory(Base):
    __tablename__ = "library_app_categories"

    id = Column(Integer, primary_key=True, index=True)
    slug = Column(String(64), unique=True, nullable=False, index=True)
    name = Column(String(120), nullable=False)
    subtitle = Column(String(255), nullable=True)
    icon = Column(String(64), default="apps", nullable=False)
    accent_color = Column(String(32), default="#2563EB", nullable=False)
    display_order = Column(Integer, default=1, nullable=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())


class EducationalApp(Base):
    __tablename__ = "educational_apps"

    id = Column(Integer, primary_key=True, index=True)
    name = Column(String(200), nullable=False, index=True)
    developer = Column(String(160), nullable=True)
    description = Column(Text, nullable=False)
    category = Column(String(120), nullable=False, index=True)
    category_slug = Column(String(64), nullable=False, index=True)
    icon_url = Column(String(1000), nullable=True)
    icon_name = Column(String(64), default="apps", nullable=False)
    accent_color = Column(String(32), default="#2563EB", nullable=False)
    android_package_name = Column(String(200), unique=True, nullable=False, index=True)
    play_store_url = Column(String(1000), nullable=False)
    ios_app_store_url = Column(String(1000), nullable=True)
    web_alternative_url = Column(String(1000), nullable=True)

    supports_grade_9 = Column(Boolean, default=False, nullable=False)
    supports_grade_10 = Column(Boolean, default=False, nullable=False)
    supports_grade_11 = Column(Boolean, default=False, nullable=False)
    supports_grade_12 = Column(Boolean, default=False, nullable=False)
    supports_natural_science = Column(Boolean, default=False, nullable=False)
    supports_social_science = Column(Boolean, default=False, nullable=False)

    disclaimer_note = Column(String(500), nullable=True)
    published = Column(Boolean, default=True, nullable=False, index=True)
    display_order = Column(Integer, default=1, nullable=False)
    created_by = Column(Integer, ForeignKey("users.id", ondelete="SET NULL"), nullable=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), server_default=func.now(), onupdate=func.now())

    curriculum_links = relationship(
        "EducationalAppCurriculumLink",
        back_populates="app",
        cascade="all, delete-orphan",
    )
    user_states = relationship(
        "EducationalAppUserState",
        back_populates="app",
        cascade="all, delete-orphan",
    )


class EducationalAppCurriculumLink(Base):
    __tablename__ = "educational_app_curriculum_links"

    id = Column(Integer, primary_key=True, index=True)
    app_id = Column(Integer, ForeignKey("educational_apps.id", ondelete="CASCADE"), nullable=False, index=True)
    grade_id = Column(Integer, ForeignKey("library_grades.id", ondelete="CASCADE"), nullable=True, index=True)
    stream_id = Column(Integer, ForeignKey("library_streams.id", ondelete="SET NULL"), nullable=True, index=True)
    subject_id = Column(Integer, ForeignKey("library_subjects.id", ondelete="CASCADE"), nullable=True, index=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    app = relationship("EducationalApp", back_populates="curriculum_links")
    grade = relationship("Grade")
    stream = relationship("Stream")
    subject = relationship("Subject")


class EducationalAppUserState(Base):
    __tablename__ = "educational_app_user_states"
    __table_args__ = (
        UniqueConstraint("user_id", "app_id", name="uq_edu_app_user_state"),
    )

    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    app_id = Column(Integer, ForeignKey("educational_apps.id", ondelete="CASCADE"), nullable=False, index=True)
    is_favorite = Column(Boolean, default=False, nullable=False)
    last_opened_at = Column(DateTime(timezone=True), nullable=True)
    open_count = Column(Integer, default=0, nullable=False)

    app = relationship("EducationalApp", back_populates="user_states")


# Semantic aliases per domain schema specification
AppCatalogEntry = EducationalApp
Textbook = Resource
