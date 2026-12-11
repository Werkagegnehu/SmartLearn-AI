import logging
from sqlalchemy import inspect, text
from sqlalchemy.engine import Engine
from app.database.session import Base
import app.models  # noqa: F401 - register all ORM models before create_all

logger = logging.getLogger(__name__)


def _add_columns_if_missing(engine: Engine, table: str, specs: list[tuple[str, str, str]]) -> None:
    inspector = inspect(engine)
    if table not in inspector.get_table_names():
        return
    existing = {c["name"] for c in inspector.get_columns(table)}
    with engine.begin() as conn:
        for col_name, col_type, constraints in specs:
            if col_name not in existing:
                conn.execute(text(f"ALTER TABLE {table} ADD COLUMN {col_name} {col_type} {constraints}"))
                logger.info("Added missing %s.%s column", table, col_name)


def ensure_platform_schema(engine: Engine) -> None:
    """
    Idempotently adds all platform upgrade tables and columns (teacher verification,
    course assignments, soft-deletes, study groups, video calls, AI quizzes, audit logs,
    and reports) without dropping or modifying existing records.
    """
    Base.metadata.create_all(bind=engine)
    dialect = engine.dialect.name
    ts_type = "TIMESTAMP WITH TIME ZONE" if dialect != "sqlite" else "DATETIME"
    bool_true = "NOT NULL DEFAULT TRUE" if dialect != "sqlite" else "NOT NULL DEFAULT 1"
    bool_false = "NOT NULL DEFAULT FALSE" if dialect != "sqlite" else "NOT NULL DEFAULT 0"

    _add_columns_if_missing(
        engine,
        "users",
        [
            ("is_suspended", "BOOLEAN", bool_false),
            ("suspension_reason", "TEXT", "NULL"),
            ("deleted_at", ts_type, "NULL"),
            ("verification_status", "VARCHAR(24)", "NOT NULL DEFAULT 'APPROVED'"),
        ],
    )
    _add_columns_if_missing(
        engine,
        "courses",
        [
            ("curriculum_subject_id", "INTEGER", "NULL"),
            ("grade_level", "VARCHAR(64)", "NULL"),
            ("stream", "VARCHAR(64)", "NULL"),
            ("deleted_at", ts_type, "NULL"),
            ("updated_at", ts_type, "NULL"),
        ],
    )
    _add_columns_if_missing(
        engine,
        "enrollments",
        [
            ("status", "VARCHAR(24)", "NOT NULL DEFAULT 'active'"),
            ("assigned_by_admin_id", "INTEGER", "NULL"),
            ("removed_at", ts_type, "NULL"),
        ],
    )
    _add_columns_if_missing(
        engine,
        "videos",
        [
            ("deleted_at", ts_type, "NULL"),
            ("source_type", "VARCHAR(32)", "NOT NULL DEFAULT 'youtube'"),
            ("playlist_id", "VARCHAR(120)", "NULL"),
            ("download_permission", "VARCHAR(32)", "NOT NULL DEFAULT 'none'"),
            ("media_storage_path", "VARCHAR(500)", "NULL"),
            ("media_mime_type", "VARCHAR(120)", "NULL"),
            ("media_file_size", "INTEGER", "NULL"),
            ("embed_check_status", "VARCHAR(48)", "NOT NULL DEFAULT 'url_format_only'"),
            ("embed_check_http_status", "INTEGER", "NULL"),
            ("last_checked_at", ts_type, "NULL"),
        ],
    )
    _add_columns_if_missing(
        engine,
        "chat_messages",
        [
            ("is_pinned", "BOOLEAN", bool_false),
            ("is_announcement", "BOOLEAN", bool_false),
            ("deleted_for_user_ids_json", "TEXT", "NULL"),
            ("metadata_json", "TEXT", "NULL"),
        ],
    )
    _add_columns_if_missing(
        engine,
        "in_app_notifications",
        [
            ("reference_type", "VARCHAR(48)", "NULL"),
            ("reference_id", "INTEGER", "NULL"),
            ("metadata_json", "TEXT", "NULL"),
        ],
    )
    _add_columns_if_missing(
        engine,
        "quizzes",
        [
            ("created_by_teacher_id", "INTEGER", "NULL"),
            ("topic", "VARCHAR(200)", "NULL"),
            ("grade_level", "VARCHAR(64)", "NULL"),
            ("difficulty", "VARCHAR(24)", "NOT NULL DEFAULT 'medium'"),
            ("language", "VARCHAR(16)", "NOT NULL DEFAULT 'en'"),
            ("source_reference", "TEXT", "NULL"),
            ("source_resource_id", "INTEGER", "NULL"),
            ("status", "VARCHAR(24)", "NOT NULL DEFAULT 'published'"),
            ("is_ai_generated", "BOOLEAN", bool_false),
            ("version_number", "INTEGER", "NOT NULL DEFAULT 1"),
            ("max_attempts", "INTEGER", "NOT NULL DEFAULT 1"),
            ("scheduled_start_at", ts_type, "NULL"),
            ("due_at", ts_type, "NULL"),
            ("show_answers_after_submit", "BOOLEAN", bool_true),
            ("approved_at", ts_type, "NULL"),
            ("approved_by_id", "INTEGER", "NULL"),
            ("deleted_at", ts_type, "NULL"),
            ("updated_at", ts_type, "NULL"),
        ],
    )
    _add_columns_if_missing(
        engine,
        "quiz_questions",
        [
            ("correct_answer_text", "TEXT", "NULL"),
            ("source_reference", "VARCHAR(255)", "NULL"),
            ("is_ai_generated", "BOOLEAN", bool_false),
        ],
    )
    _add_columns_if_missing(
        engine,
        "quiz_attempts",
        [
            ("status", "VARCHAR(24)", "NOT NULL DEFAULT 'submitted'"),
            ("graded_by_id", "INTEGER", "NULL"),
            ("graded_at", ts_type, "NULL"),
            ("teacher_feedback", "TEXT", "NULL"),
        ],
    )
    _add_columns_if_missing(
        engine,
        "quiz_answers",
        [
            ("is_correct", "BOOLEAN", "NULL"),
            ("needs_manual_review", "BOOLEAN", bool_false),
            ("teacher_comment", "TEXT", "NULL"),
        ],
    )
    _add_columns_if_missing(
        engine,
        "curriculum_versions",
        [
            ("education_level_id", "INTEGER", "NULL"),
            ("effective_from", ts_type, "NULL"),
            ("is_default", "BOOLEAN", bool_false),
            ("updated_at", ts_type, "NULL"),
        ],
    )
    _add_columns_if_missing(
        engine,
        "curriculum_subjects",
        [
            ("grade_id", "INTEGER", "NULL"),
            ("stream_id", "INTEGER", "NULL"),
            ("library_subject_id", "INTEGER", "NULL"),
            ("is_common", "BOOLEAN", bool_false),
            ("is_published", "BOOLEAN", bool_true),
            ("is_archived", "BOOLEAN", bool_false),
            ("updated_at", ts_type, "NULL"),
        ],
    )
    _add_columns_if_missing(
        engine,
        "curriculum_units",
        [
            ("learning_objectives", "TEXT", "NULL"),
            ("textbook_chapter", "VARCHAR(120)", "NULL"),
            ("textbook_page_range", "VARCHAR(80)", "NULL"),
            ("is_published", "BOOLEAN", bool_true),
            ("is_archived", "BOOLEAN", bool_false),
            ("updated_at", ts_type, "NULL"),
        ],
    )
    _add_columns_if_missing(
        engine,
        "curriculum_lessons",
        [
            ("content_body", "TEXT", "NULL"),
            ("textbook_pages", "VARCHAR(80)", "NULL"),
            ("practice_questions_json", "TEXT", "NULL"),
            ("video_id", "INTEGER", "NULL"),
            ("resource_id", "INTEGER", "NULL"),
            ("quiz_id", "INTEGER", "NULL"),
            ("estimated_minutes", "INTEGER", "NOT NULL DEFAULT 20"),
            ("is_published", "BOOLEAN", bool_true),
            ("is_archived", "BOOLEAN", bool_false),
            ("updated_at", ts_type, "NULL"),
        ],
    )
    _add_columns_if_missing(
        engine,
        "curriculum_resources",
        [
            ("library_resource_id", "INTEGER", "NULL"),
            ("source_id", "INTEGER", "NULL"),
            ("resource_category", "VARCHAR(32)", "NOT NULL DEFAULT 'external_website'"),
            ("is_verified", "BOOLEAN", bool_false),
            ("is_published", "BOOLEAN", bool_true),
            ("is_archived", "BOOLEAN", bool_false),
            ("http_status_code", "INTEGER", "NULL"),
            ("last_verified_at", ts_type, "NULL"),
            ("updated_at", ts_type, "NULL"),
        ],
    )
    _add_columns_if_missing(
        engine,
        "library_resources",
        [
            ("unit_id", "INTEGER", "NULL"),
            ("lesson_id", "INTEGER", "NULL"),
            ("is_archived", "BOOLEAN", bool_false),
            ("verification_notes", "TEXT", "NULL"),
            ("http_status_code", "INTEGER", "NULL"),
            ("last_verified_at", ts_type, "NULL"),
            ("version_number", "INTEGER", "NOT NULL DEFAULT 1"),
            ("replaced_by_id", "INTEGER", "NULL"),
        ],
    )
    _add_columns_if_missing(
        engine,
        "videos",
        [
            ("curriculum_subject_id", "INTEGER", "NULL"),
            ("unit_id", "INTEGER", "NULL"),
            ("curriculum_lesson_id", "INTEGER", "NULL"),
        ],
    )
    _add_columns_if_missing(
        engine,
        "quizzes",
        [
            ("curriculum_subject_id", "INTEGER", "NULL"),
            ("curriculum_unit_id", "INTEGER", "NULL"),
            ("curriculum_lesson_id", "INTEGER", "NULL"),
        ],
    )
    _add_columns_if_missing(
        engine,
        "lesson_progress",
        [
            ("last_position_seconds", "INTEGER", "NOT NULL DEFAULT 0"),
            ("updated_at", ts_type, "NULL"),
        ],
    )
