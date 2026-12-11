"""Add ResourceSource, Favorite, and canonical resource_type / discipline / license columns.

Revision ID: 20261127_02_sources_favs
Revises: 20261127_01_edu_app_store
Create Date: 2026-11-27 15:55:00
"""

from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


revision: str = "20261127_02_sources_favs"
down_revision: Union[str, Sequence[str], None] = "20261127_01_edu_app_store"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def _tables() -> set[str]:
    bind = op.get_bind()
    return set(sa.inspect(bind).get_table_names())


def _cols(table: str) -> set[str]:
    bind = op.get_bind()
    return {col["name"] for col in sa.inspect(bind).get_columns(table)}


def _indexes(table: str) -> set[str]:
    bind = op.get_bind()
    return {idx["name"] for idx in sa.inspect(bind).get_indexes(table)}


def upgrade() -> None:
    bind = op.get_bind()
    tables = _tables()

    if "library_resource_sources" not in tables:
        op.create_table(
            "library_resource_sources",
            sa.Column("id", sa.Integer(), primary_key=True),
            sa.Column("slug", sa.String(length=80), nullable=False, unique=True),
            sa.Column("name", sa.String(length=200), nullable=False),
            sa.Column("source_type", sa.String(length=48), nullable=False, server_default="ethiopian_curriculum"),
            sa.Column("collection_url", sa.String(length=1000), nullable=False),
            sa.Column("owner_organization", sa.String(length=200), nullable=True),
            sa.Column("license_summary", sa.String(length=200), nullable=False, server_default="Verify license before redistribution"),
            sa.Column("access_conditions", sa.Text(), nullable=True),
            sa.Column("verification_status", sa.String(length=64), nullable=False, server_default="Verified Collection"),
            sa.Column("http_status_code", sa.Integer(), nullable=True),
            sa.Column("last_verified_at", sa.DateTime(timezone=True), nullable=True),
            sa.Column("description", sa.Text(), nullable=True),
            sa.Column("is_official", sa.Boolean(), nullable=False, server_default=sa.true()),
            sa.Column("is_active", sa.Boolean(), nullable=False, server_default=sa.true()),
            sa.Column("display_order", sa.Integer(), nullable=False, server_default="1"),
            sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now()),
            sa.Column("updated_at", sa.DateTime(timezone=True), server_default=sa.func.now()),
        )
        op.create_index("ix_library_resource_sources_id", "library_resource_sources", ["id"])
        op.create_index("ix_library_resource_sources_slug", "library_resource_sources", ["slug"])
        op.create_index("ix_library_resource_sources_name", "library_resource_sources", ["name"])
        op.create_index("ix_library_resource_sources_source_type", "library_resource_sources", ["source_type"])

    res_cols = _cols("library_resources")
    res_indexes = _indexes("library_resources")
    if "source_id" not in res_cols:
        if bind.dialect.name == "sqlite":
            op.add_column("library_resources", sa.Column("source_id", sa.Integer(), nullable=True))
        else:
            op.add_column(
                "library_resources",
                sa.Column(
                    "source_id",
                    sa.Integer(),
                    sa.ForeignKey("library_resource_sources.id", ondelete="SET NULL"),
                    nullable=True,
                ),
            )
    if "ix_library_resources_source_id" not in res_indexes:
        op.create_index("ix_library_resources_source_id", "library_resources", ["source_id"])

    if "license" not in res_cols:
        op.add_column("library_resources", sa.Column("license", sa.String(length=160), nullable=True))

    if "discipline" not in res_cols:
        op.add_column("library_resources", sa.Column("discipline", sa.String(length=120), nullable=True))
    if "ix_library_resources_discipline" not in res_indexes:
        op.create_index("ix_library_resources_discipline", "library_resources", ["discipline"])

    if "resource_type" not in res_cols:
        op.add_column(
            "library_resources",
            sa.Column("resource_type", sa.String(length=32), nullable=False, server_default="PDF"),
        )
    if "ix_library_resources_resource_type" not in res_indexes:
        op.create_index("ix_library_resources_resource_type", "library_resources", ["resource_type"])

    # Backfill canonical resource_type values without touching or deleting any existing data
    bind.execute(
        sa.text(
            """
            UPDATE library_resources
            SET resource_type = CASE
                WHEN resource_kind = 'video' THEN 'VIDEO'
                WHEN resource_kind IN ('website', 'url') THEN 'WEBSITE'
                WHEN resource_kind IN ('docx', 'pptx', 'notes') THEN 'DOCUMENT'
                WHEN EXISTS (
                    SELECT 1 FROM library_resource_categories c
                    WHERE c.id = library_resources.category_id
                      AND c.slug IN ('official_textbook', 'student_textbook', 'teacher_guide', 'course_textbook')
                ) THEN 'TEXTBOOK'
                WHEN EXISTS (
                    SELECT 1 FROM library_resource_categories c
                    WHERE c.id = library_resources.category_id
                      AND c.slug = 'reference_book'
                ) THEN 'REFERENCE_BOOK'
                WHEN EXISTS (
                    SELECT 1 FROM library_resource_categories c
                    WHERE c.id = library_resources.category_id
                      AND c.slug = 'research_paper'
                ) THEN 'RESEARCH_PAPER'
                ELSE 'PDF'
            END
            """
        )
    )

    if "library_favorites" not in tables:
        op.create_table(
            "library_favorites",
            sa.Column("id", sa.Integer(), primary_key=True),
            sa.Column("user_id", sa.Integer(), sa.ForeignKey("users.id", ondelete="CASCADE"), nullable=False),
            sa.Column("resource_id", sa.Integer(), sa.ForeignKey("library_resources.id", ondelete="CASCADE"), nullable=True),
            sa.Column("app_id", sa.Integer(), sa.ForeignKey("educational_apps.id", ondelete="CASCADE"), nullable=True),
            sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now()),
            sa.UniqueConstraint("user_id", "resource_id", name="uq_library_favorite_user_res"),
            sa.UniqueConstraint("user_id", "app_id", name="uq_library_favorite_user_app"),
        )
        op.create_index("ix_library_favorites_id", "library_favorites", ["id"])
        op.create_index("ix_library_favorites_user_id", "library_favorites", ["user_id"])
        op.create_index("ix_library_favorites_resource_id", "library_favorites", ["resource_id"])
        op.create_index("ix_library_favorites_app_id", "library_favorites", ["app_id"])


def downgrade() -> None:
    tables = _tables()
    if "library_favorites" in tables:
        op.drop_table("library_favorites")

    res_indexes = _indexes("library_resources")
    for idx_name in (
        "ix_library_resources_resource_type",
        "ix_library_resources_discipline",
        "ix_library_resources_source_id",
    ):
        if idx_name in res_indexes:
            op.drop_index(idx_name, table_name="library_resources")

    res_cols = _cols("library_resources")
    for col in ("resource_type", "discipline", "license", "source_id"):
        if col in res_cols:
            op.drop_column("library_resources", col)

    if "library_resource_sources" in tables:
        op.drop_table("library_resource_sources")
