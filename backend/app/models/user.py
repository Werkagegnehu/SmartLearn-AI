from sqlalchemy import Column, Integer, String, Boolean, DateTime, Float, Text
from sqlalchemy.orm import relationship
from sqlalchemy.sql import func
from app.database.session import Base

class User(Base):
    __tablename__ = "users"

    id = Column(Integer, primary_key=True, index=True)
    email = Column(String, unique=True, index=True, nullable=False)
    hashed_password = Column(String, nullable=False)
    full_name = Column(String, nullable=False)
    role = Column(String, default="student", nullable=False) # student, teacher, admin
    is_active = Column(Boolean, default=True)
    is_verified = Column(Boolean, default=False)
    
    # Profile & Preferences
    avatar_url = Column(String, nullable=True)
    bio = Column(Text, nullable=True)
    phone = Column(String, nullable=True)
    preferred_language = Column(String, default="en", nullable=False) # en, am, om, ti
    
    # Advanced Academic Fields
    education_level = Column(String, nullable=True) # High School, University
    grade_or_year = Column(String, nullable=True)   # Grade 9, 10, 11, 12 OR Freshman, Sophomore, etc.
    department = Column(String, nullable=True)      # Natural Science, Computer Science, Engineering, etc.
    
    # Gamification & Analytics Tracking
    xp_points = Column(Integer, default=0, nullable=False)
    study_streak = Column(Integer, default=0, nullable=False)
    total_study_hours = Column(Float, default=0.0, nullable=False)
    last_active = Column(DateTime(timezone=True), nullable=True)

    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), onupdate=func.now())
