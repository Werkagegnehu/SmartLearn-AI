"""Correct High School (Grade 9-10) workflow by removing obsolete streams without data loss,
and add curriculum edition configurability + SHA-256 duplicate tracking on library resources.

Revision ID: 20261126_02_workflow
Revises: 20261126_01_library
Create Date: 2026-11-26 23:45:00
"""

from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


revision: str = "20261126_02_workflow"
down_revision: Union[str, Sequence[str], None] = "20261126_01_library"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def _col_names(table: str) -> set[str]:
    bind = op.get_bind()
    return {col["name"] for col in sa.inspect(bind).get_columns(table)}


def _idx_names(table: str) -> set[str]:
    bind = op.get_bind()
    return {idx["name"] for idx in sa.inspect(bind).get_indexes(table)}


def upgrade() -> None:
    bind = op.get_bind()

    # 1. Add curriculum edition & availability columns to library_subjects
    subj_cols = _col_names("library_subjects")
    if "curriculum_edition" not in subj_cols:
        op.add_column(
            "library_subjects",
            sa.Column(
                "curriculum_edition",
                sa.String(length=80),
                nullable=False,
                server_default="2023 MoE Edition",
            ),
        )
    if "is_optional" not in subj_cols:
        op.add_column(
            "library_subjects",
            sa.Column("is_optional", sa.Boolean(), nullable=False, server_default=sa.false()),
        )
    if "is_available" not in subj_cols:
        op.add_column(
            "library_subjects",
            sa.Column("is_available", sa.Boolean(), nullable=False, server_default=sa.true()),
        )

    # 2. Add SHA-256 content_hash to library_resources for duplicate detection
    res_cols = _col_names("library_resources")
    if "content_hash" not in res_cols:
        op.add_column(
            "library_resources",
            sa.Column("content_hash", sa.String(length=64), nullable=True),
        )
    if "ix_library_resources_content_hash" not in _idx_names("library_resources"):
        op.create_index("ix_library_resources_content_hash", "library_resources", ["content_hash"])

    # 3. Safe merge of Grade 9-10 subjects & removal of obsolete High School streams
    # IMPORTANT: Preserves ALL existing Resource records cleanly.
    hs_row = bind.execute(
        sa.text("SELECT id FROM library_education_levels WHERE slug = 'high_school'")
    ).fetchone()
    if hs_row:
        hs_id = hs_row[0]

        # Clear stream_id from all High School resources (keep resource records intact)
        bind.execute(
            sa.text("UPDATE library_resources SET stream_id = NULL WHERE education_level_id = :hs_id"),
            {"hs_id": hs_id},
        )

        # Unify stream-split Grade 9-10 subjects per (grade_id, lower(name))
        subj_rows = bind.execute(
            sa.text(
                """
                SELECT s.id, s.grade_id, g.grade_number, s.code, s.name
                FROM library_subjects s
                JOIN library_grades g ON g.id = s.grade_id
                WHERE s.education_level_id = :hs_id
                ORDER BY s.grade_id, s.id
                """
            ),
            {"hs_id": hs_id},
        ).fetchall()

        canonical_map = {}
        for s_id, g_id, g_num, code, name in subj_rows:
            norm_name = (name or "").strip().lower()
            if norm_name in ("it", "ict", "information and communication technology"):
                norm_name = "information technology"
            elif norm_name in ("civics", "citizenship"):
                norm_name = "citizenship education"
            elif norm_name in ("physical education", "hpe"):
                norm_name = "health & physical education"

            key = (g_id, norm_name)
            if key not in canonical_map:
                clean_code = code or f"SUBJ-G{g_num}"
                for suffix in ("-NS", "-SS"):
                    if clean_code.endswith(suffix):
                        clean_code = clean_code[: -len(suffix)]
                # Ensure unique clean code for this grade
                existing_code = bind.execute(
                    sa.text(
                        "SELECT id FROM library_subjects WHERE grade_id = :g_id AND code = :code AND id != :s_id"
                    ),
                    {"g_id": g_id, "code": clean_code, "s_id": s_id},
                ).fetchone()
                if existing_code:
                    # Only if another subject already has that exact code, re-point or disambiguate
                    clean_code = f"{clean_code}-{s_id}"
                bind.execute(
                    sa.text("UPDATE library_subjects SET stream_id = NULL, code = :code WHERE id = :s_id"),
                    {"code": clean_code, "s_id": s_id},
                )
                canonical_map[key] = s_id
            else:
                keep_id = canonical_map[key]
                # Re-point ALL resources (never delete resources!) to the canonical general subject
                bind.execute(
                    sa.text("UPDATE library_resources SET subject_id = :keep_id WHERE subject_id = :dup_id"),
                    {"keep_id": keep_id, "dup_id": s_id},
                )
                bind.execute(
                    sa.text("DELETE FROM library_subjects WHERE id = :dup_id"),
                    {"dup_id": s_id},
                )

        # Now safely delete obsolete High School stream rows
        bind.execute(
            sa.text("DELETE FROM library_streams WHERE education_level_id = :hs_id"),
            {"hs_id": hs_id},
        )

    # 4. Update home card display order: High School (1), Preparatory (2), University / College (3)
    bind.execute(sa.text("UPDATE library_education_levels SET display_order = 1 WHERE slug = 'high_school'"))
    bind.execute(sa.text("UPDATE library_education_levels SET display_order = 2 WHERE slug = 'preparatory'"))
    bind.execute(sa.text("UPDATE library_education_levels SET display_order = 3 WHERE slug = 'university'"))


def downgrade() -> None:
    bind = op.get_bind()
    if "ix_library_resources_content_hash" in _idx_names("library_resources"):
        op.drop_index("ix_library_resources_content_hash", table_name="library_resources")
    res_cols = _col_names("library_resources")
    if "content_hash" in res_cols:
        op.drop_column("library_resources", "content_hash")
    subj_cols = _col_names("library_subjects")
    for col in ("is_available", "is_optional", "curriculum_edition"):
        if col in subj_cols:
            op.drop_column("library_subjects", col)
    bind.execute(sa.text("UPDATE library_education_levels SET display_order = 1 WHERE slug = 'preparatory'"))
    bind.execute(sa.text("UPDATE library_education_levels SET display_order = 2 WHERE slug = 'high_school'"))
