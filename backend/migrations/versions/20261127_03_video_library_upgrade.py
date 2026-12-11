"""Extend video models with VideoSource, hierarchical FKs, favorites, and nullable duration.

Revision ID: 20261127_03_video_library
Revises: 20261127_02_sources_favs
Create Date: 2026-11-27 16:45:00
"""

from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


revision: str = "20261127_03_video_library"
down_revision: Union[str, Sequence[str], None] = "20261127_02_sources_favs"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def _tables() -> set[str]:
    return set(sa.inspect(op.get_bind()).get_table_names())


def _cols(table: str) -> set[str]:
    return {c["name"] for c in sa.inspect(op.get_bind()).get_columns(table)}


def _indexes(table: str) -> set[str]:
    return {i["name"] for i in sa.inspect(op.get_bind()).get_indexes(table)}


def _add_fk_col(table: str, col_name: str, target: str, ondelete: str = "SET NULL", idx: bool = True) -> None:
    bind = op.get_bind()
    cols = _cols(table)
    indexes = _indexes(table)
    if col_name not in cols:
        if bind.dialect.name == "sqlite":
            op.add_column(table, sa.Column(col_name, sa.Integer(), nullable=True))
        else:
            op.add_column(
                table,
                sa.Column(
                    col_name,
                    sa.Integer(),
                    sa.ForeignKey(target, ondelete=ondelete),
                    nullable=True,
                ),
            )
    idx_name = f"ix_{table}_{col_name}"
    if idx and idx_name not in indexes:
        op.create_index(idx_name, table, [col_name])


def upgrade() -> None:
    bind = op.get_bind()
    tables = _tables()

    if "video_sources" not in tables:
        op.create_table(
            "video_sources",
            sa.Column("id", sa.Integer(), primary_key=True),
            sa.Column("slug", sa.String(length=120), nullable=False, unique=True),
            sa.Column("name", sa.String(length=220), nullable=False),
            sa.Column("source_type", sa.String(length=48), nullable=False, server_default="playlist"),
            sa.Column("source_url", sa.String(length=1000), nullable=False),
            sa.Column("provider", sa.String(length=64), nullable=False, server_default="youtube"),
            sa.Column("external_id", sa.String(length=160), nullable=True),
            sa.Column("owner_name", sa.String(length=200), nullable=True),
            sa.Column("grade_scope", sa.String(length=120), nullable=True),
            sa.Column("stream_scope", sa.String(length=120), nullable=True),
            sa.Column("subject_scope", sa.String(length=160), nullable=True),
            sa.Column("department_scope", sa.String(length=160), nullable=True),
            sa.Column("language", sa.String(length=64), nullable=False, server_default="English"),
            sa.Column("description", sa.Text(), nullable=True),
            sa.Column("access_conditions", sa.Text(), nullable=True),
            sa.Column("verification_status", sa.String(length=80), nullable=False, server_default="Verified Source"),
            sa.Column("http_status_code", sa.Integer(), nullable=True),
            sa.Column("last_verified_at", sa.DateTime(timezone=True), nullable=True),
            sa.Column("is_official", sa.Boolean(), nullable=False, server_default=sa.true()),
            sa.Column("is_active", sa.Boolean(), nullable=False, server_default=sa.true()),
            sa.Column("is_international_reference", sa.Boolean(), nullable=False, server_default=sa.false()),
            sa.Column("display_order", sa.Integer(), nullable=False, server_default="1"),
            sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now()),
            sa.Column("updated_at", sa.DateTime(timezone=True), server_default=sa.func.now()),
        )
        op.create_index("ix_video_sources_id", "video_sources", ["id"])
        op.create_index("ix_video_sources_slug", "video_sources", ["slug"])
        op.create_index("ix_video_sources_name", "video_sources", ["name"])
        op.create_index("ix_video_sources_source_type", "video_sources", ["source_type"])
        op.create_index("ix_video_sources_provider", "video_sources", ["provider"])
        op.create_index("ix_video_sources_external_id", "video_sources", ["external_id"])
        op.create_index("ix_video_sources_is_active", "video_sources", ["is_active"])

    v_cols = _cols("videos")
    v_idx = _indexes("videos")

    if bind.dialect.name != "sqlite":
        op.alter_column("videos", "duration_seconds", existing_type=sa.Integer(), nullable=True)

    str_bool_cols = [
        ("source_url", sa.Column("source_url", sa.String(length=1000), nullable=True)),
        ("provider", sa.Column("provider", sa.String(length=64), nullable=False, server_default="youtube")),
        ("external_video_id", sa.Column("external_video_id", sa.String(length=64), nullable=True)),
        ("department_name", sa.Column("department_name", sa.String(length=160), nullable=True)),
        ("published", sa.Column("published", sa.Boolean(), nullable=False, server_default=sa.true())),
        ("is_embeddable", sa.Column("is_embeddable", sa.Boolean(), nullable=False, server_default=sa.true())),
        ("is_available", sa.Column("is_available", sa.Boolean(), nullable=False, server_default=sa.true())),
        ("is_international_reference", sa.Column("is_international_reference", sa.Boolean(), nullable=False, server_default=sa.false())),
        ("transcript_text", sa.Column("transcript_text", sa.Text(), nullable=True)),
        ("transcript_source", sa.Column("transcript_source", sa.String(length=120), nullable=True)),
        ("updated_at", sa.Column("updated_at", sa.DateTime(timezone=True), server_default=sa.func.now())),
    ]
    for cname, coldef in str_bool_cols:
        if cname not in v_cols:
            op.add_column("videos", coldef)

    for idx_col in ("provider", "external_video_id", "department_name", "published", "is_available", "title"):
        idx_name = f"ix_videos_{idx_col}"
        if idx_name not in v_idx:
            op.create_index(idx_name, "videos", [idx_col])

    _add_fk_col("videos", "source_id", "video_sources.id")
    _add_fk_col("videos", "grade_id", "library_grades.id")
    _add_fk_col("videos", "stream_id", "library_streams.id")
    _add_fk_col("videos", "subject_id", "library_subjects.id")
    _add_fk_col("videos", "institution_id", "institutions.id")
    _add_fk_col("videos", "faculty_id", "library_faculties.id")
    _add_fk_col("videos", "department_id", "library_departments.id")
    _add_fk_col("videos", "academic_year_id", "library_academic_years.id")
    _add_fk_col("videos", "semester_id", "library_semesters.id")
    _add_fk_col("videos", "library_course_id", "library_courses.id")

    # Backfill synced fields safely without altering or deleting existing rows
    bind.execute(
        sa.text(
            """
            UPDATE videos
            SET source_url = COALESCE(source_url, youtube_url),
                external_video_id = COALESCE(external_video_id, youtube_video_id),
                published = COALESCE(is_verified, true),
                updated_at = COALESCE(updated_at, created_at, CURRENT_TIMESTAMP)
            """
        )
    )
    if bind.dialect.name != "sqlite":
        bind.execute(
            sa.text(
                """
                UPDATE videos v
                SET grade_id = g.id
                FROM library_grades g
                WHERE v.grade_id IS NULL
                  AND LOWER(TRIM(COALESCE(v.grade_level, ''))) = LOWER(TRIM(g.name))
                """
            )
        )
        bind.execute(
            sa.text(
                """
                UPDATE videos v
                SET subject_id = s.id
                FROM library_subjects s
                WHERE v.subject_id IS NULL
                  AND v.grade_id = s.grade_id
                  AND s.stream_id IS NULL
                  AND LOWER(TRIM(COALESCE(v.subject, ''))) = LOWER(TRIM(s.name))
                """
            )
        )

    vp_cols = _cols("video_progress")
    if bind.dialect.name != "sqlite":
        op.alter_column("video_progress", "total_seconds", existing_type=sa.Integer(), nullable=True)
    if "is_favorite" not in vp_cols:
        op.add_column("video_progress", sa.Column("is_favorite", sa.Boolean(), nullable=False, server_default=sa.false()))
    if "updated_at" not in vp_cols:
        op.add_column("video_progress", sa.Column("updated_at", sa.DateTime(timezone=True), server_default=sa.func.now()))

    vb_cols = _cols("video_bookmarks")
    if "is_favorite" not in vb_cols:
        op.add_column("video_bookmarks", sa.Column("is_favorite", sa.Boolean(), nullable=False, server_default=sa.false()))
    if "updated_at" not in vb_cols:
        op.add_column("video_bookmarks", sa.Column("updated_at", sa.DateTime(timezone=True), server_default=sa.func.now()))


def downgrade() -> None:
    # Preserve existing student data intentionally on downgrade
    pass
