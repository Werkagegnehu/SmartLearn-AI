"""
Academic Calculator & Grading FastAPI endpoints.
Replaces the old What-If endpoint cleanly.
Fully authenticated; server-authoritative Decimal calculations.
"""
from __future__ import annotations

import json
from datetime import datetime, timezone
from decimal import Decimal
from typing import List, Optional

from fastapi import APIRouter, Depends, HTTPException, Query, Response, status
from sqlalchemy.orm import Session

from app.api.deps import get_current_active_admin, get_current_user
from app.database.session import get_db
from app.models.academic import (
    AcademicCourseGrade,
    AcademicSemester,
    AcademicTarget,
    Assessment,
    AssessmentPolicy,
    AssessmentScore,
    CalculationHistory,
    CourseResult,
    GradeBoundary,
    GradingScale,
    SemesterResult,
    StudentAcademicRecord,
    SubjectResult,
)
from app.models.curriculum import CurriculumSubject
from app.models.library import (
    AcademicYear,
    Department,
    EducationLevel,
    Faculty,
    Grade,
    LibraryCourse as _LibCourse,
    Semester,
    Stream,
    Subject,
)
from app.models.curriculum import Institution
from app.models.user import User
from app.schemas.academic import (
    AcademicRecordArchiveRequest,
    AcademicRecordSummary,
    AcademicYearItem,
    AssessmentItemIn,
    AssessmentPolicyResponse,
    CgpaRequest,
    CgpaResponse,
    CourseGradeCreate,
    CourseGradeResponse,
    DepartmentItem,
    EducationLevelItem,
    FacultyItem,
    GpaTargetRequest,
    GpaTargetResponse,
    GradeItem,
    GradingScaleCreate,
    GradingScaleResponse,
    InstitutionItem,
    LibraryCourseItem,
    SemesterCreate,
    SemesterGpaRequest,
    SemesterGpaResponse,
    SemesterItem,
    SemesterResponse,
    StreamItem,
    SubjectAssessmentRequest,
    SubjectAssessmentResponse,
    SubjectItem,
    SubjectTargetRequest,
    SubjectTargetResponse,
)
from app.services.academic_calculator import (
    AssessmentItem,
    CalcError,
    CourseEntry,
    DISCLAIMER,
    LEGACY_GRADE_POINTS,
    _resolve_grade_point,
    calculate_cgpa,
    calculate_gpa_target,
    calculate_semester_gpa,
    calculate_subject_result,
    calculate_subject_target,
    build_pdf_bytes,
)

router = APIRouter()


def _utc_now() -> datetime:
    return datetime.now(timezone.utc)


# ---------------------------------------------------------------------------
# Hierarchy endpoints (read-only — for Flutter pickers)
# ---------------------------------------------------------------------------

@router.get("/hierarchy/levels", response_model=List[EducationLevelItem])
def list_education_levels(db: Session = Depends(get_db), _: User = Depends(get_current_user)):
    return db.query(EducationLevel).filter(EducationLevel.is_active == True).order_by(EducationLevel.display_order).all()


@router.get("/hierarchy/grades", response_model=List[GradeItem])
def list_grades(
    education_level_id: Optional[int] = Query(None),
    db: Session = Depends(get_db),
    _: User = Depends(get_current_user),
):
    q = db.query(Grade)
    if education_level_id:
        q = q.filter(Grade.education_level_id == education_level_id)
    rows = q.order_by(Grade.grade_number, Grade.display_order).all()
    return [
        GradeItem(
            id=g.id,
            name=g.name,
            level_number=g.grade_number,
            education_level_id=g.education_level_id,
        )
        for g in rows
    ]


@router.get("/hierarchy/streams", response_model=List[StreamItem])
def list_streams(
    education_level_id: Optional[int] = Query(None),
    db: Session = Depends(get_db),
    _: User = Depends(get_current_user),
):
    q = db.query(Stream)
    if education_level_id:
        q = q.filter(Stream.education_level_id == education_level_id)
    return q.order_by(Stream.display_order).all()


@router.get("/hierarchy/subjects", response_model=List[SubjectItem])
def list_subjects_for_grade(
    grade_id: int = Query(...),
    stream_id: Optional[int] = Query(None),
    db: Session = Depends(get_db),
    _: User = Depends(get_current_user),
):
    grade = db.query(Grade).filter(Grade.id == grade_id).first()
    if not grade:
        raise HTTPException(status_code=404, detail="Grade not found")
    grade_label = grade.name  # e.g. "Grade 9"

    q = (
        db.query(CurriculumSubject)
        .filter(
            CurriculumSubject.grade_id == grade_id,
            CurriculumSubject.is_published == True,
            CurriculumSubject.is_archived == False,
        )
    )
    if stream_id:
        stream = db.query(Stream).filter(Stream.id == stream_id).first()
        stream_label = stream.name if stream else None
        if stream_label:
            q = q.filter(
                (CurriculumSubject.stream_id == stream_id) |
                ((CurriculumSubject.stream_id == None) & (CurriculumSubject.is_common == True))
            )
    else:
        q = q.filter(CurriculumSubject.stream_id == None)

    subjects = q.order_by(CurriculumSubject.order_index, CurriculumSubject.name).all()
    return [
        SubjectItem(
            id=s.id,
            name=s.name,
            code=s.code,
            grade_level=s.grade_level,
            stream=s.stream,
            description=s.description,
            icon=s.icon,
            color_hex=s.color_hex,
            is_common=s.is_common,
            curriculum_subject_id=s.id,
        )
        for s in subjects
    ]


@router.get("/hierarchy/institutions", response_model=List[InstitutionItem])
def list_institutions(db: Session = Depends(get_db), _: User = Depends(get_current_user)):
    return db.query(Institution).filter(Institution.is_verified == True).order_by(Institution.name).all()


@router.get("/hierarchy/faculties", response_model=List[FacultyItem])
def list_faculties(
    institution_id: int = Query(...),
    db: Session = Depends(get_db),
    _: User = Depends(get_current_user),
):
    return db.query(Faculty).filter(Faculty.institution_id == institution_id).order_by(Faculty.name).all()


@router.get("/hierarchy/departments", response_model=List[DepartmentItem])
def list_departments(
    faculty_id: int = Query(...),
    db: Session = Depends(get_db),
    _: User = Depends(get_current_user),
):
    return db.query(Department).filter(Department.faculty_id == faculty_id).order_by(Department.name).all()


@router.get("/hierarchy/academic-years", response_model=List[AcademicYearItem])
def list_academic_years(
    department_id: int = Query(...),
    db: Session = Depends(get_db),
    _: User = Depends(get_current_user),
):
    return db.query(AcademicYear).filter(AcademicYear.department_id == department_id).order_by(AcademicYear.year_number).all()


@router.get("/hierarchy/semesters", response_model=List[SemesterItem])
def list_semesters(
    academic_year_id: int = Query(...),
    db: Session = Depends(get_db),
    _: User = Depends(get_current_user),
):
    return db.query(Semester).filter(Semester.academic_year_id == academic_year_id).order_by(Semester.semester_number).all()


@router.get("/hierarchy/courses", response_model=List[LibraryCourseItem])
def list_library_courses(
    semester_id: int = Query(...),
    db: Session = Depends(get_db),
    _: User = Depends(get_current_user),
):
    rows = db.query(_LibCourse).filter(_LibCourse.semester_id == semester_id).order_by(_LibCourse.code).all()
    return [
        LibraryCourseItem(
            id=r.id,
            code=r.code,
            title=r.title,
            credit_hours=float(r.credit_hours or 3.0),
            semester_id=r.semester_id,
        )
        for r in rows
    ]


# ---------------------------------------------------------------------------
# Assessment policy (read — for Flutter dropdowns)
# ---------------------------------------------------------------------------

@router.get("/policies", response_model=List[AssessmentPolicyResponse])
def list_assessment_policies(db: Session = Depends(get_db), _: User = Depends(get_current_user)):
    return db.query(AssessmentPolicy).filter(AssessmentPolicy.is_published == True, AssessmentPolicy.is_archived == False).all()


@router.get("/grading-scales", response_model=List[GradingScaleResponse])
def list_grading_scales(
    institution_id: Optional[int] = Query(None),
    scope: Optional[str] = Query(None),
    db: Session = Depends(get_db),
    _: User = Depends(get_current_user),
):
    q = db.query(GradingScale).filter(GradingScale.is_published == True, GradingScale.is_archived == False)
    if institution_id:
        q = q.filter((GradingScale.institution_id == institution_id) | (GradingScale.institution_id == None))
    if scope:
        q = q.filter(GradingScale.education_level_scope == scope)
    scales = q.order_by(GradingScale.is_default.desc(), GradingScale.name).all()
    result = []
    for s in scales:
        bds = [{
            "letter_grade": b.letter_grade,
            "min_percentage": float(b.min_percentage) if b.min_percentage is not None else None,
            "max_percentage": float(b.max_percentage) if b.max_percentage is not None else None,
            "grade_point": float(b.grade_point) if b.grade_point is not None else None,
            "is_passing": b.is_passing,
            "counts_in_gpa": b.counts_in_gpa,
            "counts_earned_credits": b.counts_earned_credits,
            "grade_status": b.grade_status,
            "description": b.description,
            "display_order": b.display_order,
        } for b in sorted(s.boundaries, key=lambda x: x.display_order)]
        result.append(GradingScaleResponse(
            id=s.id,
            code=s.code,
            name=s.name,
            education_level_scope=s.education_level_scope,
            institution_id=s.institution_id,
            max_grade_point=float(s.max_grade_point),
            passing_percentage=float(s.passing_percentage),
            rounding_decimals=s.rounding_decimals,
            rounding_mode=s.rounding_mode,
            repeat_policy=s.repeat_policy,
            exclude_withdrawn=s.exclude_withdrawn,
            exclude_pass_fail_from_gpa=s.exclude_pass_fail_from_gpa,
            exclude_incomplete=s.exclude_incomplete,
            description=s.description,
            is_default=s.is_default,
            is_published=s.is_published,
            is_archived=s.is_archived,
            boundaries=bds,
        ))
    return result


# ---------------------------------------------------------------------------
# School subject assessment calculator
# ---------------------------------------------------------------------------

@router.post("/school/calculate", response_model=SubjectAssessmentResponse)
def calculate_school_subject(req: SubjectAssessmentRequest, current_user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    try:
        items = [
            AssessmentItem(
                name=a.name,
                assessment_type=a.assessment_type,
                max_marks=a.max_marks,
                obtained_marks=a.obtained_marks if a.is_completed else None,
                weight=a.weight,
                is_completed=a.is_completed,
                notes=a.notes,
            )
            for a in req.assessments
        ]
        result = calculate_subject_result(items, passing_percentage=Decimal(str(req.passing_percentage)))
        target_result = None
        if req.target_percentage is not None:
            target_result = calculate_subject_target(
                earned_weighted_pct=result["weighted_percentage"],
                completed_weight=result["completed_weight"],
                remaining_weight=result["remaining_weight"],
                target_percentage=req.target_percentage,
            )

        saved_record_id: Optional[int] = None
        if req.save_record:
            level_slug = "high_school" if req.grade_level in ("Grade 9", "Grade 10") else "preparatory"
            rec = StudentAcademicRecord(
                user_id=current_user.id,
                level_type=level_slug,
                grade_id=req.grade_id,
                stream_id=req.stream_id,
                title=f"{req.subject_name} ({req.grade_level})",
                academic_year_label=req.academic_year,
                term_or_semester_label=req.term,
                status="finalized" if result["is_final"] else "draft",
                record_source="student_personal",
                is_official=False,
                entered_by_id=current_user.id,
                summary_json=json.dumps({"weighted_percentage": result["weighted_percentage"]}),
            )
            db.add(rec)
            db.flush()
            subj_res = SubjectResult(
                record_id=rec.id,
                owner_user_id=current_user.id,
                grade_id=req.grade_id,
                stream_id=req.stream_id,
                curriculum_subject_id=req.curriculum_subject_id,
                subject_name=req.subject_name,
                grade_level_label=req.grade_level,
                stream_label=req.stream,
                academic_year_label=req.academic_year,
                term_label=req.term,
                total_obtained_marks=Decimal(str(result["total_obtained_marks"])),
                total_max_marks=Decimal(str(result["total_max_marks"])),
                completed_weight=Decimal(str(result["completed_weight"])),
                remaining_weight=Decimal(str(result["remaining_weight"])),
                weighted_percentage=Decimal(str(result["weighted_percentage"])),
                target_percentage=Decimal(str(req.target_percentage)) if req.target_percentage is not None else None,
                required_average_remaining=(
                    Decimal(str(target_result["required_average_remaining"]))
                    if target_result and target_result.get("required_average_remaining") is not None
                    else None
                ),
                final_percentage=Decimal(str(result["final_percentage"])) if result["final_percentage"] is not None else None,
                is_final=result["is_final"],
                is_passing=result["is_passing"],
                status="finalized" if result["is_final"] else "draft",
                record_source="student_personal",
            )
            db.add(subj_res)
            db.commit()
            saved_record_id = rec.id

        # Log calculation history
        try:
            ch = CalculationHistory(
                user_id=current_user.id,
                calc_type="school_subject",
                level_slug="high_school" if req.grade_level in ("Grade 9", "Grade 10") else "preparatory",
                title=f"{req.subject_name} — {req.grade_level}",
                summary_text=f"Weighted: {result['weighted_percentage']:.2f}%",
                input_json=req.model_dump_json(),
                output_json=json.dumps(result),
            )
            db.add(ch)
            db.commit()
        except Exception:
            db.rollback()

        return SubjectAssessmentResponse(
            subject_name=req.subject_name,
            grade_level=req.grade_level,
            stream=req.stream,
            weighted_percentage=result["weighted_percentage"],
            completed_weight=result["completed_weight"],
            remaining_weight=result["remaining_weight"],
            total_obtained_marks=result["total_obtained_marks"],
            total_max_marks=result["total_max_marks"],
            is_final=result["is_final"],
            final_percentage=result["final_percentage"],
            is_passing=result["is_passing"],
            passing_percentage=req.passing_percentage,
            target_result=target_result,
            assessment_detail=result["assessment_detail"],
            saved_record_id=saved_record_id,
        )
    except CalcError as e:
        raise HTTPException(status_code=422, detail=str(e))


# ---------------------------------------------------------------------------
# Subject target planner
# ---------------------------------------------------------------------------

@router.post("/school/target", response_model=SubjectTargetResponse)
def plan_subject_target(req: SubjectTargetRequest, current_user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    try:
        result = calculate_subject_target(
            earned_weighted_pct=req.earned_weighted_pct,
            completed_weight=req.completed_weight,
            remaining_weight=req.remaining_weight,
            target_percentage=req.target_percentage,
        )
        try:
            ch = CalculationHistory(
                user_id=current_user.id,
                calc_type="subject_target",
                level_slug="school",
                title=f"Target Planner — {req.subject_name}",
                summary_text=result["status_message"][:490],
                input_json=req.model_dump_json(),
                output_json=json.dumps(result),
            )
            db.add(ch)
            db.commit()
        except Exception:
            db.rollback()
        return SubjectTargetResponse(**result)
    except CalcError as e:
        raise HTTPException(status_code=422, detail=str(e))


# ---------------------------------------------------------------------------
# University / College GPA & CGPA calculator
# ---------------------------------------------------------------------------

def _get_scale_boundaries(db: Session, grading_scale_id: Optional[int]) -> tuple[list, int, bool, bool, bool, str]:
    if grading_scale_id:
        scale = db.query(GradingScale).filter(GradingScale.id == grading_scale_id, GradingScale.is_archived == False).first()
        if scale:
            bds = [{"letter_grade": b.letter_grade, "grade_point": float(b.grade_point) if b.grade_point else None, "grade_status": b.grade_status} for b in scale.boundaries]
            return bds, scale.rounding_decimals, scale.exclude_withdrawn, scale.exclude_pass_fail_from_gpa, scale.exclude_incomplete, scale.repeat_policy
    return [], 2, True, True, True, "latest_counts"


def _resolve_grade_point_from_boundaries(letter: str, boundaries: list) -> Optional[float]:
    lu = letter.upper()
    for b in boundaries:
        if b.get("letter_grade", "").upper() == lu:
            return b.get("grade_point")
    return LEGACY_GRADE_POINTS.get(lu)


@router.post("/university/semester-gpa", response_model=SemesterGpaResponse)
def calculate_university_semester_gpa(
    req: SemesterGpaRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    try:
        boundaries, rounding, excl_w, excl_pf, excl_i, repeat_pol = _get_scale_boundaries(db, req.grading_scale_id)
        entries = []
        for c in req.courses:
            gp = c.grade_point
            if gp is None:
                gp = _resolve_grade_point_from_boundaries(c.letter_grade, boundaries)
            entries.append(CourseEntry(
                code=c.code,
                title=c.title,
                credit_hours=c.credit_hours,
                letter_grade=c.letter_grade,
                grade_point=gp,
                grade_status=c.grade_status,
                is_planned=c.is_planned,
            ))
        result = calculate_semester_gpa(
            entries,
            rounding_decimals=rounding,
            exclude_withdrawn=excl_w,
            exclude_pass_fail_from_gpa=excl_pf,
            exclude_incomplete=excl_i,
            repeat_policy=repeat_pol,
        )
        saved_record_id: Optional[int] = None
        if req.save_record:
            rec = StudentAcademicRecord(
                user_id=current_user.id,
                level_type="university",
                institution_id=req.institution_id,
                faculty_id=req.faculty_id,
                department_id=req.department_id,
                academic_year_id=req.academic_year_id,
                semester_id=req.semester_id,
                grading_scale_id=req.grading_scale_id,
                title=f"{req.semester_name} ({req.academic_year})",
                academic_year_label=req.academic_year,
                term_or_semester_label=req.semester_name,
                status="finalized",
                record_source="student_personal",
                is_official=False,
                entered_by_id=current_user.id,
                summary_json=json.dumps({"semester_gpa": result["semester_gpa"], "gpa_credits": result["gpa_credits"]}),
            )
            db.add(rec)
            db.flush()
            sem_res = SemesterResult(
                record_id=rec.id,
                student_id=current_user.id,
                institution_id=req.institution_id,
                faculty_id=req.faculty_id,
                department_id=req.department_id,
                academic_year_id=req.academic_year_id,
                semester_id=req.semester_id,
                grading_scale_id=req.grading_scale_id,
                semester_name=req.semester_name,
                academic_year_label=req.academic_year,
                attempted_credits=Decimal(str(result["attempted_credits"])),
                gpa_credits=Decimal(str(result["gpa_credits"])),
                earned_credits=Decimal(str(result["earned_credits"])),
                total_grade_points=Decimal(str(result["total_grade_points"])),
                semester_gpa=Decimal(str(result["semester_gpa"])),
                status="finalized",
                record_source="student_personal",
            )
            db.add(sem_res)
            db.flush()
            for cd in result.get("course_details", []):
                db.add(CourseResult(
                    semester_result_id=sem_res.id,
                    course_code=cd.get("code", ""),
                    course_title=cd.get("title", ""),
                    credit_hours=Decimal(str(cd.get("credit_hours", 0))),
                    letter_grade=cd.get("letter_grade", ""),
                    grade_point=Decimal(str(cd["grade_point"])) if cd.get("grade_point") is not None else None,
                    grade_status=cd.get("grade_status", "completed"),
                    counts_in_gpa=bool(cd.get("counts_in_gpa", True)),
                    counts_earned_credits=bool(cd.get("counts_earned_credits", True)),
                    is_planned=bool(cd.get("is_planned", False)),
                    record_source="student_personal",
                ))
            db.commit()
            saved_record_id = rec.id

        try:
            ch = CalculationHistory(
                user_id=current_user.id,
                calc_type="university_gpa",
                level_slug="university",
                title=f"{req.semester_name} ({req.academic_year})",
                summary_text=f"Semester GPA: {result['semester_gpa']:.4f} | Credits: {result['gpa_credits']}",
                input_json=req.model_dump_json(),
                output_json=json.dumps(result),
            )
            db.add(ch)
            db.commit()
        except Exception:
            db.rollback()
        return SemesterGpaResponse(
            semester_name=req.semester_name,
            academic_year=req.academic_year,
            saved_record_id=saved_record_id,
            **result,
        )
    except CalcError as e:
        raise HTTPException(status_code=422, detail=str(e))


@router.post("/university/cgpa", response_model=CgpaResponse)
def calculate_cgpa_endpoint(
    req: CgpaRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    try:
        result = calculate_cgpa(req.semester_results)
        return CgpaResponse(**result)
    except CalcError as e:
        raise HTTPException(status_code=422, detail=str(e))


# ---------------------------------------------------------------------------
# GPA target planner
# ---------------------------------------------------------------------------

@router.post("/university/gpa-target", response_model=GpaTargetResponse)
def plan_gpa_target(
    req: GpaTargetRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    try:
        max_gp = req.max_grade_point
        if req.grading_scale_id:
            scale = db.query(GradingScale).filter(GradingScale.id == req.grading_scale_id).first()
            if scale:
                max_gp = float(scale.max_grade_point)

        result = calculate_gpa_target(
            current_earned_gpa_credits=req.current_earned_gpa_credits,
            current_grade_points=req.current_grade_points,
            future_credits=req.future_credits,
            target_cgpa=req.target_cgpa,
            max_grade_point=max_gp,
        )
        try:
            ch = CalculationHistory(
                user_id=current_user.id,
                calc_type="gpa_target",
                level_slug="university",
                title=f"GPA Target — {req.target_cgpa:.2f}",
                summary_text=result["status_message"][:490],
                input_json=req.model_dump_json(),
                output_json=json.dumps(result),
            )
            db.add(ch)
            db.commit()
        except Exception:
            db.rollback()
        return GpaTargetResponse(**result)
    except CalcError as e:
        raise HTTPException(status_code=422, detail=str(e))


# ---------------------------------------------------------------------------
# Academic records (personal — student owns their own records)
# ---------------------------------------------------------------------------

@router.get("/records", response_model=List[AcademicRecordSummary])
def list_academic_records(
    level_type: Optional[str] = Query(None),
    status_filter: Optional[str] = Query(None, alias="status"),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    q = db.query(StudentAcademicRecord).filter(StudentAcademicRecord.user_id == current_user.id)
    if level_type:
        q = q.filter(StudentAcademicRecord.level_type == level_type)
    if status_filter:
        q = q.filter(StudentAcademicRecord.status == status_filter)
    records = q.order_by(StudentAcademicRecord.created_at.desc()).all()
    result = []
    for r in records:
        subj_count = db.query(SubjectResult).filter(SubjectResult.record_id == r.id).count()
        sem_count = db.query(SemesterResult).filter(SemesterResult.record_id == r.id).count()
        result.append(AcademicRecordSummary(
            id=r.id,
            level_type=r.level_type,
            title=r.title,
            academic_year_label=r.academic_year_label,
            term_or_semester_label=r.term_or_semester_label,
            status=r.status,
            record_source=r.record_source,
            is_official=r.is_official,
            created_at=r.created_at.isoformat() if r.created_at else None,
            updated_at=r.updated_at.isoformat() if r.updated_at else None,
            subject_count=subj_count,
            semester_count=sem_count,
        ))
    return result


@router.delete("/records/{record_id}", status_code=204)
def delete_academic_record(
    record_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    record = db.query(StudentAcademicRecord).filter(
        StudentAcademicRecord.id == record_id,
        StudentAcademicRecord.user_id == current_user.id,
        StudentAcademicRecord.is_official == False,
    ).first()
    if not record:
        raise HTTPException(status_code=404, detail="Record not found or cannot be deleted.")
    db.delete(record)
    db.commit()


@router.post("/records/{record_id}/archive", status_code=204)
def archive_academic_record(
    record_id: int,
    req: AcademicRecordArchiveRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    if not req.confirm:
        raise HTTPException(status_code=400, detail="confirm must be true to archive.")
    record = db.query(StudentAcademicRecord).filter(
        StudentAcademicRecord.id == record_id,
        StudentAcademicRecord.user_id == current_user.id,
    ).first()
    if not record:
        raise HTTPException(status_code=404, detail="Record not found.")
    record.status = "archived"
    record.archived_at = _utc_now()
    db.commit()


@router.get("/records/{record_id}/export-pdf")
def export_academic_record_pdf(
    record_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    record = db.query(StudentAcademicRecord).filter(
        StudentAcademicRecord.id == record_id,
        StudentAcademicRecord.user_id == current_user.id,
    ).first()
    if not record:
        raise HTTPException(status_code=404, detail="Record not found.")

    sections = []
    # Subject results
    subject_rows = db.query(SubjectResult).filter(SubjectResult.record_id == record_id).all()
    if subject_rows:
        sections.append({
            "title": "Subject Results",
            "rows": [
                {
                    "Subject": s.subject_name,
                    "Grade": s.grade_level_label,
                    "Stream": s.stream_label or "—",
                    "Term": s.term_label,
                    "Weighted %": f"{float(s.weighted_percentage):.2f}",
                    "Status": "✓ Pass" if s.is_passing else ("Pending" if s.is_passing is None else "✗ Fail"),
                }
                for s in subject_rows
            ],
        })
    # Semester results
    sem_rows = db.query(SemesterResult).filter(SemesterResult.record_id == record_id).all()
    if sem_rows:
        sections.append({
            "title": "Semester GPA Results",
            "rows": [
                {
                    "Semester": s.semester_name,
                    "Year": s.academic_year_label,
                    "GPA Credits": float(s.gpa_credits),
                    "GPA": float(s.semester_gpa),
                    "CGPA Snapshot": float(s.cumulative_gpa_snapshot) if s.cumulative_gpa_snapshot else "—",
                }
                for s in sem_rows
            ],
        })

    if not sections:
        sections.append({"title": "", "text": "No assessment data recorded yet.", "rows": []})

    sections.append({
        "title": "",
        "text": DISCLAIMER,
        "rows": [],
    })

    title = f"{record.title}\n{current_user.full_name or current_user.email}\n{record.academic_year_label}"
    pdf_bytes = build_pdf_bytes(title=title, sections=sections)
    return Response(
        content=pdf_bytes,
        media_type="application/pdf",
        headers={
            "Content-Disposition": f'attachment; filename="academic_record_{record_id}.pdf"',
            "X-Disclaimer": DISCLAIMER,
        },
    )


# ---------------------------------------------------------------------------
# Legacy semester GPA endpoints (preserved for backward compatibility)
# ---------------------------------------------------------------------------

GRADE_POINTS = {
    "A+": 4.0, "A": 4.0, "A-": 3.75,
    "B+": 3.5, "B": 3.0, "B-": 2.75,
    "C+": 2.5, "C": 2.0, "C-": 1.75,
    "D": 1.0, "F": 0.0,
}


@router.get("/semesters", response_model=List[SemesterResponse])
def get_semesters(db: Session = Depends(get_db), current_user: User = Depends(get_current_user)):
    semesters = db.query(AcademicSemester).filter(AcademicSemester.student_id == current_user.id).all()
    result = []
    for s in semesters:
        grades = db.query(AcademicCourseGrade).filter(AcademicCourseGrade.semester_id == s.id).all()
        courses_out = [CourseGradeResponse(
            id=g.id,
            course_code=g.course_code,
            course_name=g.course_name,
            credit_hours=float(g.credit_hours or 0),
            letter_grade=g.letter_grade,
            grade_point=float(g.grade_point) if g.grade_point is not None else None,
            numeric_score=float(g.numeric_score) if getattr(g, 'numeric_score', None) is not None else None,
            grade_status=getattr(g, 'grade_status', 'completed') or 'completed',
            counts_in_gpa=getattr(g, 'counts_in_gpa', True),
            is_repeat=getattr(g, 'is_repeat', False),
        ) for g in grades]
        result.append(SemesterResponse(
            id=s.id,
            semester_name=s.semester_name,
            academic_year=s.academic_year,
            gpa=float(s.gpa) if s.gpa is not None else None,
            total_credits=float(s.total_credits or 0),
            courses=courses_out,
        ))
    return result


@router.post("/semesters", response_model=SemesterResponse, status_code=201)
def create_semester(req: SemesterCreate, db: Session = Depends(get_db), current_user: User = Depends(get_current_user)):
    if not req.courses:
        raise HTTPException(status_code=422, detail="At least one course is required.")

    total_credits = Decimal("0")
    total_points = Decimal("0")
    grade_rows: list[tuple[CourseGradeCreate, float]] = []

    for c in req.courses:
        cr = Decimal(str(c.credit_hours))
        gp_val = GRADE_POINTS.get(c.letter_grade.upper().strip())
        if gp_val is None:
            raise HTTPException(status_code=422, detail=f"Unknown letter grade: {c.letter_grade}")
        gp = Decimal(str(gp_val))
        total_credits += cr
        total_points += cr * gp
        grade_rows.append((c, float(gp)))

    sem_gpa = round(float(total_points / total_credits), 4) if total_credits > 0 else 0.0

    sem = AcademicSemester(
        student_id=current_user.id,
        semester_name=req.semester_name,
        academic_year=req.academic_year,
        gpa=Decimal(str(sem_gpa)),
        total_credits=total_credits,
    )
    db.add(sem)
    db.flush()

    courses_out = []
    for c, gp in grade_rows:
        grade = AcademicCourseGrade(
            semester_id=sem.id,
            course_code=c.course_code,
            course_name=c.course_name,
            credit_hours=Decimal(str(c.credit_hours)),
            letter_grade=c.letter_grade.upper().strip(),
            grade_point=Decimal(str(gp)),
            numeric_score=Decimal(str(c.numeric_score)) if c.numeric_score is not None else None,
            grade_status=c.grade_status or "completed",
            counts_in_gpa=True,
            is_repeat=c.is_repeat,
        )
        db.add(grade)
        db.flush()
        courses_out.append(CourseGradeResponse(
            id=grade.id,
            course_code=grade.course_code,
            course_name=grade.course_name,
            credit_hours=float(grade.credit_hours),
            letter_grade=grade.letter_grade,
            grade_point=gp,
        ))

    db.commit()
    return SemesterResponse(
        id=sem.id,
        semester_name=sem.semester_name,
        academic_year=sem.academic_year,
        gpa=sem_gpa,
        total_credits=float(total_credits),
        courses=courses_out,
    )


# ---------------------------------------------------------------------------
# Admin-only: grading scale CRUD
# ---------------------------------------------------------------------------

@router.post("/admin/grading-scales", response_model=GradingScaleResponse, status_code=201)
def admin_create_grading_scale(
    req: GradingScaleCreate,
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    existing = db.query(GradingScale).filter(GradingScale.code == req.code).first()
    if existing:
        raise HTTPException(status_code=409, detail=f"Grading scale with code '{req.code}' already exists.")

    scale = GradingScale(
        code=req.code,
        name=req.name,
        education_level_scope=req.education_level_scope,
        institution_id=req.institution_id,
        max_grade_point=Decimal(str(req.max_grade_point)),
        passing_percentage=Decimal(str(req.passing_percentage)),
        rounding_decimals=req.rounding_decimals,
        rounding_mode=req.rounding_mode,
        repeat_policy=req.repeat_policy,
        exclude_withdrawn=req.exclude_withdrawn,
        exclude_pass_fail_from_gpa=req.exclude_pass_fail_from_gpa,
        exclude_incomplete=req.exclude_incomplete,
        description=req.description,
        is_default=req.is_default,
        created_by_id=admin.id,
    )
    db.add(scale)
    db.flush()

    for order, b in enumerate(req.boundaries, 1):
        boundary = GradeBoundary(
            grading_scale_id=scale.id,
            letter_grade=b.letter_grade,
            min_percentage=Decimal(str(b.min_percentage)) if b.min_percentage is not None else None,
            max_percentage=Decimal(str(b.max_percentage)) if b.max_percentage is not None else None,
            grade_point=Decimal(str(b.grade_point)) if b.grade_point is not None else None,
            is_passing=b.is_passing,
            counts_in_gpa=b.counts_in_gpa,
            counts_earned_credits=b.counts_earned_credits,
            grade_status=b.grade_status,
            description=b.description,
            display_order=b.display_order or order,
        )
        db.add(boundary)

    db.commit()
    db.refresh(scale)
    bds = [{
        "letter_grade": bd.letter_grade,
        "min_percentage": float(bd.min_percentage) if bd.min_percentage is not None else None,
        "max_percentage": float(bd.max_percentage) if bd.max_percentage is not None else None,
        "grade_point": float(bd.grade_point) if bd.grade_point is not None else None,
        "is_passing": bd.is_passing,
        "counts_in_gpa": bd.counts_in_gpa,
        "counts_earned_credits": bd.counts_earned_credits,
        "grade_status": bd.grade_status,
        "description": bd.description,
        "display_order": bd.display_order,
    } for bd in sorted(scale.boundaries, key=lambda x: x.display_order)]
    return GradingScaleResponse(
        id=scale.id, code=scale.code, name=scale.name,
        education_level_scope=scale.education_level_scope,
        institution_id=scale.institution_id,
        max_grade_point=float(scale.max_grade_point),
        passing_percentage=float(scale.passing_percentage),
        rounding_decimals=scale.rounding_decimals,
        rounding_mode=scale.rounding_mode,
        repeat_policy=scale.repeat_policy,
        exclude_withdrawn=scale.exclude_withdrawn,
        exclude_pass_fail_from_gpa=scale.exclude_pass_fail_from_gpa,
        exclude_incomplete=scale.exclude_incomplete,
        description=scale.description,
        is_default=scale.is_default,
        is_published=scale.is_published,
        is_archived=scale.is_archived,
        boundaries=bds,
    )


@router.delete("/admin/grading-scales/{scale_id}", status_code=204)
def admin_archive_grading_scale(
    scale_id: int,
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    scale = db.query(GradingScale).filter(GradingScale.id == scale_id).first()
    if not scale:
        raise HTTPException(status_code=404, detail="Grading scale not found.")
    if scale.is_default:
        raise HTTPException(status_code=400, detail="Cannot archive the default grading scale.")
    scale.is_archived = True
    db.commit()
