from pydantic import BaseModel, ConfigDict
from typing import List, Optional

class CourseGradeBase(BaseModel):
    course_code: str
    course_name: str
    credit_hours: float = 3.0
    letter_grade: str = "A"

class CourseGradeCreate(CourseGradeBase):
    pass

class CourseGradeResponse(CourseGradeBase):
    id: int
    semester_id: int
    grade_point: float
    model_config = ConfigDict(from_attributes=True)

class SemesterCreate(BaseModel):
    semester_name: str
    academic_year: str = "2025/2026"
    courses: List[CourseGradeCreate]

class SemesterResponse(BaseModel):
    id: int
    student_id: int
    semester_name: str
    academic_year: str
    gpa: float
    total_credits: float
    courses: List[CourseGradeResponse] = []
    model_config = ConfigDict(from_attributes=True)

class WhatIfGpaRequest(BaseModel):
    current_cgpa: float
    completed_credits: float
    target_cgpa: float
    remaining_credits: float

class WhatIfGpaResponse(BaseModel):
    target_cgpa: float
    required_gpa: float
    is_achievable: bool
    explanation: str
