from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session
from typing import List
from app.database.session import get_db
from app.models.user import User
from app.models.academic import AcademicSemester, AcademicCourseGrade
from app.schemas.academic import SemesterCreate, SemesterResponse, WhatIfGpaRequest, WhatIfGpaResponse
from app.api.deps import get_current_user

router = APIRouter()

GRADE_POINTS = {
    "A+": 4.0, "A": 4.0, "A-": 3.75,
    "B+": 3.5, "B": 3.0, "B-": 2.75,
    "C+": 2.5, "C": 2.0, "C-": 1.75,
    "D": 1.0, "F": 0.0
}

@router.get("/semesters", response_model=List[SemesterResponse])
def get_semesters(db: Session = Depends(get_db), current_user: User = Depends(get_current_user)):
    semesters = db.query(AcademicSemester).filter(AcademicSemester.student_id == current_user.id).all()
    return semesters

@router.post("/semesters", response_model=SemesterResponse, status_code=status.HTTP_201_CREATED)
def create_semester(
    sem_in: SemesterCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    total_credits = 0.0
    total_grade_points = 0.0

    semester = AcademicSemester(
        student_id=current_user.id,
        semester_name=sem_in.semester_name,
        academic_year=sem_in.academic_year
    )
    db.add(semester)
    db.flush()

    for c_in in sem_in.courses:
        gp = GRADE_POINTS.get(c_in.letter_grade.upper(), 4.0)
        course_grade = AcademicCourseGrade(
            semester_id=semester.id,
            course_code=c_in.course_code,
            course_name=c_in.course_name,
            credit_hours=c_in.credit_hours,
            letter_grade=c_in.letter_grade.upper(),
            grade_point=gp
        )
        db.add(course_grade)
        total_credits += c_in.credit_hours
        total_grade_points += (gp * c_in.credit_hours)

    semester.total_credits = total_credits
    semester.gpa = round(total_grade_points / max(total_credits, 1.0), 2)

    db.commit()
    db.refresh(semester)
    return semester

@router.post("/what-if", response_model=WhatIfGpaResponse)
def calculate_what_if_gpa(req: WhatIfGpaRequest):
    # What-If CGPA formula:
    # Target Total Points = target_cgpa * (completed_credits + remaining_credits)
    # Current Points = current_cgpa * completed_credits
    # Required Points = Target Total Points - Current Points
    # Required GPA = Required Points / remaining_credits

    total_credits = req.completed_credits + req.remaining_credits
    if total_credits <= 0 or req.remaining_credits <= 0:
        raise HTTPException(status_code=400, detail="Remaining credits must be greater than 0")

    target_total_points = req.target_cgpa * total_credits
    current_points = req.current_cgpa * req.completed_credits
    required_points = target_total_points - current_points
    required_gpa = round(required_points / req.remaining_credits, 2)

    is_achievable = 0.0 <= required_gpa <= 4.0

    if required_gpa < 0:
        explanation = f"You have already exceeded your target CGPA of {req.target_cgpa}!"
        required_gpa = 0.0
        is_achievable = True
    elif is_achievable:
        explanation = f"To reach a target CGPA of {req.target_cgpa}, you need to maintain an average GPA of {required_gpa} across your remaining {req.remaining_credits} credits."
    else:
        explanation = f"Target CGPA of {req.target_cgpa} requires an unachievable GPA of {required_gpa} (> 4.0) over remaining {req.remaining_credits} credits."

    return WhatIfGpaResponse(
        target_cgpa=req.target_cgpa,
        required_gpa=required_gpa,
        is_achievable=is_achievable,
        explanation=explanation
    )
