from fastapi import APIRouter, Depends, HTTPException, Query, status
from sqlalchemy.orm import Session
from typing import List, Optional
from app.database.session import get_db
from app.models.user import User
from app.models.curriculum import (
    Institution,
    CurriculumVersion,
    CurriculumSubject,
    CurriculumUnit,
    CurriculumLesson,
    UniversityProgram,
    UniversityCourse,
    CurriculumResource,
)
from app.schemas.curriculum import (
    InstitutionResponse,
    CurriculumSubjectResponse,
    CurriculumSubjectDetailResponse,
    UniversityProgramResponse,
    UniversityCourseResponse,
    CurriculumResourceResponse,
    CurriculumResourceCreate,
)
from app.api.deps import get_current_user

router = APIRouter()

@router.get("/institutions", response_model=List[InstitutionResponse])
def get_institutions(db: Session = Depends(get_db)):
    return db.query(Institution).all()

@router.get("/subjects", response_model=List[CurriculumSubjectResponse])
def get_curriculum_subjects(
    grade_level: Optional[str] = Query(None, description="e.g. Grade 9, Grade 10, Grade 11, Grade 12"),
    stream: Optional[str] = Query(None, description="e.g. Natural Science, Social Science, General"),
    search: Optional[str] = None,
    db: Session = Depends(get_db),
):
    query = db.query(CurriculumSubject)

    if grade_level:
        query = query.filter(CurriculumSubject.grade_level.ilike(f"%{grade_level}%"))
    if stream:
        query = query.filter(CurriculumSubject.stream.ilike(f"%{stream}%"))
    if search:
        query = query.filter(CurriculumSubject.name.ilike(f"%{search}%"))

    subjects = query.order_by(CurriculumSubject.order_index, CurriculumSubject.name).all()

    result = []
    for s in subjects:
        res_count = len(s.resources)
        u_count = len(s.units)
        result.append(
            CurriculumSubjectResponse(
                id=s.id,
                curriculum_version_id=s.curriculum_version_id,
                name=s.name,
                code=s.code,
                grade_level=s.grade_level,
                stream=s.stream,
                description=s.description,
                learning_objectives=s.learning_objectives,
                icon=s.icon,
                color_hex=s.color_hex,
                order_index=s.order_index,
                is_official=s.is_official,
                verification_status=s.verification_status,
                resources_count=res_count,
                units_count=u_count,
            )
        )
    return result

@router.get("/subjects/{subject_id}", response_model=CurriculumSubjectDetailResponse)
def get_subject_detail(subject_id: int, db: Session = Depends(get_db)):
    subject = db.query(CurriculumSubject).filter(CurriculumSubject.id == subject_id).first()
    if not subject:
        raise HTTPException(status_code=404, detail="Curriculum subject not found")
    return subject

@router.get("/universities/programs", response_model=List[UniversityProgramResponse])
def get_university_programs(
    institution_code: Optional[str] = Query(None, description="e.g. AAU, ASTU"),
    department: Optional[str] = None,
    db: Session = Depends(get_db),
):
    query = db.query(UniversityProgram)
    if institution_code:
        query = query.join(Institution).filter(Institution.code.ilike(f"%{institution_code}%"))
    if department:
        query = query.filter(UniversityProgram.department.ilike(f"%{department}%"))
    return query.all()

@router.get("/universities/programs/{program_id}/courses", response_model=List[UniversityCourseResponse])
def get_program_courses(
    program_id: int,
    year_level: Optional[int] = None,
    semester: Optional[int] = None,
    db: Session = Depends(get_db),
):
    query = db.query(UniversityCourse).filter(UniversityCourse.program_id == program_id)
    if year_level:
        query = query.filter(UniversityCourse.year_level == year_level)
    if semester:
        query = query.filter(UniversityCourse.semester == semester)
    return query.order_by(UniversityCourse.year_level, UniversityCourse.semester, UniversityCourse.course_code).all()

@router.get("/resources", response_model=List[CurriculumResourceResponse])
def get_curriculum_resources(
    subject_id: Optional[int] = None,
    course_id: Optional[int] = None,
    resource_type: Optional[str] = None,
    search: Optional[str] = None,
    db: Session = Depends(get_db),
):
    query = db.query(CurriculumResource)
    if subject_id:
        query = query.filter(CurriculumResource.subject_id == subject_id)
    if course_id:
        query = query.filter(CurriculumResource.university_course_id == course_id)
    if resource_type:
        query = query.filter(CurriculumResource.resource_type.ilike(f"%{resource_type}%"))
    if search:
        query = query.filter(CurriculumResource.title.ilike(f"%{search}%"))
    return query.order_by(CurriculumResource.created_at.desc()).all()

@router.post("/resources", response_model=CurriculumResourceResponse, status_code=status.HTTP_201_CREATED)
def add_curriculum_resource(
    res_in: CurriculumResourceCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    # Only teachers and administrators can add curriculum resources
    if current_user.role not in ["teacher", "admin"]:
        raise HTTPException(status_code=403, detail="Instructor or Administrator authorization required to add resources.")

    new_res = CurriculumResource(
        subject_id=res_in.subject_id,
        university_course_id=res_in.university_course_id,
        unit_id=res_in.unit_id,
        title=res_in.title,
        author=res_in.author,
        resource_type=res_in.resource_type,
        resource_url=res_in.resource_url,
        file_path=res_in.file_path,
        file_size_mb=res_in.file_size_mb,
        thumbnail_url=res_in.thumbnail_url,
        language=res_in.language,
        publication_year=res_in.publication_year,
        license=res_in.license,
        verification_status="Academic Verified" if current_user.role == "teacher" else "Verified Official",
        quality_rating=res_in.quality_rating,
    )
    db.add(new_res)
    db.commit()
    db.refresh(new_res)
    return new_res
