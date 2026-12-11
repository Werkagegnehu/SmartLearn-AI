from sqlalchemy import Column, Integer, String, Text, Boolean, DateTime, ForeignKey, Float
from sqlalchemy.sql import func
from app.database.session import Base


class User(Base):
    __tablename__ = "users"

    id = Column(Integer, primary_key=True, index=True)
    email = Column(String, unique=True, index=True, nullable=False)
    username = Column(String, unique=True, index=True, nullable=True)
    google_sub = Column(String, unique=True, index=True, nullable=True)
    auth_provider = Column(String, default="email", nullable=False)  # email, google, linked
    hashed_password = Column(String, nullable=False)
    full_name = Column(String, nullable=False)
    role = Column(String, default="student", nullable=False)  # student, teacher, admin
    is_active = Column(Boolean, default=True)
    is_verified = Column(Boolean, default=False)
    is_suspended = Column(Boolean, default=False, nullable=False)
    suspension_reason = Column(Text, nullable=True)
    deleted_at = Column(DateTime(timezone=True), nullable=True, index=True)
    verification_status = Column(String(24), default="APPROVED", nullable=False, index=True)  # PENDING, APPROVED, REJECTED
    email_verified_at = Column(DateTime(timezone=True), nullable=True)

    # Profile & Preferences
    avatar_url = Column(String, nullable=True)
    bio = Column(Text, nullable=True)
    phone = Column(String, nullable=True)
    preferred_language = Column(String, default="en", nullable=False)  # en, am, om, ti
    learning_goals = Column(Text, nullable=True)
    profile_visibility = Column(String, default="students_only", nullable=False)  # public, students_only, private
    theme_mode = Column(String, default="system", nullable=False)  # light, dark, system
    notify_study_reminders = Column(Boolean, default=True, nullable=False)
    notify_quiz_reminders = Column(Boolean, default=True, nullable=False)
    notify_learning_updates = Column(Boolean, default=True, nullable=False)
    allow_email_discovery = Column(Boolean, default=False, nullable=False)
    allow_phone_discovery = Column(Boolean, default=False, nullable=False)
    allow_message_requests = Column(Boolean, default=True, nullable=False)
    show_online_status = Column(Boolean, default=True, nullable=False)
    notify_messages = Column(Boolean, default=True, nullable=False)
    fcm_device_token = Column(String, nullable=True)
    token_version = Column(Integer, default=1, nullable=False)

    # Advanced Academic Fields
    institution = Column(String, nullable=True)      # School or University name
    education_level = Column(String, nullable=True)  # High School, University / College
    grade_or_year = Column(String, nullable=True)    # Grade 9-12 or Freshman, Year 2, etc.
    department = Column(String, nullable=True)       # Stream (Natural/Social) or Academic Department
    qualification = Column(String, nullable=True)    # For teachers: e.g. BEd, BSc, MSc, PhD

    # Gamification & Analytics Tracking
    xp_points = Column(Integer, default=0, nullable=False)
    study_streak = Column(Integer, default=0, nullable=False)
    total_study_hours = Column(Float, default=0.0, nullable=False)
    last_active = Column(DateTime(timezone=True), nullable=True)

    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), onupdate=func.now())
