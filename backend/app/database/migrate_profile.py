import logging
from sqlalchemy import inspect, text
from sqlalchemy.engine import Engine
from app.database.session import Base

logger = logging.getLogger(__name__)


def ensure_profile_schema(engine: Engine) -> None:
    """
    Idempotently adds Advanced Profile & Real Authentication columns and indexes
    to existing PostgreSQL or SQLite databases without destructive drops.
    """
    Base.metadata.create_all(bind=engine)
    inspector = inspect(engine)
    if "users" not in inspector.get_table_names():
        return

    existing_cols = {col["name"] for col in inspector.get_columns("users")}
    dialect = engine.dialect.name
    bool_true = "NOT NULL DEFAULT TRUE" if dialect != "sqlite" else "NOT NULL DEFAULT 1"

    column_defs = [
        ("username", "VARCHAR", "NULL"),
        ("google_sub", "VARCHAR", "NULL"),
        ("auth_provider", "VARCHAR", "NOT NULL DEFAULT 'email'"),
        ("email_verified_at", "TIMESTAMP" if dialect != "sqlite" else "DATETIME", "NULL"),
        ("learning_goals", "TEXT", "NULL"),
        ("profile_visibility", "VARCHAR", "NOT NULL DEFAULT 'students_only'"),
        ("theme_mode", "VARCHAR", "NOT NULL DEFAULT 'system'"),
        ("notify_study_reminders", "BOOLEAN", bool_true),
        ("notify_quiz_reminders", "BOOLEAN", bool_true),
        ("notify_learning_updates", "BOOLEAN", bool_true),
        ("token_version", "INTEGER", "NOT NULL DEFAULT 1"),
    ]

    with engine.begin() as conn:
        for col_name, col_type, col_constraints in column_defs:
            if col_name not in existing_cols:
                stmt = f"ALTER TABLE users ADD COLUMN {col_name} {col_type} {col_constraints}"
                conn.execute(text(stmt))
                logger.info("Added missing users.%s column", col_name)

        existing_indexes = {idx["name"] for idx in inspector.get_indexes("users")}
        for idx_name, col in [("ix_users_username", "username"), ("ix_users_google_sub", "google_sub")]:
            if idx_name not in existing_indexes:
                try:
                    conn.execute(text(f"CREATE UNIQUE INDEX {idx_name} ON users ({col})"))
                except Exception as idx_err:
                    logger.warning("Could not create %s: %s", idx_name, idx_err)
