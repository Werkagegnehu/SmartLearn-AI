"""
Academic Calculator & Grading Pydantic schemas.
Replaces the old WhatIfGpa schemas; legacy /semesters schemas preserved for backward compatibility.
"""
from __future__ import annotations

from decimal import Decimal
from typing import Any, Dict, List, Optional

from pydantic import BaseModel, Field, field_validator


# ---------------------------------------------------------------------------
# Legacy semester GPA schemas (kept for backward-compat — existing tests pass)
# ---------------------------------------------------------------------------

class CourseGradeCreate(BaseModel):
    course_code: str
    course_name: str
    credit_hours: float = Field(..., gt=0)
    letter_grade: str
    numeric_score: Optional[float] = None
    grade_status: str = "completed"
    is_repeat: bool = False

class CourseGradeResponse(BaseModel):
    id: int
    course_code: str
    course_name: str
    credit_hours: float
    letter_grade: str
    grade_point: Optional[float]
    numeric_score: Optional[float] = None
    grade_status: str = "completed"
    counts_in_gpa: bool = True
    is_repeat: bool = False
    model_config = {"from_attributes": True}

class SemesterCreate(BaseModel):
    semester_name: str
    academic_year: str
    courses: List[CourseGradeCreate]
    institution_id: Optional[int] = None
    faculty_id: Optional[int] = None
    department_id: Optional[int] = None

class SemesterResponse(BaseModel):
    id: int
    semester_name: str
    academic_year: str
    gpa: Optional[float]
    total_credits: float
    courses: List[CourseGradeResponse] = []
    model_config = {"from_attributes": True}


# ---------------------------------------------------------------------------
# Subject assessment schemas (school: Grade 9–12)
# ---------------------------------------------------------------------------

class AssessmentItemIn(BaseModel):
    name: str
    assessment_type: str = "test"
    max_marks: float = Field(..., gt=0)
    obtained_marks: Optional[float] = None  # None = not yet completed
    weight: float = Field(..., ge=0, le=100)
    is_completed: bool = True
    notes: str = ""

class SubjectAssessmentRequest(BaseModel):
    subject_name: str
    grade_level: str              # "Grade 9", "Grade 10", "Grade 11", "Grade 12"
    stream: Optional[str] = None  # "Natural Science" | "Social Science" | None
    academic_year: str = "2025/2026"
    term: str = "Semester I"
    assessments: List[AssessmentItemIn]
    target_percentage: Optional[float] = Field(None, ge=0, le=100)
    passing_percentage: float = 50.0
    curriculum_subject_id: Optional[int] = None
    grade_id: Optional[int] = None
    stream_id: Optional[int] = None
    record_id: Optional[int] = None
    save_record: bool = False

class SubjectAssessmentResponse(BaseModel):
    subject_name: str
    grade_level: str
    stream: Optional[str]
    weighted_percentage: float
    completed_weight: float
    remaining_weight: float
    total_obtained_marks: float
    total_max_marks: float
    is_final: bool
    final_percentage: Optional[float]
    is_passing: Optional[bool]
    passing_percentage: float
    target_result: Optional[Dict[str, Any]] = None
    assessment_detail: List[Dict[str, Any]]
    saved_record_id: Optional[int] = None
    disclaimer: str = "Personal academic calculation — not an official transcript."

class SaveSubjectResultRequest(SubjectAssessmentRequest):
    record_id: Optional[int] = None   # if provided, attach to existing record
    academic_year: str = "2025/2026"
    term: str = "Semester I"


# ---------------------------------------------------------------------------
# Subject target planner schemas
# ---------------------------------------------------------------------------

class SubjectTargetRequest(BaseModel):
    subject_name: str
    earned_weighted_pct: float = Field(..., ge=0)
    completed_weight: float = Field(..., ge=0, le=100)
    remaining_weight: float = Field(..., ge=0, le=100)
    target_percentage: float = Field(..., ge=0, le=100)

class SubjectTargetResponse(BaseModel):
    required_average_remaining: Optional[float]
    max_possible_final: float
    feasibility_status: str
    status_message: str
    disclaimer: str = "Personal academic calculation — not an official transcript."


# ---------------------------------------------------------------------------
# University GPA schemas
# ---------------------------------------------------------------------------

class UniversityCourseIn(BaseModel):
    code: str
    title: str
    credit_hours: float = Field(..., gt=0)
    letter_grade: str
    grade_point: Optional[float] = None
    grade_status: str = "completed"
    is_planned: bool = False

class SemesterGpaRequest(BaseModel):
    semester_name: str
    academic_year: str
    courses: List[UniversityCourseIn]
    institution_id: Optional[int] = None
    faculty_id: Optional[int] = None
    department_id: Optional[int] = None
    academic_year_id: Optional[int] = None
    semester_id: Optional[int] = None
    grading_scale_id: Optional[int] = None
    save_record: bool = False

class SemesterGpaResponse(BaseModel):
    semester_name: str
    academic_year: str
    attempted_credits: float
    gpa_credits: float
    earned_credits: float
    total_grade_points: float
    semester_gpa: float
    course_details: List[Dict[str, Any]]
    saved_record_id: Optional[int] = None
    disclaimer: str = "Personal academic calculation — not an official transcript."

class CgpaRequest(BaseModel):
    semester_results: List[Dict[str, Any]]  # each: {gpa_credits, total_grade_points, semester_name, academic_year, semester_gpa}

class CgpaResponse(BaseModel):
    cumulative_gpa: float
    total_gpa_credits: float
    total_grade_points: float
    disclaimer: str = "Personal academic calculation — not an official transcript."


# ---------------------------------------------------------------------------
# GPA target planner schemas
# ---------------------------------------------------------------------------

class GpaTargetRequest(BaseModel):
    current_earned_gpa_credits: float = Field(..., ge=0)
    current_grade_points: float = Field(..., ge=0)
    future_credits: float = Field(..., gt=0)
    target_cgpa: float = Field(..., ge=0)
    max_grade_point: float = 4.0
    grading_scale_id: Optional[int] = None

class GpaTargetResponse(BaseModel):
    required_future_gpa: Optional[float]
    required_future_grade_points: float
    current_cgpa: float
    max_possible_cgpa: float
    feasibility_status: str
    status_message: str
    disclaimer: str = "Personal academic calculation — not an official transcript."


# ---------------------------------------------------------------------------
# Academic records schemas
# ---------------------------------------------------------------------------

class AcademicRecordSummary(BaseModel):
    id: int
    level_type: str
    title: str
    academic_year_label: str
    term_or_semester_label: str
    status: str
    record_source: str
    is_official: bool
    created_at: Optional[str]
    updated_at: Optional[str]
    subject_count: int = 0
    semester_count: int = 0
    model_config = {"from_attributes": True}

class AcademicRecordArchiveRequest(BaseModel):
    confirm: bool = True


# ---------------------------------------------------------------------------
# Grading scale & boundary schemas (Admin)
# ---------------------------------------------------------------------------

class GradeBoundaryIn(BaseModel):
    letter_grade: str
    min_percentage: Optional[float] = None
    max_percentage: Optional[float] = None
    grade_point: Optional[float] = None
    is_passing: bool = True
    counts_in_gpa: bool = True
    counts_earned_credits: bool = True
    grade_status: str = "completed"
    description: str = ""
    display_order: int = 1

class GradingScaleCreate(BaseModel):
    code: str
    name: str
    education_level_scope: str = "university"
    institution_id: Optional[int] = None
    max_grade_point: float = 4.0
    passing_percentage: float = 50.0
    rounding_decimals: int = 2
    rounding_mode: str = "HALF_UP"
    repeat_policy: str = "latest_counts"
    exclude_withdrawn: bool = True
    exclude_pass_fail_from_gpa: bool = True
    exclude_incomplete: bool = True
    description: Optional[str] = None
    is_default: bool = False
    boundaries: List[GradeBoundaryIn] = []

class GradingScaleResponse(BaseModel):
    id: int
    code: str
    name: str
    education_level_scope: str
    institution_id: Optional[int]
    max_grade_point: float
    passing_percentage: float
    rounding_decimals: int
    rounding_mode: str
    repeat_policy: str
    exclude_withdrawn: bool
    exclude_pass_fail_from_gpa: bool
    exclude_incomplete: bool
    description: Optional[str]
    is_default: bool
    is_published: bool
    is_archived: bool
    boundaries: List[Dict[str, Any]] = []
    model_config = {"from_attributes": True}


class AssessmentPolicyResponse(BaseModel):
    id: int
    code: str
    name: str
    passing_percentage: float
    assessment_types_json: Optional[str]
    default_weights_json: Optional[str]
    description: Optional[str]
    is_default: bool
    is_published: bool
    is_archived: bool
    model_config = {"from_attributes": True}


# ---------------------------------------------------------------------------
# Hierarchy schemas (for Flutter pickers)
# ---------------------------------------------------------------------------

class EducationLevelItem(BaseModel):
    id: int
    slug: str
    name: str
    short_name: str
    subtitle: str
    description: Optional[str]
    display_order: int
    model_config = {"from_attributes": True}

class GradeItem(BaseModel):
    id: int
    name: str
    level_number: int
    education_level_id: Optional[int]
    model_config = {"from_attributes": True}

class StreamItem(BaseModel):
    id: int
    slug: str
    name: str
    education_level_id: Optional[int]
    model_config = {"from_attributes": True}

class SubjectItem(BaseModel):
    id: int
    name: str
    code: str
    grade_level: str
    stream: str
    description: Optional[str]
    icon: Optional[str]
    color_hex: str
    is_common: bool
    curriculum_subject_id: Optional[int] = None

class InstitutionItem(BaseModel):
    id: int
    name: str
    code: str
    institution_type: str
    city: str
    country: str
    model_config = {"from_attributes": True}

class FacultyItem(BaseModel):
    id: int
    name: str
    institution_id: int
    model_config = {"from_attributes": True}

class DepartmentItem(BaseModel):
    id: int
    name: str
    faculty_id: int
    model_config = {"from_attributes": True}

class AcademicYearItem(BaseModel):
    id: int
    name: str
    year_number: int
    department_id: int
    model_config = {"from_attributes": True}

class SemesterItem(BaseModel):
    id: int
    name: str
    semester_number: int
    academic_year_id: int
    model_config = {"from_attributes": True}

class LibraryCourseItem(BaseModel):
    id: int
    code: str
    title: str
    credit_hours: float
    semester_id: int
    model_config = {"from_attributes": True}
