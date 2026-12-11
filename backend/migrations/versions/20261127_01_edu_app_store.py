"""Add Education App Store catalog tables without altering or resetting existing data.

Revision ID: 20261127_01_edu_app_store
Revises: 20261126_02_workflow
Create Date: 2026-11-27 00:35:00
"""

from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


revision: str = "20261127_01_edu_app_store"
down_revision: Union[str, Sequence[str], None] = "20261126_02_workflow"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def _table_names() -> set[str]:
    bind = op.get_bind()
    return set(sa.inspect(bind).get_table_names())


def upgrade() -> None:
    existing = _table_names()

    if "library_app_categories" not in existing:
        op.create_table(
            "library_app_categories",
            sa.Column("id", sa.Integer(), primary_key=True),
            sa.Column("slug", sa.String(length=64), nullable=False, unique=True),
            sa.Column("name", sa.String(length=120), nullable=False),
            sa.Column("subtitle", sa.String(length=255), nullable=True),
            sa.Column("icon", sa.String(length=64), nullable=False, server_default="apps"),
            sa.Column("accent_color", sa.String(length=32), nullable=False, server_default="#2563EB"),
            sa.Column("display_order", sa.Integer(), nullable=False, server_default="1"),
            sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now()),
        )
        op.create_index("ix_library_app_categories_id", "library_app_categories", ["id"])
        op.create_index("ix_library_app_categories_slug", "library_app_categories", ["slug"])

    if "educational_apps" not in existing:
        op.create_table(
            "educational_apps",
            sa.Column("id", sa.Integer(), primary_key=True),
            sa.Column("name", sa.String(length=200), nullable=False),
            sa.Column("developer", sa.String(length=160), nullable=True),
            sa.Column("description", sa.Text(), nullable=False),
            sa.Column("category", sa.String(length=120), nullable=False),
            sa.Column("category_slug", sa.String(length=64), nullable=False),
            sa.Column("icon_url", sa.String(length=1000), nullable=True),
            sa.Column("icon_name", sa.String(length=64), nullable=False, server_default="apps"),
            sa.Column("accent_color", sa.String(length=32), nullable=False, server_default="#2563EB"),
            sa.Column("android_package_name", sa.String(length=200), nullable=False, unique=True),
            sa.Column("play_store_url", sa.String(length=1000), nullable=False),
            sa.Column("ios_app_store_url", sa.String(length=1000), nullable=True),
            sa.Column("web_alternative_url", sa.String(length=1000), nullable=True),
            sa.Column("supports_grade_9", sa.Boolean(), nullable=False, server_default=sa.false()),
            sa.Column("supports_grade_10", sa.Boolean(), nullable=False, server_default=sa.false()),
            sa.Column("supports_grade_11", sa.Boolean(), nullable=False, server_default=sa.false()),
            sa.Column("supports_grade_12", sa.Boolean(), nullable=False, server_default=sa.false()),
            sa.Column("supports_natural_science", sa.Boolean(), nullable=False, server_default=sa.false()),
            sa.Column("supports_social_science", sa.Boolean(), nullable=False, server_default=sa.false()),
            sa.Column("disclaimer_note", sa.String(length=500), nullable=True),
            sa.Column("published", sa.Boolean(), nullable=False, server_default=sa.true()),
            sa.Column("display_order", sa.Integer(), nullable=False, server_default="1"),
            sa.Column("created_by", sa.Integer(), sa.ForeignKey("users.id", ondelete="SET NULL"), nullable=True),
            sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now()),
            sa.Column("updated_at", sa.DateTime(timezone=True), server_default=sa.func.now()),
        )
        op.create_index("ix_educational_apps_id", "educational_apps", ["id"])
        op.create_index("ix_educational_apps_name", "educational_apps", ["name"])
        op.create_index("ix_educational_apps_category", "educational_apps", ["category"])
        op.create_index("ix_educational_apps_category_slug", "educational_apps", ["category_slug"])
        op.create_index("ix_educational_apps_android_package_name", "educational_apps", ["android_package_name"])
        op.create_index("ix_educational_apps_published", "educational_apps", ["published"])

    if "educational_app_curriculum_links" not in existing:
        op.create_table(
            "educational_app_curriculum_links",
            sa.Column("id", sa.Integer(), primary_key=True),
            sa.Column("app_id", sa.Integer(), sa.ForeignKey("educational_apps.id", ondelete="CASCADE"), nullable=False),
            sa.Column("grade_id", sa.Integer(), sa.ForeignKey("library_grades.id", ondelete="CASCADE"), nullable=True),
            sa.Column("stream_id", sa.Integer(), sa.ForeignKey("library_streams.id", ondelete="SET NULL"), nullable=True),
            sa.Column("subject_id", sa.Integer(), sa.ForeignKey("library_subjects.id", ondelete="CASCADE"), nullable=True),
            sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now()),
        )
        op.create_index("ix_edu_app_links_id", "educational_app_curriculum_links", ["id"])
        op.create_index("ix_edu_app_links_app_id", "educational_app_curriculum_links", ["app_id"])
        op.create_index("ix_edu_app_links_grade_id", "educational_app_curriculum_links", ["grade_id"])
        op.create_index("ix_edu_app_links_stream_id", "educational_app_curriculum_links", ["stream_id"])
        op.create_index("ix_edu_app_links_subject_id", "educational_app_curriculum_links", ["subject_id"])

    if "educational_app_user_states" not in existing:
        op.create_table(
            "educational_app_user_states",
            sa.Column("id", sa.Integer(), primary_key=True),
            sa.Column("user_id", sa.Integer(), sa.ForeignKey("users.id", ondelete="CASCADE"), nullable=False),
            sa.Column("app_id", sa.Integer(), sa.ForeignKey("educational_apps.id", ondelete="CASCADE"), nullable=False),
            sa.Column("is_favorite", sa.Boolean(), nullable=False, server_default=sa.false()),
            sa.Column("last_opened_at", sa.DateTime(timezone=True), nullable=True),
            sa.Column("open_count", sa.Integer(), nullable=False, server_default="0"),
            sa.UniqueConstraint("user_id", "app_id", name="uq_edu_app_user_state"),
        )
        op.create_index("ix_edu_app_user_state_id", "educational_app_user_states", ["id"])
        op.create_index("ix_edu_app_user_state_user_id", "educational_app_user_states", ["user_id"])
        op.create_index("ix_edu_app_user_state_app_id", "educational_app_user_states", ["app_id"])


def downgrade() -> None:
    existing = _table_names()
    if "educational_app_user_states" in existing:
        op.drop_table("educational_app_user_states")
    if "educational_app_curriculum_links" in existing:
        op.drop_table("educational_app_curriculum_links")
    if "educational_apps" in existing:
        op.drop_table("educational_apps")
    if "library_app_categories" in existing:
        op.drop_table("library_app_categories")
