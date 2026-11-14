from sqlalchemy import Column, Integer, String, Text, Boolean, DateTime, ForeignKey, Float
from sqlalchemy.orm import relationship
from sqlalchemy.sql import func
from app.database.session import Base

class Institution(Base):
    __tablename__ = "institutions"

    id = Column(Integer, primary_key=True, index=True)
    name = Column(String, unique=True, nullable=False) # e.g. "Ministry of Education (Ethiopia)", "Addis Ababa University"
    code = Column(String, index=True, nullable=False) # "MOE", "AAU", "ASTU", "HU", "BDU"
    institution_type = Column(String, default="National") # Ministry, Public University, High School, College
    city = Column(String, default="Addis Ababa")
    country = Column(String, default="Ethiopia")
    website = Column(String, nullable=True)
    is_verified = Column(Boolean, default=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    curriculum_versions = relationship("CurriculumVersion", back_populates="institution", cascade="all, delete-orphan")
    university_programs = relationship("UniversityProgram", back_populates="institution", cascade="all, delete-orphan")

class CurriculumVersion(Base):
    __tablename__ = "curriculum_versions"

    id = Column(Integer, primary_key=True, index=True)
    institution_id = Column(Integer, ForeignKey("institutions.id"), nullable=False)
    version_code = Column(String, index=True, nullable=False) # "MOE-2023-NEW", "AAU-HARMONIZED-2022"
    title = Column(String, nullable=False) # "New Ethiopian National Secondary Curriculum (2023 Revision)"
    education_level = Column(String, nullable=False) # "Secondary (9-10)", "Preparatory (11-12)", "Higher Education"
    effective_year = Column(String, default="2023/2024")
    status = Column(String, default="Active") # Active, Archived, Draft
    description = Column(Text, nullable=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    institution = relationship("Institution", back_populates="curriculum_versions")
    subjects = relationship("CurriculumSubject", back_populates="curriculum_version", cascade="all, delete-orphan")

class CurriculumSubject(Base):
    __tablename__ = "curriculum_subjects"

    id = Column(Integer, primary_key=True, index=True)
    curriculum_version_id = Column(Integer, ForeignKey("curriculum_versions.id"), nullable=False)
    name = Column(String, nullable=False) # "Mathematics", "Physics", "Chemistry", "Biology", "English", "ICT"
    code = Column(String, index=True, nullable=False) # "MATH-G12", "PHYS-G11-NAT"
    grade_level = Column(String, nullable=False) # "Grade 9", "Grade 10", "Grade 11", "Grade 12", "University"
    stream = Column(String, default="General") # "General", "Natural Science", "Social Science", "STEM"
    description = Column(Text, nullable=True)
    learning_objectives = Column(Text, nullable=True)
    icon = Column(String, nullable=True)
    color_hex = Column(String, default="#4338CA")
    order_index = Column(Integer, default=1)
    is_official = Column(Boolean, default=True)
    verification_status = Column(String, default="Verified MoE") # "Verified MoE", "University Senate Approved", "Sample"
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    curriculum_version = relationship("CurriculumVersion", back_populates="subjects")
    units = relationship("CurriculumUnit", back_populates="subject", cascade="all, delete-orphan", order_by="CurriculumUnit.unit_number")
    resources = relationship("CurriculumResource", back_populates="subject", cascade="all, delete-orphan")

class CurriculumUnit(Base):
    __tablename__ = "curriculum_units"

    id = Column(Integer, primary_key=True, index=True)
    subject_id = Column(Integer, ForeignKey("curriculum_subjects.id"), nullable=False)
    unit_number = Column(Integer, nullable=False)
    title = Column(String, nullable=False) # "Unit 1: Electromagnetism and Electronics"
    description = Column(Text, nullable=True)
    competencies = Column(Text, nullable=True) # Key learning outcomes and competencies
    estimated_periods = Column(Integer, default=14)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    subject = relationship("CurriculumSubject", back_populates="units")
    lessons = relationship("CurriculumLesson", back_populates="unit", cascade="all, delete-orphan", order_by="CurriculumLesson.lesson_number")

class CurriculumLesson(Base):
    __tablename__ = "curriculum_lessons"

    id = Column(Integer, primary_key=True, index=True)
    unit_id = Column(Integer, ForeignKey("curriculum_units.id"), nullable=False)
    lesson_number = Column(Integer, nullable=False)
    title = Column(String, nullable=False) # "1.1 Magnetic Field and Magnetic Flux"
    content_summary = Column(Text, nullable=True)
    key_concepts = Column(Text, nullable=True) # Important definitions and formulas
    learning_outcomes = Column(Text, nullable=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    unit = relationship("CurriculumUnit", back_populates="lessons")

class UniversityProgram(Base):
    __tablename__ = "university_programs"

    id = Column(Integer, primary_key=True, index=True)
    institution_id = Column(Integer, ForeignKey("institutions.id"), nullable=False)
    faculty_or_college = Column(String, nullable=False) # e.g. "College of Natural and Computational Sciences", "AAiT"
    department = Column(String, nullable=False) # "Computer Science", "Software Engineering", "Medicine", "Electrical Eng."
    degree_type = Column(String, default="BSc") # "BSc", "BEd", "BA", "MD", "LLB", "MSc"
    duration_years = Column(Integer, default=4)
    total_credit_hours = Column(Float, default=138.0)
    description = Column(Text, nullable=True)
    is_verified = Column(Boolean, default=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    institution = relationship("Institution", back_populates="university_programs")
    courses = relationship("UniversityCourse", back_populates="program", cascade="all, delete-orphan")

class UniversityCourse(Base):
    __tablename__ = "university_courses"

    id = Column(Integer, primary_key=True, index=True)
    program_id = Column(Integer, ForeignKey("university_programs.id"), nullable=False)
    course_code = Column(String, index=True, nullable=False) # "CoSc2011", "SEng3022", "Econ1011"
    course_title = Column(String, nullable=False) # "Data Structures and Algorithms", "Object-Oriented Design"
    credit_hours = Column(Float, default=3.0)
    lecture_hours = Column(Integer, default=3)
    lab_hours = Column(Integer, default=2)
    year_level = Column(Integer, default=1) # 1 (Freshman), 2 (Sophomore), 3 (Junior), 4 (Senior), 5 (Fifth Year)
    semester = Column(Integer, default=1) # 1 or 2
    prerequisites = Column(String, nullable=True) # "CoSc1012: Fundamentals of Programming II"
    course_description = Column(Text, nullable=True)
    syllabus = Column(Text, nullable=True)
    learning_outcomes = Column(Text, nullable=True)
    is_common_course = Column(Boolean, default=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    program = relationship("UniversityProgram", back_populates="courses")
    resources = relationship("CurriculumResource", back_populates="university_course", cascade="all, delete-orphan")

class CurriculumResource(Base):
    __tablename__ = "curriculum_resources"

    id = Column(Integer, primary_key=True, index=True)
    subject_id = Column(Integer, ForeignKey("curriculum_subjects.id"), nullable=True)
    university_course_id = Column(Integer, ForeignKey("university_courses.id"), nullable=True)
    unit_id = Column(Integer, ForeignKey("curriculum_units.id"), nullable=True)
    title = Column(String, nullable=False)
    author = Column(String, default="Ethiopian Ministry of Education / Faculty", nullable=False)
    resource_type = Column(String, default="Textbook") # Textbook, Past Exam, Video Lecture, Lecture Notes, Lab Manual
    resource_url = Column(String, nullable=False)
    file_path = Column(String, nullable=True)
    file_size_mb = Column(Float, default=2.5)
    thumbnail_url = Column(String, nullable=True)
    language = Column(String, default="en") # en, am, om, ti
    publication_year = Column(Integer, default=2024)
    license = Column(String, default="Official MoE Open Access / Educational Fair Use")
    verification_status = Column(String, default="Verified Official") # Verified Official, Academic Approved, Verified Video, Sample
    quality_rating = Column(Float, default=4.9)
    download_count = Column(Integer, default=120)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    subject = relationship("CurriculumSubject", back_populates="resources")
    university_course = relationship("UniversityCourse", back_populates="resources")
