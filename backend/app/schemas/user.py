from pydantic import BaseModel, ConfigDict, field_validator
from typing import Optional
from datetime import datetime
import re

class UserBase(BaseModel):
    email: str
    full_name: str
    role: str = "student" # student, teacher, admin
    institution: Optional[str] = None
    education_level: Optional[str] = None
    grade_or_year: Optional[str] = None
    department: Optional[str] = None
    qualification: Optional[str] = None
    avatar_url: Optional[str] = None
    bio: Optional[str] = None
    phone: Optional[str] = None
    preferred_language: Optional[str] = "en" # en, am, om, ti

    @field_validator('email')
    @classmethod
    def validate_email_format(cls, v: str) -> str:
        pattern = r'^[^@\s]+@[^@\s]+\.[^@\s]+$'
        if not re.match(pattern, v):
            raise ValueError('Invalid email format')
        return v.lower().strip()

class UserCreate(UserBase):
    password: str

class UserResponse(UserBase):
    id: int
    is_active: bool
    is_verified: bool
    xp_points: int = 0
    study_streak: int = 0
    total_study_hours: float = 0.0
    created_at: Optional[datetime] = None

    model_config = ConfigDict(from_attributes=True)

class UserLogin(BaseModel):
    email: str
    password: str

    @field_validator('email')
    @classmethod
    def validate_email_format(cls, v: str) -> str:
        return v.lower().strip()

class Token(BaseModel):
    access_token: str
    refresh_token: str
    token_type: str = "bearer"
    role: Optional[str] = "student"
    user_id: Optional[int] = None

class TokenPayload(BaseModel):
    sub: Optional[str] = None
    role: Optional[str] = None
