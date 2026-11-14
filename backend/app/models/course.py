from sqlalchemy import Column, Integer, String, Text, Boolean, DateTime, ForeignKey, Float
from sqlalchemy.orm import relationship
from sqlalchemy.sql import func
from app.database.session import Base

class CourseCategory(Base):
    __tablename__ = "course_categories"

    id = Column(Integer, primary_key=True, index=True)
    name = Column(String, unique=True, nullable=False)
    description = Column(Text, nullable=True)
    icon = Column(String, nullable=True)

    courses = relationship("Course", back_populates="category")

class Course(Base):
    __tablename__ = "courses"

    id = Column(Integer, primary_key=True, index=True)
    title = Column(String, nullable=False)
    description = Column(Text, nullable=False)
    category_id = Column(Integer, ForeignKey("course_categories.id"), nullable=True)
    teacher_id = Column(Integer, ForeignKey("users.id"), nullable=False)
    level = Column(String, default="Beginner") # Beginner, Intermediate, Advanced
    is_published = Column(Boolean, default=True)
    thumbnail_url = Column(String, nullable=True)
    rating = Column(Float, default=4.8)
    enrollment_count = Column(Integer, default=0)
    estimated_hours = Column(Float, default=10.0)
    prerequisites = Column(Text, nullable=True)
    tags = Column(String, nullable=True) # comma-separated
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    category = relationship("CourseCategory", back_populates="courses")
    teacher = relationship("User")
    modules = relationship("Module", back_populates="course", cascade="all, delete-orphan", order_by="Module.order")
    enrollments = relationship("Enrollment", back_populates="course", cascade="all, delete-orphan")

class Module(Base):
    __tablename__ = "modules"

    id = Column(Integer, primary_key=True, index=True)
    course_id = Column(Integer, ForeignKey("courses.id"), nullable=False)
    title = Column(String, nullable=False)
    description = Column(Text, nullable=True)
    order = Column(Integer, default=1)

    course = relationship("Course", back_populates="modules")
    lessons = relationship("Lesson", back_populates="module", cascade="all, delete-orphan", order_by="Lesson.order")

class Lesson(Base):
    __tablename__ = "lessons"

    id = Column(Integer, primary_key=True, index=True)
    module_id = Column(Integer, ForeignKey("modules.id"), nullable=False)
    title = Column(String, nullable=False)
    content = Column(Text, nullable=True)
    youtube_url = Column(String, nullable=True)
    youtube_video_id = Column(String, nullable=True)
    duration_minutes = Column(Integer, default=10)
    order = Column(Integer, default=1)
    is_preview = Column(Boolean, default=False)
    notes = Column(Text, nullable=True)

    module = relationship("Module", back_populates="lessons")
    progress_records = relationship("LessonProgress", back_populates="lesson", cascade="all, delete-orphan")

class Enrollment(Base):
    __tablename__ = "enrollments"

    id = Column(Integer, primary_key=True, index=True)
    student_id = Column(Integer, ForeignKey("users.id"), nullable=False)
    course_id = Column(Integer, ForeignKey("courses.id"), nullable=False)
    enrolled_at = Column(DateTime(timezone=True), server_default=func.now())
    is_completed = Column(Boolean, default=False)
    progress_percentage = Column(Float, default=0.0)

    course = relationship("Course", back_populates="enrollments")
    student = relationship("User")

class LessonProgress(Base):
    __tablename__ = "lesson_progress"

    id = Column(Integer, primary_key=True, index=True)
    student_id = Column(Integer, ForeignKey("users.id"), nullable=False)
    lesson_id = Column(Integer, ForeignKey("lessons.id"), nullable=False)
    is_completed = Column(Boolean, default=False)
    watched_seconds = Column(Integer, default=0)
    completed_at = Column(DateTime(timezone=True), nullable=True)

    lesson = relationship("Lesson", back_populates="progress_records")
    student = relationship("User")
