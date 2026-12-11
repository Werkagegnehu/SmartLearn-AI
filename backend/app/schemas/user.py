from pydantic import BaseModel, ConfigDict, field_validator, model_validator
from typing import List, Optional
from datetime import datetime
import re


class UserBase(BaseModel):
    email: str
    full_name: str
    username: Optional[str] = None
    role: str = "student"  # student, teacher, admin
    institution: Optional[str] = None
    education_level: Optional[str] = None
    grade_or_year: Optional[str] = None
    department: Optional[str] = None
    qualification: Optional[str] = None
    avatar_url: Optional[str] = None
    bio: Optional[str] = None
    phone: Optional[str] = None
    learning_goals: Optional[str] = None
    preferred_language: Optional[str] = "en"  # en, am, om, ti
    profile_visibility: str = "students_only"  # public, students_only, private
    theme_mode: str = "system"  # light, dark, system
    notify_study_reminders: bool = True
    notify_quiz_reminders: bool = True
    notify_learning_updates: bool = True
    allow_email_discovery: bool = False
    allow_phone_discovery: bool = False
    allow_message_requests: bool = True
    show_online_status: bool = True
    notify_messages: bool = True

    @field_validator("email")
    @classmethod
    def validate_email_format(cls, v: str) -> str:
        pattern = r"^[a-zA-Z0-9._%+\-]+@[a-zA-Z0-9.\-]+\.[a-zA-Z]{2,}$"
        cleaned = v.lower().strip()
        if not re.match(pattern, cleaned):
            raise ValueError("Invalid email format")
        return cleaned


class UserCreate(UserBase):
    password: str
    password_confirm: Optional[str] = None
    professional_title: Optional[str] = None
    teaching_subjects: Optional[List[str]] = None
    experience_years: int = 0
    languages: Optional[List[str]] = None

    @field_validator("password")
    @classmethod
    def validate_password_length(cls, v: str) -> str:
        if len(v) < 8:
            raise ValueError("Password must be at least 8 characters long")
        return v

    @model_validator(mode="after")
    def validate_password_confirmation(self):
        if self.password_confirm is not None and self.password != self.password_confirm:
            raise ValueError("Password confirmation does not match")
        return self


class UserResponse(UserBase):
    id: int
    auth_provider: str = "email"
    is_active: bool
    is_verified: bool
    is_suspended: bool = False
    suspension_reason: Optional[str] = None
    verification_status: str = "APPROVED"
    xp_points: int = 0
    study_streak: int = 0
    total_study_hours: float = 0.0
    last_active: Optional[datetime] = None
    created_at: Optional[datetime] = None

    model_config = ConfigDict(from_attributes=True)


class RegisterResponse(UserResponse):
    verification_required: bool = True
    expires_in_minutes: int = 15
    message: str = "Registration successful."


class VerifyEmailRequest(BaseModel):
    email: str
    code: str

    @field_validator("email")
    @classmethod
    def normalize_email(cls, v: str) -> str:
        return v.lower().strip()

    @field_validator("code")
    @classmethod
    def normalize_code(cls, v: str) -> str:
        cleaned = v.strip()
        if len(cleaned) < 4 or len(cleaned) > 64:
            raise ValueError("Invalid verification code format")
        return cleaned


class ResendVerificationRequest(BaseModel):
    email: str

    @field_validator("email")
    @classmethod
    def normalize_email(cls, v: str) -> str:
        return v.lower().strip()


class ForgotPasswordRequest(BaseModel):
    email: str

    @field_validator("email")
    @classmethod
    def normalize_email(cls, v: str) -> str:
        return v.lower().strip()


class ResetPasswordRequest(BaseModel):
    email: str
    code: str
    new_password: str
    new_password_confirm: Optional[str] = None

    @field_validator("email")
    @classmethod
    def normalize_email(cls, v: str) -> str:
        return v.lower().strip()

    @field_validator("code")
    @classmethod
    def normalize_code(cls, v: str) -> str:
        cleaned = v.strip()
        if len(cleaned) < 4 or len(cleaned) > 64:
            raise ValueError("Invalid reset code format")
        return cleaned

    @field_validator("new_password")
    @classmethod
    def validate_new_pwd(cls, v: str) -> str:
        if len(v) < 8:
            raise ValueError("New password must be at least 8 characters long")
        return v

    @model_validator(mode="after")
    def validate_confirm(self):
        if self.new_password_confirm is not None and self.new_password != self.new_password_confirm:
            raise ValueError("Password confirmation does not match")
        return self


class RefreshTokenRequest(BaseModel):
    refresh_token: str


class GoogleSignInRequest(BaseModel):
    id_token: str
    role: str = "student"


class GoogleLinkRequest(BaseModel):
    email: str
    password: str
    linking_token: str

    @field_validator("email")
    @classmethod
    def normalize_email(cls, v: str) -> str:
        return v.lower().strip()


class GoogleConfigResponse(BaseModel):
    configured: bool
    server_client_id: Optional[str] = None
    email_verification_required: bool = True
    email_delivery_configured: bool = False


class ProfileUpdateRequest(BaseModel):
    full_name: str
    username: Optional[str] = None
    bio: Optional[str] = None
    phone: Optional[str] = None
    institution: Optional[str] = None
    education_level: Optional[str] = None
    grade_or_year: Optional[str] = None
    department: Optional[str] = None
    qualification: Optional[str] = None
    learning_goals: Optional[str] = None

    @field_validator("full_name")
    @classmethod
    def validate_full_name(cls, v: str) -> str:
        cleaned = v.strip()
        if len(cleaned) < 2 or len(cleaned) > 80:
            raise ValueError("Full name must be between 2 and 80 characters")
        return cleaned

    @field_validator("username")
    @classmethod
    def validate_username(cls, v: Optional[str]) -> Optional[str]:
        if v is None:
            return None
        cleaned = v.strip().lstrip("@").lower()
        if not cleaned:
            return None
        if not re.match(r"^[a-z0-9._]{3,30}$", cleaned):
            raise ValueError(
                "Username must be 3-30 characters using lowercase letters, numbers, dots, or underscores"
            )
        return cleaned

    @field_validator("bio", "learning_goals")
    @classmethod
    def validate_long_text(cls, v: Optional[str]) -> Optional[str]:
        if v is None:
            return None
        cleaned = v.strip()
        if not cleaned:
            return None
        if len(cleaned) > 500:
            raise ValueError("Field cannot exceed 500 characters")
        return cleaned

    @field_validator("phone", "institution", "education_level", "grade_or_year", "department", "qualification")
    @classmethod
    def validate_short_text(cls, v: Optional[str]) -> Optional[str]:
        if v is None:
            return None
        cleaned = v.strip()
        if not cleaned:
            return None
        if len(cleaned) > 120:
            raise ValueError("Field cannot exceed 120 characters")
        return cleaned


class UserPreferencesUpdate(BaseModel):
    preferred_language: Optional[str] = None
    theme_mode: Optional[str] = None
    profile_visibility: Optional[str] = None
    notify_study_reminders: Optional[bool] = None
    notify_quiz_reminders: Optional[bool] = None
    notify_learning_updates: Optional[bool] = None
    allow_email_discovery: Optional[bool] = None
    allow_phone_discovery: Optional[bool] = None
    allow_message_requests: Optional[bool] = None
    show_online_status: Optional[bool] = None
    notify_messages: Optional[bool] = None

    @field_validator("preferred_language")
    @classmethod
    def validate_language(cls, v: Optional[str]) -> Optional[str]:
        if v is None:
            return None
        cleaned = v.strip().lower()
        if cleaned not in {"en", "am", "om", "ti"}:
            raise ValueError("Unsupported language code. Supported: en, am, om, ti")
        return cleaned

    @field_validator("theme_mode")
    @classmethod
    def validate_theme(cls, v: Optional[str]) -> Optional[str]:
        if v is None:
            return None
        cleaned = v.strip().lower()
        if cleaned not in {"light", "dark", "system"}:
            raise ValueError("Theme mode must be one of: light, dark, system")
        return cleaned

    @field_validator("profile_visibility")
    @classmethod
    def validate_visibility(cls, v: Optional[str]) -> Optional[str]:
        if v is None:
            return None
        cleaned = v.strip().lower()
        if cleaned not in {"public", "students_only", "private"}:
            raise ValueError("Visibility must be one of: public, students_only, private")
        return cleaned


class ChangePasswordRequest(BaseModel):
    current_password: str
    new_password: str

    @field_validator("new_password")
    @classmethod
    def validate_new_password(cls, v: str) -> str:
        if len(v) < 8:
            raise ValueError("New password must be at least 8 characters long")
        return v


class DeleteAccountRequest(BaseModel):
    password: str
    confirmation: str


class ProfileStatsResponse(BaseModel):
    gpa: Optional[float] = None
    completed_credits: float = 0.0
    semesters_count: int = 0
    total_study_hours: float = 0.0
    study_streak: int = 0
    xp_points: int = 0
    level: int = 1
    completed_lessons: int = 0
    quizzes_completed: int = 0
    enrolled_courses_count: int = 0


class EnrolledCourseSummary(BaseModel):
    id: int
    type: str
    title: str
    code_or_level: Optional[str] = None
    progress_percentage: float = 0.0
    is_completed: bool = False


class ProfileCompletionResponse(BaseModel):
    percentage: int
    completed_fields: int
    total_fields: int
    missing_fields: List[str] = []


class ProfileAchievementResponse(BaseModel):
    badge_key: str
    title: str
    description: str
    icon_name: str
    is_unlocked: bool
    xp_reward: int = 0
    earned_at: Optional[datetime] = None


class FullProfileResponse(BaseModel):
    user: UserResponse
    stats: ProfileStatsResponse
    enrolled_courses: List[EnrolledCourseSummary] = []
    profile_completion: ProfileCompletionResponse
    achievements: List[ProfileAchievementResponse] = []


class SessionStatusResponse(BaseModel):
    user_id: int
    email: str
    role: str
    token_version: int
    last_active: Optional[datetime] = None
    created_at: Optional[datetime] = None


class UserLogin(BaseModel):
    email: str
    password: str

    @field_validator("email")
    @classmethod
    def validate_email_format(cls, v: str) -> str:
        return v.lower().strip()


class Token(BaseModel):
    access_token: str
    refresh_token: str
    token_type: str = "bearer"
    role: Optional[str] = "student"
    user_id: Optional[int] = None
    user: Optional[UserResponse] = None


class TokenPayload(BaseModel):
    sub: Optional[str] = None
    role: Optional[str] = None
