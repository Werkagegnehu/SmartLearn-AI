"""Ethiopian Curriculum Upgrade: backward-compatible GradeSubject mapping, resource verification metadata, unit/lesson linkage, and data integrity fixes.

Revision ID: 20261129_01
Revises: None
Create Date: 2026-11-29 09:50:00
"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa
from sqlalchemy import inspect, text

revision: str = "20261129_01"
down_revision: Union[str, Sequence[str], None] = (
    "20261128_01_platform_upgrade",
    "20261128_02_video_upgrade",
)
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def _ensure_column(table: str, col: sa.Column) -> None:
    bind = op.get_bind()
    insp = inspect(bind)
    if table not in insp.get_table_names():
        return
    cols = {c["name"] for c in insp.get_columns(table)}
    if col.name not in cols:
        op.add_column(table, col)


def _ensure_index(table: str, index_name: str, columns: list[str]) -> None:
    bind = op.get_bind()
    insp = inspect(bind)
    if table not in insp.get_table_names():
        return
    idxs = {i["name"] for i in insp.get_indexes(table)}
    if index_name not in idxs:
        op.create_index(index_name, table, columns, unique=False)


def upgrade() -> None:
    bind = op.get_bind()
    insp = inspect(bind)
    tables = set(insp.get_table_names())

    if "curriculum_grade_subjects" not in tables:
        op.create_table(
            "curriculum_grade_subjects",
            sa.Column("id", sa.Integer(), primary_key=True, index=True),
            sa.Column("grade_id", sa.Integer(), sa.ForeignKey("library_grades.id", ondelete="CASCADE"), nullable=False),
            sa.Column("stream_id", sa.Integer(), sa.ForeignKey("library_streams.id", ondelete="SET NULL"), nullable=True),
            sa.Column("subject_id", sa.Integer(), sa.ForeignKey("library_subjects.id", ondelete="SET NULL"), nullable=True),
            sa.Column("curriculum_subject_id", sa.Integer(), sa.ForeignKey("curriculum_subjects.id", ondelete="CASCADE"), nullable=False),
            sa.Column("curriculum_version_id", sa.Integer(), sa.ForeignKey("curriculum_versions.id", ondelete="SET NULL"), nullable=True),
            sa.Column("is_common", sa.Boolean(), nullable=False, server_default=sa.text("false")),
            sa.Column("is_optional", sa.Boolean(), nullable=False, server_default=sa.text("false")),
            sa.Column("display_order", sa.Integer(), nullable=False, server_default=sa.text("1")),
            sa.Column("is_published", sa.Boolean(), nullable=False, server_default=sa.text("true")),
            sa.Column("is_archived", sa.Boolean(), nullable=False, server_default=sa.text("false")),
            sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now()),
            sa.Column("updated_at", sa.DateTime(timezone=True), server_default=sa.func.now()),
            sa.UniqueConstraint("grade_id", "stream_id", "curriculum_subject_id", name="uq_grade_stream_curr_subj"),
        )
        op.create_index("ix_grade_subject_lookup", "curriculum_grade_subjects", ["grade_id", "stream_id", "is_published"])

    for col in (
        sa.Column("education_level_id", sa.Integer(), nullable=True),
        sa.Column("effective_from", sa.DateTime(timezone=True), nullable=True),
        sa.Column("is_default", sa.Boolean(), nullable=False, server_default=sa.text("false")),
        sa.Column("updated_at", sa.DateTime(timezone=True), nullable=True),
    ):
        _ensure_column("curriculum_versions", col)

    for col in (
        sa.Column("grade_id", sa.Integer(), nullable=True),
        sa.Column("stream_id", sa.Integer(), nullable=True),
        sa.Column("library_subject_id", sa.Integer(), nullable=True),
        sa.Column("is_common", sa.Boolean(), nullable=False, server_default=sa.text("false")),
        sa.Column("is_published", sa.Boolean(), nullable=False, server_default=sa.text("true")),
        sa.Column("is_archived", sa.Boolean(), nullable=False, server_default=sa.text("false")),
        sa.Column("updated_at", sa.DateTime(timezone=True), nullable=True),
    ):
        _ensure_column("curriculum_subjects", col)
    _ensure_index("curriculum_subjects", "ix_curriculum_subject_grade_stream", ["grade_id", "stream_id"])
    _ensure_index("curriculum_subjects", "ix_curriculum_subject_pub_arch", ["is_published", "is_archived"])

    for col in (
        sa.Column("learning_objectives", sa.Text(), nullable=True),
        sa.Column("textbook_chapter", sa.String(120), nullable=True),
        sa.Column("textbook_page_range", sa.String(80), nullable=True),
        sa.Column("is_published", sa.Boolean(), nullable=False, server_default=sa.text("true")),
        sa.Column("is_archived", sa.Boolean(), nullable=False, server_default=sa.text("false")),
        sa.Column("updated_at", sa.DateTime(timezone=True), nullable=True),
    ):
        _ensure_column("curriculum_units", col)
    _ensure_index("curriculum_units", "ix_curriculum_unit_subject_order", ["subject_id", "unit_number"])

    for col in (
        sa.Column("content_body", sa.Text(), nullable=True),
        sa.Column("textbook_pages", sa.String(80), nullable=True),
        sa.Column("practice_questions_json", sa.Text(), nullable=True),
        sa.Column("video_id", sa.Integer(), nullable=True),
        sa.Column("resource_id", sa.Integer(), nullable=True),
        sa.Column("quiz_id", sa.Integer(), nullable=True),
        sa.Column("estimated_minutes", sa.Integer(), nullable=False, server_default=sa.text("20")),
        sa.Column("is_published", sa.Boolean(), nullable=False, server_default=sa.text("true")),
        sa.Column("is_archived", sa.Boolean(), nullable=False, server_default=sa.text("false")),
        sa.Column("updated_at", sa.DateTime(timezone=True), nullable=True),
    ):
        _ensure_column("curriculum_lessons", col)
    _ensure_index("curriculum_lessons", "ix_curriculum_lesson_unit_order", ["unit_id", "lesson_number"])

    for col in (
        sa.Column("library_resource_id", sa.Integer(), nullable=True),
        sa.Column("source_id", sa.Integer(), nullable=True),
        sa.Column("resource_category", sa.String(32), nullable=False, server_default="external_website"),
        sa.Column("is_verified", sa.Boolean(), nullable=False, server_default=sa.text("false")),
        sa.Column("is_published", sa.Boolean(), nullable=False, server_default=sa.text("true")),
        sa.Column("is_archived", sa.Boolean(), nullable=False, server_default=sa.text("false")),
        sa.Column("http_status_code", sa.Integer(), nullable=True),
        sa.Column("last_verified_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("updated_at", sa.DateTime(timezone=True), nullable=True),
    ):
        _ensure_column("curriculum_resources", col)
    _ensure_index("curriculum_resources", "ix_curriculum_resource_subject_unit", ["subject_id", "unit_id"])

    for col in (
        sa.Column("unit_id", sa.Integer(), nullable=True),
        sa.Column("lesson_id", sa.Integer(), nullable=True),
        sa.Column("is_archived", sa.Boolean(), nullable=False, server_default=sa.text("false")),
        sa.Column("verification_notes", sa.Text(), nullable=True),
        sa.Column("http_status_code", sa.Integer(), nullable=True),
        sa.Column("last_verified_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("version_number", sa.Integer(), nullable=False, server_default=sa.text("1")),
        sa.Column("replaced_by_id", sa.Integer(), nullable=True),
    ):
        _ensure_column("library_resources", col)

    for col in (
        sa.Column("curriculum_subject_id", sa.Integer(), nullable=True),
        sa.Column("unit_id", sa.Integer(), nullable=True),
        sa.Column("curriculum_lesson_id", sa.Integer(), nullable=True),
    ):
        _ensure_column("videos", col)

    for col in (
        sa.Column("curriculum_subject_id", sa.Integer(), nullable=True),
        sa.Column("curriculum_unit_id", sa.Integer(), nullable=True),
        sa.Column("curriculum_lesson_id", sa.Integer(), nullable=True),
    ):
        _ensure_column("quizzes", col)

    for col in (
        sa.Column("last_position_seconds", sa.Integer(), nullable=False, server_default=sa.text("0")),
        sa.Column("updated_at", sa.DateTime(timezone=True), nullable=True),
    ):
        _ensure_column("lesson_progress", col)

    # Fix historical misclassification where video rows in library_resources carried resource_type='PDF'
    if "library_resources" in tables:
        bind.execute(
            text("UPDATE library_resources SET resource_type = 'VIDEO' WHERE resource_kind = 'video' AND resource_type = 'PDF'")
        )


def downgrade() -> None:
    # Preserve existing core data; only drop the new mapping table cleanly if reverting this revision
    bind = op.get_bind()
    if "curriculum_grade_subjects" in inspect(bind).get_table_names():
        op.drop_table("curriculum_grade_subjects")
