import logging
from sqlalchemy import inspect, text
from sqlalchemy.engine import Engine
from app.database.session import Base
import app.models  # noqa: F401 - ensure all ORM models are registered before create_all

logger = logging.getLogger(__name__)


def ensure_messaging_schema(engine: Engine) -> None:
    """
    Idempotently creates Student & Teacher Connect messaging tables and adds
    user messaging/privacy preference columns on existing PostgreSQL/SQLite DBs.
    """
    Base.metadata.create_all(bind=engine)
    inspector = inspect(engine)
    if "users" not in inspector.get_table_names():
        return

    existing_cols = {col["name"] for col in inspector.get_columns("users")}
    dialect = engine.dialect.name
    bool_true = "NOT NULL DEFAULT TRUE" if dialect != "sqlite" else "NOT NULL DEFAULT 1"
    bool_false = "NOT NULL DEFAULT FALSE" if dialect != "sqlite" else "NOT NULL DEFAULT 0"

    column_defs = [
        ("allow_email_discovery", "BOOLEAN", bool_false),
        ("allow_phone_discovery", "BOOLEAN", bool_false),
        ("allow_message_requests", "BOOLEAN", bool_true),
        ("show_online_status", "BOOLEAN", bool_true),
        ("notify_messages", "BOOLEAN", bool_true),
        ("fcm_device_token", "VARCHAR", "NULL"),
    ]

    with engine.begin() as conn:
        for col_name, col_type, col_constraints in column_defs:
            if col_name not in existing_cols:
                stmt = f"ALTER TABLE users ADD COLUMN {col_name} {col_type} {col_constraints}"
                conn.execute(text(stmt))
                logger.info("Added missing users.%s column", col_name)

        # Backfill any missing usernames so every user is searchable by username
        rows = conn.execute(text("SELECT id, email, full_name FROM users WHERE username IS NULL OR username = ''")).fetchall()
        for row in rows:
            uid, email, full_name = row[0], row[1] or "", row[2] or ""
            base = email.split("@")[0].lower() if "@" in email else (full_name.lower().replace(" ", "_") or f"user_{uid}")
            import re
            base = re.sub(r"[^a-z0-9_]", "", base)[:20] or f"user_{uid}"
            candidate = base
            suffix = 1
            while conn.execute(text("SELECT id FROM users WHERE username = :u AND id != :uid"), {"u": candidate, "uid": uid}).first():
                candidate = f"{base}_{suffix}"
                suffix += 1
            conn.execute(text("UPDATE users SET username = :u WHERE id = :uid"), {"u": candidate, "uid": uid})
            logger.info("Auto-assigned username @%s to user id=%s", candidate, uid)
