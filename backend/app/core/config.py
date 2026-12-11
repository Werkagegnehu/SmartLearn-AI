import os
from pathlib import Path
from typing import List, Optional
from dotenv import load_dotenv
from pydantic_settings import BaseSettings, SettingsConfigDict

_BACKEND_ENV_FILE = Path(__file__).resolve().parents[2] / ".env"
load_dotenv(dotenv_path=_BACKEND_ENV_FILE)


class Settings(BaseSettings):
    PROJECT_NAME: str = "SmartLearn AI Backend"
    API_V1_STR: str = "/api/v1"

    # Database Configuration (PostgreSQL 18 default with graceful fallback)
    DATABASE_URL: str = os.getenv(
        "DATABASE_URL",
        "postgresql+psycopg2://postgres:27272727@localhost:5432/smartlearn_ai",
    )
    SQLITE_FALLBACK_URL: str = "sqlite:///./smartlearn.db"

    # Security / JWT
    SECRET_KEY: str = os.getenv(
        "SECRET_KEY", "smartlearn-ai-secret-jwt-key-2026-production-secured"
    )
    ALGORITHM: str = "HS256"
    ACCESS_TOKEN_EXPIRE_MINUTES: int = 60 * 24  # 24 hours
    REFRESH_TOKEN_EXPIRE_DAYS: int = 7

    # Google OAuth Configuration (never commit real secrets)
    GOOGLE_WEB_CLIENT_ID: Optional[str] = os.getenv("GOOGLE_WEB_CLIENT_ID", None)
    GOOGLE_ANDROID_CLIENT_ID: Optional[str] = os.getenv("GOOGLE_ANDROID_CLIENT_ID", None)

    # Real Email Verification & Delivery Configuration
    EMAIL_VERIFICATION_REQUIRED: bool = (
        os.getenv("EMAIL_VERIFICATION_REQUIRED", "true").lower() in ("1", "true", "yes")
    )
    EMAIL_PROVIDER: str = os.getenv("EMAIL_PROVIDER", "auto").lower()  # auto, smtp, resend
    RESEND_API_KEY: Optional[str] = os.getenv("RESEND_API_KEY", None)
    SMTP_HOST: Optional[str] = os.getenv("SMTP_HOST", None)
    SMTP_PORT: int = int(os.getenv("SMTP_PORT", "587"))
    SMTP_USERNAME: Optional[str] = os.getenv("SMTP_USERNAME", None)
    SMTP_PASSWORD: Optional[str] = os.getenv("SMTP_PASSWORD", None)
    SMTP_FROM_EMAIL: Optional[str] = os.getenv("SMTP_FROM_EMAIL", None)
    SMTP_FROM_NAME: str = os.getenv("SMTP_FROM_NAME", "SmartLearn AI")
    SMTP_USE_TLS: bool = os.getenv("SMTP_USE_TLS", "true").lower() in ("1", "true", "yes")
    SMTP_USE_SSL: bool = os.getenv("SMTP_USE_SSL", "false").lower() in ("1", "true", "yes")
    VERIFICATION_CODE_EXPIRE_MINUTES: int = int(
        os.getenv("VERIFICATION_CODE_EXPIRE_MINUTES", "15")
    )
    RESET_CODE_EXPIRE_MINUTES: int = int(
        os.getenv("RESET_CODE_EXPIRE_MINUTES", "15")
    )
    RESEND_COOLDOWN_SECONDS: int = int(os.getenv("RESEND_COOLDOWN_SECONDS", "45"))
    APP_PUBLIC_BASE_URL: str = os.getenv(
        "APP_PUBLIC_BASE_URL", "https://api.smartlearn.ai"
    )

    # Multi-Provider AI Keys (Loaded from environment or database)
    OPENAI_API_KEY: Optional[str] = os.getenv("OPENAI_API_KEY", None)
    GEMINI_API_KEY: Optional[str] = os.getenv("GEMINI_API_KEY", None)
    ANTHROPIC_API_KEY: Optional[str] = os.getenv("ANTHROPIC_API_KEY", None)
    DEFAULT_AI_PROVIDER: str = os.getenv("DEFAULT_AI_PROVIDER", "gemini")

    # Video Call / WebRTC / LiveKit Configuration
    VIDEO_CALL_ENABLED: bool = (
        os.getenv("VIDEO_CALL_ENABLED", "false").lower() in ("1", "true", "yes")
    )
    VIDEO_CALL_PROVIDER: str = os.getenv("VIDEO_CALL_PROVIDER", "webrtc").strip().lower()
    WEBRTC_STUN_URLS: str = os.getenv("WEBRTC_STUN_URLS", "")
    WEBRTC_TURN_URL: str = os.getenv("WEBRTC_TURN_URL", "")
    WEBRTC_TURN_USERNAME: str = os.getenv("WEBRTC_TURN_USERNAME", "")
    WEBRTC_TURN_CREDENTIAL: str = os.getenv("WEBRTC_TURN_CREDENTIAL", "")
    LIVEKIT_URL: Optional[str] = os.getenv("LIVEKIT_URL", None)
    LIVEKIT_API_KEY: Optional[str] = os.getenv("LIVEKIT_API_KEY", None)
    LIVEKIT_API_SECRET: Optional[str] = os.getenv("LIVEKIT_API_SECRET", None)
    VIDEO_CALL_ROOM_SECRET: str = os.getenv("VIDEO_CALL_ROOM_SECRET") or SECRET_KEY

    # Private Teacher Verification Upload Limits
    TEACHER_DOC_MAX_BYTES: int = int(os.getenv("TEACHER_DOC_MAX_BYTES", str(15 * 1024 * 1024)))

    @property
    def google_allowed_client_ids(self) -> List[str]:
        ids: List[str] = []
        for raw in (self.GOOGLE_WEB_CLIENT_ID, self.GOOGLE_ANDROID_CLIENT_ID):
            if raw and raw.strip():
                ids.append(raw.strip())
        return ids

    model_config = SettingsConfigDict(env_file=str(_BACKEND_ENV_FILE), case_sensitive=True, extra="ignore")


settings = Settings()
