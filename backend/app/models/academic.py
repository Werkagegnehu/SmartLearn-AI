from sqlalchemy import Column, Integer, String, Text, Boolean, DateTime, ForeignKey, Float
from sqlalchemy.orm import relationship
from sqlalchemy.sql import func
from app.database.session import Base

class AcademicSemester(Base):
    __tablename__ = "academic_semesters"

    id = Column(Integer, primary_key=True, index=True)
    student_id = Column(Integer, ForeignKey("users.id"), nullable=False)
    semester_name = Column(String, nullable=False) # e.g., "Fall 2025"
    academic_year = Column(String, default="2025/2026")
    gpa = Column(Float, default=0.0)
    total_credits = Column(Float, default=0.0)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    courses = relationship("AcademicCourseGrade", back_populates="semester", cascade="all, delete-orphan")

class AcademicCourseGrade(Base):
    __tablename__ = "academic_course_grades"

    id = Column(Integer, primary_key=True, index=True)
    semester_id = Column(Integer, ForeignKey("academic_semesters.id"), nullable=False)
    course_code = Column(String, nullable=False)
    course_name = Column(String, nullable=False)
    credit_hours = Column(Float, default=3.0)
    letter_grade = Column(String, nullable=False) # A, A-, B+, B, B-, C+, C, D, F
    grade_point = Column(Float, default=4.0)

    semester = relationship("AcademicSemester", back_populates="courses")
