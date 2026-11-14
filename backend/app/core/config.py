import os
from pydantic_settings import BaseSettings, SettingsConfigDict
from typing import Optional

class Settings(BaseSettings):
    PROJECT_NAME: str = "SmartLearn AI Backend"
    API_V1_STR: str = "/api/v1"
    
    # Database Configuration (PostgreSQL 18 default with graceful fallback)
    DATABASE_URL: str = os.getenv(
        "DATABASE_URL", 
        "postgresql+psycopg2://postgres:27272727@localhost:5432/smartlearn_ai"
    )
    SQLITE_FALLBACK_URL: str = "sqlite:///./smartlearn.db"
    
    # Security / JWT
    SECRET_KEY: str = os.getenv("SECRET_KEY", "smartlearn-ai-secret-jwt-key-2026-production-secured")
    ALGORITHM: str = "HS256"
    ACCESS_TOKEN_EXPIRE_MINUTES: int = 60 * 24 # 24 hours
    REFRESH_TOKEN_EXPIRE_DAYS: int = 7

    # Multi-Provider AI Keys (Loaded from environment or database)
    OPENAI_API_KEY: Optional[str] = os.getenv("OPENAI_API_KEY", None)
    GEMINI_API_KEY: Optional[str] = os.getenv("GEMINI_API_KEY", None)
    ANTHROPIC_API_KEY: Optional[str] = os.getenv("ANTHROPIC_API_KEY", None)
    DEFAULT_AI_PROVIDER: str = os.getenv("DEFAULT_AI_PROVIDER", "gemini") # openai, gemini, claude, mock

    model_config = SettingsConfigDict(env_file=".env", case_sensitive=True, extra="ignore")

settings = Settings()
