from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session
from typing import List, Optional
from datetime import datetime
from app.database.session import get_db
from app.models.user import User
from app.models.course import Course, CourseCategory, Module, Lesson, Enrollment, LessonProgress
from app.schemas.course import CourseResponse, CourseCreate, ModuleResponse, LessonResponse, EnrollmentResponse, LessonProgressUpdate
from app.api.deps import get_current_user, get_current_active_teacher_or_admin

router = APIRouter()

@router.get("/", response_model=List[CourseResponse])
def get_courses(
    search: Optional[str] = None,
    category_id: Optional[int] = None,
    db: Session = Depends(get_db),
    current_user: Optional[User] = Depends(get_current_user)
):
    query = db.query(Course).filter(Course.is_published == True)
    if search:
        query = query.filter(Course.title.ilike(f"%{search}%") | Course.description.ilike(f"%{search}%"))
    if category_id:
        query = query.filter(Course.category_id == category_id)

    courses = query.all()
    result = []
    for c in courses:
        res = CourseResponse.model_validate(c)
        if current_user:
            enrollment = db.query(Enrollment).filter(Enrollment.course_id == c.id, Enrollment.student_id == current_user.id).first()
            res.is_enrolled = enrollment is not None
        result.append(res)
    return result

@router.post("/", response_model=CourseResponse, status_code=status.HTTP_201_CREATED)
def create_course(
    course_in: CourseCreate,
    db: Session = Depends(get_db),
    teacher: User = Depends(get_current_active_teacher_or_admin)
):
    course = Course(
        title=course_in.title,
        description=course_in.description,
        level=course_in.level,
        category_id=course_in.category_id,
        teacher_id=teacher.id,
        is_published=True
    )
    db.add(course)
    db.commit()
    db.refresh(course)
    return CourseResponse.model_validate(course)

@router.get("/{course_id}", response_model=CourseResponse)
def get_course_detail(
    course_id: int,
    db: Session = Depends(get_db),
    current_user: Optional[User] = Depends(get_current_user)
):
    course = db.query(Course).filter(Course.id == course_id).first()
    if not course:
        raise HTTPException(status_code=404, detail="Course not found")

    res = CourseResponse.model_validate(course)
    if current_user:
        enrollment = db.query(Enrollment).filter(Enrollment.course_id == course_id, Enrollment.student_id == current_user.id).first()
        res.is_enrolled = enrollment is not None

        # Calculate progress
        all_lessons = [l for m in course.modules for l in m.lessons]
        if all_lessons:
            lesson_ids = [l.id for l in all_lessons]
            completed_count = db.query(LessonProgress).filter(
                LessonProgress.student_id == current_user.id,
                LessonProgress.lesson_id.in_(lesson_ids),
                LessonProgress.is_completed == True
            ).count()
            res.progress_percentage = round((completed_count / len(all_lessons)) * 100, 1)
    return res

@router.post("/{course_id}/enroll", response_model=EnrollmentResponse)
def enroll_course(
    course_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    course = db.query(Course).filter(Course.id == course_id).first()
    if not course:
        raise HTTPException(status_code=404, detail="Course not found")

    existing = db.query(Enrollment).filter(Enrollment.course_id == course_id, Enrollment.student_id == current_user.id).first()
    if existing:
        return existing

    enrollment = Enrollment(student_id=current_user.id, course_id=course_id)
    db.add(enrollment)
    db.commit()
    db.refresh(enrollment)
    return enrollment

@router.post("/lessons/{lesson_id}/progress")
def update_lesson_progress(
    lesson_id: int,
    progress_in: LessonProgressUpdate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    progress = db.query(LessonProgress).filter(
        LessonProgress.lesson_id == lesson_id,
        LessonProgress.student_id == current_user.id
    ).first()

    if not progress:
        progress = LessonProgress(
            student_id=current_user.id,
            lesson_id=lesson_id,
            is_completed=progress_in.is_completed,
            watched_seconds=progress_in.watched_seconds,
            completed_at=datetime.utcnow() if progress_in.is_completed else None
        )
        db.add(progress)
    else:
        progress.is_completed = progress_in.is_completed
        progress.watched_seconds = progress_in.watched_seconds
        if progress_in.is_completed and not progress.completed_at:
            progress.completed_at = datetime.utcnow()

    db.commit()
    return {"status": "success", "is_completed": progress.is_completed}
