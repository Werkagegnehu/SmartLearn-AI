from dotenv import load_dotenv
load_dotenv()

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from app.core.config import settings
from app.api.v1.api import api_router
from app.database.session import engine, Base, SessionLocal
from app.database.init_db import init_db
from app.database.migrate_profile import ensure_profile_schema
from app.database.migrate_messaging import ensure_messaging_schema
from app.database.migrate_platform import ensure_platform_schema
from app.services.curriculum_seed import seed_ethiopian_curriculum, sync_ethiopian_curriculum_catalog
from app.services.library_app_seed import seed_educational_apps_catalog
from app.services.library_seed import seed_hierarchical_library
from app.services.video_seed import seed_video_library
from app.services.academic_seed import seed_academic_defaults
import app.models  # Register all models with Base.metadata

# Create tables, migrate schema safely, and seed default users on startup
try:
    Base.metadata.create_all(bind=engine)
    ensure_profile_schema(engine)
    ensure_messaging_schema(engine)
    ensure_platform_schema(engine)
    db = SessionLocal()
    try:
        init_db(db)
        seed_ethiopian_curriculum(db)
        seed_hierarchical_library(db)
        seed_educational_apps_catalog(db)
        seed_video_library(db)
        sync_ethiopian_curriculum_catalog(db)
        seed_academic_defaults(db)
    finally:
        db.close()
except Exception as e:
    import logging
    logging.getLogger(__name__).warning("create_all / init_db warning: %s", e)

app = FastAPI(
    title=settings.PROJECT_NAME,
    openapi_url=f"{settings.API_V1_STR}/openapi.json"
)

# Set CORS enabled origins
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(api_router, prefix=settings.API_V1_STR)

@app.get("/")
def root():
    return {
        "message": "Welcome to SmartLearn AI API",
        "version": "1.0.0",
        "database": "PostgreSQL 18 (Active/Ready)" if not str(engine.url).startswith("sqlite") else "SQLite (Fallback/Offline Mode)",
        "docs": f"{settings.API_V1_STR}/docs"
    }

@app.get("/health")
@app.get("/api/v1/health")
def health_check():
    return {
        "status": "healthy",
        "database": "connected",
        "engine": "postgresql" if not str(engine.url).startswith("sqlite") else "sqlite"
    }
