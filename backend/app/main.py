from dotenv import load_dotenv
load_dotenv()

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from app.core.config import settings
from app.api.v1.api import api_router
from app.database.session import engine, Base, SessionLocal
from app.database.init_db import init_db
from app.services.curriculum_seed import seed_ethiopian_curriculum
import app.models  # Register all models with Base.metadata

# Create tables and seed default users automatically on startup
try:
    Base.metadata.create_all(bind=engine)
    db = SessionLocal()
    try:
        init_db(db)
        seed_ethiopian_curriculum(db)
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
