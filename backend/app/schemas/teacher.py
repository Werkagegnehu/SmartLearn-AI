from datetime import datetime
from typing import List, Optional
from pydantic import BaseModel, Field, field_validator
import re


class TeacherDocumentResponse(BaseModel):
    id: int
    doc_type: str
    original_filename: str
    mime_type: str
    file_size: int
    is_public: bool = False
    download_url: str
    created_at: Optional[datetime] = None


class TeacherVerificationResponse(BaseModel):
    id: int
    user_id: int
    status: str
    submission_count: int = 1
    submitted_at: Optional[datetime] = None
    reviewed_at: Optional[datetime] = None
    reviewer_id: Optional[int] = None
    rejection_reason: Optional[str] = None
    admin_notes: Optional[str] = None


class TeacherProfileUpdateRequest(BaseModel):
    full_name: Optional[str] = None
    username: Optional[str] = None
    professional_title: Optional[str] = None
    bio: Optional[str] = None
    institution: Optional[str] = None
    department: Optional[str] = None
    teaching_subjects: Optional[List[str]] = None
    experience_years: Optional[int] = Field(default=None, ge=0, le=70)
    qualifications: Optional[str] = None
    languages: Optional[List[str]] = None
    phone: Optional[str] = None
    is_public_profile_enabled: Optional[bool] = None

    @field_validator("username")
    @classmethod
    def validate_username(cls, v: Optional[str]) -> Optional[str]:
        if v is None:
            return None
        cleaned = v.strip().lstrip("@").lower()
        if not cleaned:
            return None
        if not re.match(r"^[a-z0-9._]{3,30}$", cleaned):
            raise ValueError("Username must be 3-30 characters (lowercase letters, digits, dots, underscores).")
        return cleaned


class TeacherResubmitRequest(BaseModel):
    note: Optional[str] = Field(default=None, max_length=1000)


class TeacherAssignedCourseItem(BaseModel):
    id: int
    title: str
    level: str
    grade_level: Optional[str] = None
    role_in_course: str = "primary"
    is_published: bool = True
    enrolled_students_count: int = 0


class TeacherPrivateProfileResponse(BaseModel):
    user_id: int
    email: str
    full_name: str
    username: Optional[str] = None
    phone: Optional[str] = None
    avatar_url: Optional[str] = None
    verification_status: str
    professional_title: Optional[str] = None
    bio: Optional[str] = None
    institution: Optional[str] = None
    department: Optional[str] = None
    teaching_subjects: List[str] = []
    experience_years: int = 0
    qualifications: Optional[str] = None
    languages: List[str] = ["English"]
    is_public_profile_enabled: bool = True
    public_cv_document_id: Optional[int] = None
    latest_verification: Optional[TeacherVerificationResponse] = None
    documents: List[TeacherDocumentResponse] = []
    assigned_courses: List[TeacherAssignedCourseItem] = []


class TeacherPublicProfileResponse(BaseModel):
    user_id: int
    full_name: str
    username: Optional[str] = None
    avatar_url: Optional[str] = None
    professional_title: Optional[str] = None
    bio: Optional[str] = None
    institution: Optional[str] = None
    department: Optional[str] = None
    teaching_subjects: List[str] = []
    experience_years: int = 0
    qualifications: Optional[str] = None
    languages: List[str] = ["English"]
    is_verified_teacher: bool = False
    verification_status: str = "PENDING"
    public_cv_download_url: Optional[str] = None
    assigned_courses: List[TeacherAssignedCourseItem] = []


class TeacherVerificationDecisionRequest(BaseModel):
    reason: Optional[str] = Field(default=None, max_length=1000)
    admin_notes: Optional[str] = Field(default=None, max_length=1000)
