"""Add normalized hierarchical Library & Curriculum Explorer tables.

Revision ID: 20261126_01_library
Revises:
Create Date: 2026-11-26 22:45:00
"""

from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


revision: str = "20261126_01_library"
down_revision: Union[str, Sequence[str], None] = None
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def _existing_tables() -> set[str]:
    bind = op.get_bind()
    return set(sa.inspect(bind).get_table_names())


def upgrade() -> None:
    tables = _existing_tables()

    if "library_education_levels" not in tables:
        op.create_table(
            "library_education_levels",
            sa.Column("id", sa.Integer(), primary_key=True, autoincrement=True),
            sa.Column("slug", sa.String(length=64), nullable=False, unique=True),
            sa.Column("name", sa.String(length=120), nullable=False),
            sa.Column("short_name", sa.String(length=64), nullable=False),
            sa.Column("subtitle", sa.String(length=255), nullable=True),
            sa.Column("description", sa.Text(), nullable=True),
            sa.Column("icon", sa.String(length=64), nullable=False, server_default="school"),
            sa.Column("accent_color", sa.String(length=32), nullable=False, server_default="#4F46E5"),
            sa.Column("display_order", sa.Integer(), nullable=False, server_default="1"),
            sa.Column("is_active", sa.Boolean(), nullable=False, server_default=sa.true()),
            sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now()),
        )

    if "library_streams" not in tables:
        op.create_table(
            "library_streams",
            sa.Column("id", sa.Integer(), primary_key=True, autoincrement=True),
            sa.Column("education_level_id", sa.Integer(), sa.ForeignKey("library_education_levels.id", ondelete="CASCADE"), nullable=False),
            sa.Column("slug", sa.String(length=64), nullable=False),
            sa.Column("name", sa.String(length=120), nullable=False),
            sa.Column("description", sa.Text(), nullable=True),
            sa.Column("icon", sa.String(length=64), nullable=False, server_default="science"),
            sa.Column("accent_color", sa.String(length=32), nullable=False, server_default="#0891B2"),
            sa.Column("display_order", sa.Integer(), nullable=False, server_default="1"),
            sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now()),
            sa.UniqueConstraint("education_level_id", "slug", name="uq_library_stream_level_slug"),
        )

    if "library_grades" not in tables:
        op.create_table(
            "library_grades",
            sa.Column("id", sa.Integer(), primary_key=True, autoincrement=True),
            sa.Column("education_level_id", sa.Integer(), sa.ForeignKey("library_education_levels.id", ondelete="CASCADE"), nullable=False),
            sa.Column("slug", sa.String(length=64), nullable=False),
            sa.Column("name", sa.String(length=64), nullable=False),
            sa.Column("grade_number", sa.Integer(), nullable=False),
            sa.Column("description", sa.Text(), nullable=True),
            sa.Column("display_order", sa.Integer(), nullable=False, server_default="1"),
            sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now()),
            sa.UniqueConstraint("education_level_id", "slug", name="uq_library_grade_level_slug"),
        )

    if "library_subjects" not in tables:
        op.create_table(
            "library_subjects",
            sa.Column("id", sa.Integer(), primary_key=True, autoincrement=True),
            sa.Column("education_level_id", sa.Integer(), sa.ForeignKey("library_education_levels.id", ondelete="CASCADE"), nullable=False),
            sa.Column("grade_id", sa.Integer(), sa.ForeignKey("library_grades.id", ondelete="CASCADE"), nullable=False),
            sa.Column("stream_id", sa.Integer(), sa.ForeignKey("library_streams.id", ondelete="SET NULL"), nullable=True),
            sa.Column("legacy_curriculum_subject_id", sa.Integer(), sa.ForeignKey("curriculum_subjects.id", ondelete="SET NULL"), nullable=True),
            sa.Column("code", sa.String(length=64), nullable=False),
            sa.Column("name", sa.String(length=160), nullable=False),
            sa.Column("description", sa.Text(), nullable=True),
            sa.Column("icon", sa.String(length=64), nullable=False, server_default="menu_book"),
            sa.Column("color_hex", sa.String(length=32), nullable=False, server_default="#2563EB"),
            sa.Column("display_order", sa.Integer(), nullable=False, server_default="1"),
            sa.Column("is_official", sa.Boolean(), nullable=False, server_default=sa.true()),
            sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now()),
            sa.UniqueConstraint("grade_id", "stream_id", "code", name="uq_library_subject_grade_stream_code"),
        )

    if "library_faculties" not in tables:
        op.create_table(
            "library_faculties",
            sa.Column("id", sa.Integer(), primary_key=True, autoincrement=True),
            sa.Column("institution_id", sa.Integer(), sa.ForeignKey("institutions.id", ondelete="CASCADE"), nullable=False),
            sa.Column("name", sa.String(length=200), nullable=False),
            sa.Column("code", sa.String(length=64), nullable=True),
            sa.Column("description", sa.Text(), nullable=True),
            sa.Column("display_order", sa.Integer(), nullable=False, server_default="1"),
            sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now()),
            sa.UniqueConstraint("institution_id", "name", name="uq_library_faculty_institution_name"),
        )

    if "library_departments" not in tables:
        op.create_table(
            "library_departments",
            sa.Column("id", sa.Integer(), primary_key=True, autoincrement=True),
            sa.Column("institution_id", sa.Integer(), sa.ForeignKey("institutions.id", ondelete="CASCADE"), nullable=False),
            sa.Column("faculty_id", sa.Integer(), sa.ForeignKey("library_faculties.id", ondelete="CASCADE"), nullable=False),
            sa.Column("program_type", sa.String(length=64), nullable=False, server_default="Undergraduate"),
            sa.Column("name", sa.String(length=200), nullable=False),
            sa.Column("code", sa.String(length=64), nullable=True),
            sa.Column("degree_awarded", sa.String(length=80), nullable=False, server_default="BSc"),
            sa.Column("duration_years", sa.Integer(), nullable=False, server_default="4"),
            sa.Column("description", sa.Text(), nullable=True),
            sa.Column("legacy_program_id", sa.Integer(), sa.ForeignKey("university_programs.id", ondelete="SET NULL"), nullable=True),
            sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now()),
            sa.UniqueConstraint("faculty_id", "program_type", "name", name="uq_library_dept_faculty_prog_name"),
        )

    if "library_academic_years" not in tables:
        op.create_table(
            "library_academic_years",
            sa.Column("id", sa.Integer(), primary_key=True, autoincrement=True),
            sa.Column("department_id", sa.Integer(), sa.ForeignKey("library_departments.id", ondelete="CASCADE"), nullable=False),
            sa.Column("year_number", sa.Integer(), nullable=False),
            sa.Column("name", sa.String(length=120), nullable=False),
            sa.Column("display_order", sa.Integer(), nullable=False, server_default="1"),
            sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now()),
            sa.UniqueConstraint("department_id", "year_number", name="uq_library_year_dept_num"),
        )

    if "library_semesters" not in tables:
        op.create_table(
            "library_semesters",
            sa.Column("id", sa.Integer(), primary_key=True, autoincrement=True),
            sa.Column("academic_year_id", sa.Integer(), sa.ForeignKey("library_academic_years.id", ondelete="CASCADE"), nullable=False),
            sa.Column("semester_number", sa.Integer(), nullable=False),
            sa.Column("name", sa.String(length=80), nullable=False),
            sa.Column("display_order", sa.Integer(), nullable=False, server_default="1"),
            sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now()),
            sa.UniqueConstraint("academic_year_id", "semester_number", name="uq_library_semester_year_num"),
        )

    if "library_courses" not in tables:
        op.create_table(
            "library_courses",
            sa.Column("id", sa.Integer(), primary_key=True, autoincrement=True),
            sa.Column("department_id", sa.Integer(), sa.ForeignKey("library_departments.id", ondelete="CASCADE"), nullable=False),
            sa.Column("academic_year_id", sa.Integer(), sa.ForeignKey("library_academic_years.id", ondelete="CASCADE"), nullable=False),
            sa.Column("semester_id", sa.Integer(), sa.ForeignKey("library_semesters.id", ondelete="CASCADE"), nullable=False),
            sa.Column("legacy_university_course_id", sa.Integer(), sa.ForeignKey("university_courses.id", ondelete="SET NULL"), nullable=True),
            sa.Column("code", sa.String(length=64), nullable=False),
            sa.Column("title", sa.String(length=220), nullable=False),
            sa.Column("credit_hours", sa.Float(), nullable=False, server_default="3.0"),
            sa.Column("description", sa.Text(), nullable=True),
            sa.Column("prerequisites", sa.String(length=255), nullable=True),
            sa.Column("is_common_course", sa.Boolean(), nullable=False, server_default=sa.false()),
            sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now()),
            sa.UniqueConstraint("semester_id", "code", name="uq_library_course_semester_code"),
        )

    if "library_resource_categories" not in tables:
        op.create_table(
            "library_resource_categories",
            sa.Column("id", sa.Integer(), primary_key=True, autoincrement=True),
            sa.Column("slug", sa.String(length=64), nullable=False, unique=True),
            sa.Column("name", sa.String(length=120), nullable=False),
            sa.Column("scope", sa.String(length=32), nullable=False, server_default="both"),
            sa.Column("icon", sa.String(length=64), nullable=False, server_default="description"),
            sa.Column("display_order", sa.Integer(), nullable=False, server_default="1"),
            sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now()),
        )

    if "library_resources" not in tables:
        op.create_table(
            "library_resources",
            sa.Column("id", sa.Integer(), primary_key=True, autoincrement=True),
            sa.Column("title", sa.String(length=255), nullable=False),
            sa.Column("author", sa.String(length=200), nullable=False, server_default="Unknown"),
            sa.Column("edition", sa.String(length=80), nullable=True),
            sa.Column("language", sa.String(length=32), nullable=False, server_default="en"),
            sa.Column("source", sa.String(length=200), nullable=True),
            sa.Column("publication_year", sa.Integer(), nullable=True),
            sa.Column("description", sa.Text(), nullable=True),
            sa.Column("category_id", sa.Integer(), sa.ForeignKey("library_resource_categories.id", ondelete="RESTRICT"), nullable=False),
            sa.Column("education_level_id", sa.Integer(), sa.ForeignKey("library_education_levels.id", ondelete="SET NULL"), nullable=True),
            sa.Column("grade_id", sa.Integer(), sa.ForeignKey("library_grades.id", ondelete="SET NULL"), nullable=True),
            sa.Column("stream_id", sa.Integer(), sa.ForeignKey("library_streams.id", ondelete="SET NULL"), nullable=True),
            sa.Column("subject_id", sa.Integer(), sa.ForeignKey("library_subjects.id", ondelete="CASCADE"), nullable=True),
            sa.Column("institution_id", sa.Integer(), sa.ForeignKey("institutions.id", ondelete="SET NULL"), nullable=True),
            sa.Column("faculty_id", sa.Integer(), sa.ForeignKey("library_faculties.id", ondelete="SET NULL"), nullable=True),
            sa.Column("department_id", sa.Integer(), sa.ForeignKey("library_departments.id", ondelete="SET NULL"), nullable=True),
            sa.Column("academic_year_id", sa.Integer(), sa.ForeignKey("library_academic_years.id", ondelete="SET NULL"), nullable=True),
            sa.Column("semester_id", sa.Integer(), sa.ForeignKey("library_semesters.id", ondelete="SET NULL"), nullable=True),
            sa.Column("course_id", sa.Integer(), sa.ForeignKey("library_courses.id", ondelete="CASCADE"), nullable=True),
            sa.Column("resource_kind", sa.String(length=32), nullable=False, server_default="pdf"),
            sa.Column("stored_file_path", sa.String(length=500), nullable=True),
            sa.Column("original_filename", sa.String(length=255), nullable=True),
            sa.Column("mime_type", sa.String(length=120), nullable=True),
            sa.Column("file_size_bytes", sa.Integer(), nullable=False, server_default="0"),
            sa.Column("pages_count", sa.Integer(), nullable=False, server_default="1"),
            sa.Column("thumbnail_path", sa.String(length=500), nullable=True),
            sa.Column("external_url", sa.String(length=1000), nullable=True),
            sa.Column("extracted_text_json", sa.Text(), nullable=True),
            sa.Column("is_download_permitted", sa.Boolean(), nullable=False, server_default=sa.true()),
            sa.Column("is_published", sa.Boolean(), nullable=False, server_default=sa.true()),
            sa.Column("is_authorized", sa.Boolean(), nullable=False, server_default=sa.true()),
            sa.Column("is_sample", sa.Boolean(), nullable=False, server_default=sa.false()),
            sa.Column("verification_status", sa.String(length=80), nullable=False, server_default="Authorized"),
            sa.Column("download_count", sa.Integer(), nullable=False, server_default="0"),
            sa.Column("uploader_id", sa.Integer(), sa.ForeignKey("users.id", ondelete="SET NULL"), nullable=True),
            sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now()),
            sa.Column("updated_at", sa.DateTime(timezone=True), server_default=sa.func.now()),
        )

    if "library_bookmarks" not in tables:
        op.create_table(
            "library_bookmarks",
            sa.Column("id", sa.Integer(), primary_key=True, autoincrement=True),
            sa.Column("user_id", sa.Integer(), sa.ForeignKey("users.id", ondelete="CASCADE"), nullable=False),
            sa.Column("resource_id", sa.Integer(), sa.ForeignKey("library_resources.id", ondelete="CASCADE"), nullable=False),
            sa.Column("page_number", sa.Integer(), nullable=False, server_default="1"),
            sa.Column("is_favorite", sa.Boolean(), nullable=False, server_default=sa.true()),
            sa.Column("note", sa.Text(), nullable=True),
            sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now()),
            sa.UniqueConstraint("user_id", "resource_id", "page_number", name="uq_library_bookmark_user_res_page"),
        )

    if "library_reading_progress" not in tables:
        op.create_table(
            "library_reading_progress",
            sa.Column("id", sa.Integer(), primary_key=True, autoincrement=True),
            sa.Column("user_id", sa.Integer(), sa.ForeignKey("users.id", ondelete="CASCADE"), nullable=False),
            sa.Column("resource_id", sa.Integer(), sa.ForeignKey("library_resources.id", ondelete="CASCADE"), nullable=False),
            sa.Column("current_page", sa.Integer(), nullable=False, server_default="1"),
            sa.Column("total_pages", sa.Integer(), nullable=False, server_default="1"),
            sa.Column("progress_percentage", sa.Float(), nullable=False, server_default="0.0"),
            sa.Column("is_completed", sa.Boolean(), nullable=False, server_default=sa.false()),
            sa.Column("last_opened_at", sa.DateTime(timezone=True), server_default=sa.func.now()),
            sa.Column("updated_at", sa.DateTime(timezone=True), server_default=sa.func.now()),
            sa.UniqueConstraint("user_id", "resource_id", name="uq_library_progress_user_res"),
        )


def downgrade() -> None:
    tables = _existing_tables()
    for tbl in (
        "library_reading_progress",
        "library_bookmarks",
        "library_resources",
        "library_resource_categories",
        "library_courses",
        "library_semesters",
        "library_academic_years",
        "library_departments",
        "library_faculties",
        "library_subjects",
        "library_grades",
        "library_streams",
        "library_education_levels",
    ):
        if tbl in tables:
            op.drop_table(tbl)
