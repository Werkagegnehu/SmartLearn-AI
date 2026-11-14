import logging
from sqlalchemy import create_engine
from sqlalchemy.orm import declarative_base, sessionmaker
from sqlalchemy.exc import OperationalError
from app.core.config import settings

logger = logging.getLogger(__name__)

Base = declarative_base()

def init_engine():
    target_url = settings.DATABASE_URL
    if target_url.startswith("postgresql+psycopg://"):
        target_url = target_url.replace("postgresql+psycopg://", "postgresql+psycopg2://")
    elif target_url.startswith("postgresql://") and "+psycopg2" not in target_url:
        target_url = target_url.replace("postgresql://", "postgresql+psycopg2://")

    is_sqlite = target_url.startswith("sqlite")
    connect_args = {"check_same_thread": False} if is_sqlite else {"connect_timeout": 2}

    try:
        engine = create_engine(target_url, pool_pre_ping=True, connect_args=connect_args)
        with engine.connect() as conn:
            logger.info("Database connection active: %s", target_url.split("@")[-1] if "@" in target_url else target_url)
        return engine
    except Exception as e:
        logger.warning(
            "Primary database connection failed (%s). Falling back to resilient local SQLite storage: %s",
            e,
            settings.SQLITE_FALLBACK_URL
        )
        fallback_engine = create_engine(
            settings.SQLITE_FALLBACK_URL,
            pool_pre_ping=True,
            connect_args={"check_same_thread": False}
        )
        return fallback_engine

engine = init_engine()
SessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)

def get_db():
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()
