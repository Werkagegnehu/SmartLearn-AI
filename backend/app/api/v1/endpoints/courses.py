from datetime import datetime, timezone
from typing import List, Optional

from fastapi import APIRouter, Depends, HTTPException, Query, status
from sqlalchemy import or_
from sqlalchemy.orm import Session

from app.api.deps import (
    get_current_active_admin,
    get_current_approved_teacher,
    get_current_user,
    get_teacher_assigned_course_ids,
    is_teacher_approved,
    is_teacher_assigned_to_course,
    require_course_teacher_or_admin,
)
from app.database.session import get_db
from app.models.course import Course, CourseAssignment, Enrollment, Lesson, LessonProgress, Module
from app.models.governance import CourseAssignmentRequest, Report
from app.models.user import User
from app.schemas.course import (
    AdminEnrollStudentRequest,
    ContentIssueReportCreate,
    CourseAssignmentRequestCreate,
    CourseAssignmentRequestResponse,
    CourseAssignTeacherRequest,
    CourseCreate,
    CourseResponse,
    CourseTeacherSummary,
    CourseUpdate,
    EnrollmentResponse,
    LessonCreate,
    LessonProgressUpdate,
    LessonResponse,
    LessonUpdate,
    ModuleCreate,
    ModuleResponse,
)
from app.services.audit_service import dispatch_notification, record_audit_log

router = APIRouter()

SAMPLE_COURSES = [
    {
        "title": "Machine Learning & Deep Neural Networks",
        "description": "Comprehensive course on statistical machine learning, loss functions, backpropagation, and transformer attention mechanisms.",
        "level": "Intermediate",
        "grade_level": "University",
        "thumbnail_url": "https://images.unsplash.com/photo-1620712943543-bcc4688e7485?w=600&auto=format&fit=crop&q=80",
        "rating": 4.9,
        "enrollment_count": 1420,
        "estimated_hours": 24.0,
        "tags": "AI,Python,Machine Learning,Math",
    },
    {
        "title": "Advanced Data Structures & Algorithms",
        "description": "Master algorithmic problem solving, graph theory, dynamic programming, and amortized complexity for university exams.",
        "level": "Advanced",
        "grade_level": "University",
        "thumbnail_url": "https://images.unsplash.com/photo-1516116211227-bbc15c544e68?w=600&auto=format&fit=crop&q=80",
        "rating": 4.8,
        "enrollment_count": 2180,
        "estimated_hours": 32.0,
        "tags": "Algorithms,Data Structures,CS",
    },
    {
        "title": "Multivariable Calculus & Differential Equations",
        "description": "Vector fields, surface integrals, Green's theorem, Fourier series, and linear systems of differential equations.",
        "level": "Intermediate",
        "grade_level": "University",
        "thumbnail_url": "https://images.unsplash.com/photo-1635070041078-e363dbe005cb?w=600&auto=format&fit=crop&q=80",
        "rating": 4.9,
        "enrollment_count": 980,
        "estimated_hours": 20.0,
        "tags": "Math,Calculus,Physics",
    },
]


def _utc_now() -> datetime:
    return datetime.now(timezone.utc)


def _serialize_course(
    db: Session,
    c: Course,
    current_user: Optional[User] = None,
) -> CourseResponse:
    res = CourseResponse.model_validate(c)
    if c.teacher:
        res.teacher_name = c.teacher.full_name

    # Assigned teachers list (primary + co-teachers)
    assignments = (
        db.query(CourseAssignment)
        .filter(CourseAssignment.course_id == c.id, CourseAssignment.is_active == True)
        .all()
    )
    teachers_out: List[CourseTeacherSummary] = []
    seen_tids = set()
    for a in assignments:
        t = a.teacher or db.query(User).filter(User.id == a.teacher_id).first()
        if t and t.deleted_at is None:
            seen_tids.add(t.id)
            teachers_out.append(
                CourseTeacherSummary(
                    id=t.id,
                    full_name=t.full_name,
                    username=t.username,
                    avatar_url=t.avatar_url,
                    institution=t.institution,
                    department=t.department,
                    role_in_course=a.role_in_course,
                    verification_status=t.verification_status,
                )
            )
    if c.teacher_id and c.teacher_id not in seen_tids:
        t = c.teacher or db.query(User).filter(User.id == c.teacher_id).first()
        if t and t.deleted_at is None:
            teachers_out.insert(
                0,
                CourseTeacherSummary(
                    id=t.id,
                    full_name=t.full_name,
                    username=t.username,
                    avatar_url=t.avatar_url,
                    institution=t.institution,
                    department=t.department,
                    role_in_course="primary",
                    verification_status=t.verification_status,
                ),
            )
    res.assigned_teachers = teachers_out

    if current_user and hasattr(current_user, "id"):
        enrollment = (
            db.query(Enrollment)
            .filter(
                Enrollment.course_id == c.id,
                Enrollment.student_id == current_user.id,
                Enrollment.status != "removed",
            )
            .first()
        )
        res.is_enrolled = enrollment is not None
        if enrollment:
            res.progress_percentage = round(float(enrollment.progress_percentage or 0.0), 1)
    return res


@router.get("/", response_model=List[CourseResponse])
def get_courses(
    search: Optional[str] = None,
    category_id: Optional[int] = None,
    grade_level: Optional[str] = None,
    include_unpublished: bool = False,
    include_deleted: bool = False,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    query = db.query(Course)
    if not (include_deleted and current_user.role == "admin"):
        query = query.filter(Course.deleted_at.is_(None))

    if current_user.role == "admin" and include_unpublished:
        pass
    elif current_user.role == "teacher":
        assigned_ids = get_teacher_assigned_course_ids(db, current_user.id)
        if assigned_ids:
            query = query.filter(or_(Course.is_published == True, Course.id.in_(assigned_ids)))
        else:
            query = query.filter(Course.is_published == True)
    else:
        query = query.filter(Course.is_published == True)

    if search:
        query = query.filter(Course.title.ilike(f"%{search}%") | Course.description.ilike(f"%{search}%"))
    if category_id:
        query = query.filter(Course.category_id == category_id)
    if grade_level:
        query = query.filter(Course.grade_level.ilike(f"%{grade_level}%"))

    courses = query.order_by(Course.id.asc()).all()

    # Seed initial catalog once only if database has zero courses total
    if not courses and not search and not category_id and db.query(Course).count() == 0:
        teacher = db.query(User).filter(User.role == "teacher", User.deleted_at.is_(None)).first()
        if not teacher:
            teacher = User(
                email="teacher@smartlearn.ai",
                hashed_password="mockhashedpassword",
                full_name="Prof. Abebe Bekele",
                role="teacher",
                verification_status="APPROVED",
                is_active=True,
                is_verified=True,
            )
            db.add(teacher)
            db.commit()
            db.refresh(teacher)

        for sc in SAMPLE_COURSES:
            course = Course(
                title=sc["title"],
                description=sc["description"],
                level=sc["level"],
                grade_level=sc.get("grade_level"),
                thumbnail_url=sc["thumbnail_url"],
                rating=sc["rating"],
                enrollment_count=sc["enrollment_count"],
                estimated_hours=sc["estimated_hours"],
                tags=sc["tags"],
                teacher_id=teacher.id,
                is_published=True,
            )
            db.add(course)
            db.flush()
            db.add(
                CourseAssignment(
                    course_id=course.id,
                    teacher_id=teacher.id,
                    role_in_course="primary",
                    is_active=True,
                )
            )
        db.commit()
        courses = db.query(Course).filter(Course.deleted_at.is_(None), Course.is_published == True).all()

    return [_serialize_course(db, c, current_user) for c in courses]


@router.get("/assigned/mine", response_model=List[CourseResponse])
def get_my_assigned_courses(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_approved_teacher),
):
    course_ids = get_teacher_assigned_course_ids(db, current_user.id)
    if not course_ids:
        return []
    courses = (
        db.query(Course)
        .filter(Course.id.in_(course_ids), Course.deleted_at.is_(None))
        .order_by(Course.id.asc())
        .all()
    )
    return [_serialize_course(db, c, current_user) for c in courses]


@router.post("/", response_model=CourseResponse, status_code=status.HTTP_201_CREATED)
def create_course(
    course_in: CourseCreate,
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    """Strictly Admin-only: Teachers must NEVER create courses."""
    target_teacher_id = course_in.teacher_id
    if target_teacher_id is not None:
        t = db.query(User).filter(User.id == target_teacher_id, User.deleted_at.is_(None)).first()
        if not t or t.role != "teacher" or not is_teacher_approved(t):
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Assigned teacher must be an active, approved teacher.",
            )
    else:
        approved_t = (
            db.query(User)
            .filter(
                User.role == "teacher",
                User.verification_status == "APPROVED",
                User.is_active == True,
                User.deleted_at.is_(None),
            )
            .first()
        )
        target_teacher_id = approved_t.id if approved_t else admin.id

    course = Course(
        title=course_in.title.strip(),
        description=course_in.description.strip(),
        level=course_in.level,
        category_id=course_in.category_id,
        thumbnail_url=course_in.thumbnail_url,
        rating=course_in.rating,
        estimated_hours=course_in.estimated_hours,
        prerequisites=course_in.prerequisites,
        tags=course_in.tags,
        curriculum_subject_id=course_in.curriculum_subject_id,
        grade_level=course_in.grade_level,
        stream=course_in.stream,
        teacher_id=target_teacher_id,
        is_published=course_in.is_published,
    )
    db.add(course)
    db.flush()

    if target_teacher_id != admin.id:
        db.add(
            CourseAssignment(
                course_id=course.id,
                teacher_id=target_teacher_id,
                role_in_course="primary",
                assigned_by_id=admin.id,
                is_active=True,
            )
        )
    for co_tid in course_in.co_teacher_ids:
        if co_tid == target_teacher_id:
            continue
        co_t = db.query(User).filter(User.id == co_tid, User.role == "teacher", User.deleted_at.is_(None)).first()
        if co_t and is_teacher_approved(co_t):
            db.add(
                CourseAssignment(
                    course_id=course.id,
                    teacher_id=co_tid,
                    role_in_course="co_teacher",
                    assigned_by_id=admin.id,
                    is_active=True,
                )
            )

    record_audit_log(
        db,
        actor=admin,
        action="course.create",
        target_type="course",
        target_id=course.id,
        decision="created",
        details={"title": course.title, "teacher_id": target_teacher_id, "is_published": course.is_published},
    )
    db.commit()
    db.refresh(course)
    return _serialize_course(db, course, admin)


@router.patch("/{course_id}", response_model=CourseResponse)
def update_course(
    course_id: int,
    payload: CourseUpdate,
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    """Strictly Admin-only: Teachers must NEVER edit, publish, or unpublish courses."""
    course = db.query(Course).filter(Course.id == course_id).first()
    if not course:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Course not found")

    data = payload.model_dump(exclude_unset=True)
    if "teacher_id" in data and data["teacher_id"] is not None:
        t = db.query(User).filter(User.id == data["teacher_id"], User.deleted_at.is_(None)).first()
        if not t or t.role != "teacher" or not is_teacher_approved(t):
            raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Target must be an approved teacher.")
        course.teacher_id = t.id
        existing_assign = (
            db.query(CourseAssignment)
            .filter(CourseAssignment.course_id == course.id, CourseAssignment.teacher_id == t.id)
            .first()
        )
        if existing_assign:
            existing_assign.is_active = True
            existing_assign.role_in_course = "primary"
            existing_assign.revoked_at = None
        else:
            db.add(
                CourseAssignment(
                    course_id=course.id,
                    teacher_id=t.id,
                    role_in_course="primary",
                    assigned_by_id=admin.id,
                    is_active=True,
                )
            )
    for field in (
        "title",
        "description",
        "level",
        "category_id",
        "thumbnail_url",
        "estimated_hours",
        "prerequisites",
        "tags",
        "curriculum_subject_id",
        "grade_level",
        "stream",
        "is_published",
    ):
        if field in data:
            setattr(course, field, data[field])

    course.updated_at = _utc_now()
    record_audit_log(
        db,
        actor=admin,
        action="course.update",
        target_type="course",
        target_id=course.id,
        details=data,
    )
    db.commit()
    db.refresh(course)
    return _serialize_course(db, course, admin)


@router.delete("/{course_id}")
def soft_delete_course(
    course_id: int,
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    """Strictly Admin-only soft deletion protecting student educational records."""
    course = db.query(Course).filter(Course.id == course_id).first()
    if not course:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Course not found")
    course.deleted_at = _utc_now()
    course.is_published = False
    record_audit_log(
        db,
        actor=admin,
        action="course.soft_delete",
        target_type="course",
        target_id=course.id,
        decision="deleted",
    )
    db.commit()
    return {"status": "soft_deleted", "course_id": course.id}


@router.post("/{course_id}/restore", response_model=CourseResponse)
def restore_course(
    course_id: int,
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    course = db.query(Course).filter(Course.id == course_id).first()
    if not course:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Course not found")
    course.deleted_at = None
    record_audit_log(
        db,
        actor=admin,
        action="course.restore",
        target_type="course",
        target_id=course.id,
        decision="restored",
    )
    db.commit()
    db.refresh(course)
    return _serialize_course(db, course, admin)


@router.post("/{course_id}/assign-teacher")
def assign_teacher_to_course(
    course_id: int,
    payload: CourseAssignTeacherRequest,
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    course = db.query(Course).filter(Course.id == course_id, Course.deleted_at.is_(None)).first()
    if not course:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Course not found")
    teacher = db.query(User).filter(User.id == payload.teacher_id, User.deleted_at.is_(None)).first()
    if not teacher or teacher.role != "teacher" or not is_teacher_approved(teacher):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Only active, approved teachers can be assigned to a course.",
        )

    role_in = payload.role_in_course if payload.role_in_course in ("primary", "co_teacher") else "primary"
    assign = (
        db.query(CourseAssignment)
        .filter(CourseAssignment.course_id == course_id, CourseAssignment.teacher_id == teacher.id)
        .first()
    )
    if assign:
        assign.is_active = True
        assign.role_in_course = role_in
        assign.assigned_by_id = admin.id
        assign.revoked_at = None
    else:
        assign = CourseAssignment(
            course_id=course_id,
            teacher_id=teacher.id,
            role_in_course=role_in,
            assigned_by_id=admin.id,
            is_active=True,
        )
        db.add(assign)

    if role_in == "primary":
        course.teacher_id = teacher.id

    record_audit_log(
        db,
        actor=admin,
        action="course.assign_teacher",
        target_type="course",
        target_id=course.id,
        decision=role_in,
        details={"teacher_id": teacher.id},
    )
    dispatch_notification(
        db,
        user_ids=[teacher.id],
        kind="course_assignment",
        title="New Course Assignment",
        body=f"You have been assigned to teach {course.title} ({role_in}).",
        sender_id=admin.id,
        reference_type="course",
        reference_id=course.id,
        commit=False,
    )
    db.commit()
    return {"assigned": True, "course_id": course.id, "teacher_id": teacher.id, "role_in_course": role_in}


@router.delete("/{course_id}/assign-teacher/{teacher_id}")
def remove_teacher_from_course(
    course_id: int,
    teacher_id: int,
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    assign = (
        db.query(CourseAssignment)
        .filter(CourseAssignment.course_id == course_id, CourseAssignment.teacher_id == teacher_id)
        .first()
    )
    if not assign:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Course assignment not found")
    assign.is_active = False
    assign.revoked_at = _utc_now()
    record_audit_log(
        db,
        actor=admin,
        action="course.unassign_teacher",
        target_type="course",
        target_id=course_id,
        details={"teacher_id": teacher_id},
    )
    db.commit()
    return {"removed": True, "course_id": course_id, "teacher_id": teacher_id}


@router.post("/modules", response_model=ModuleResponse, status_code=status.HTTP_201_CREATED)
def admin_create_module(
    payload: ModuleCreate,
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    course = db.query(Course).filter(Course.id == payload.course_id, Course.deleted_at.is_(None)).first()
    if not course:
        raise HTTPException(status_code=404, detail="Course not found")
    mod = Module(
        course_id=course.id,
        title=payload.title.strip(),
        description=payload.description,
        order=payload.order,
    )
    db.add(mod)
    record_audit_log(db, actor=admin, action="course.module.create", target_type="course", target_id=course.id)
    db.commit()
    db.refresh(mod)
    return mod


@router.post("/lessons", response_model=LessonResponse, status_code=status.HTTP_201_CREATED)
def admin_create_lesson(
    payload: LessonCreate,
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    mod = db.query(Module).filter(Module.id == payload.module_id).first()
    if not mod:
        raise HTTPException(status_code=404, detail="Module not found")
    lesson = Lesson(
        module_id=mod.id,
        title=payload.title.strip(),
        content=payload.content,
        youtube_url=payload.youtube_url,
        youtube_video_id=payload.youtube_video_id,
        duration_minutes=payload.duration_minutes,
        order=payload.order,
        is_preview=payload.is_preview,
        notes=payload.notes,
    )
    db.add(lesson)
    record_audit_log(db, actor=admin, action="course.lesson.create", target_type="module", target_id=mod.id)
    db.commit()
    db.refresh(lesson)
    return lesson


@router.patch("/lessons/{lesson_id}", response_model=LessonResponse)
def admin_update_lesson(
    lesson_id: int,
    payload: LessonUpdate,
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    lesson = db.query(Lesson).filter(Lesson.id == lesson_id).first()
    if not lesson:
        raise HTTPException(status_code=404, detail="Lesson not found")
    for k, v in payload.model_dump(exclude_unset=True).items():
        setattr(lesson, k, v)
    record_audit_log(db, actor=admin, action="course.lesson.update", target_type="lesson", target_id=lesson.id)
    db.commit()
    db.refresh(lesson)
    return lesson


@router.delete("/lessons/{lesson_id}")
def admin_delete_lesson(
    lesson_id: int,
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    lesson = db.query(Lesson).filter(Lesson.id == lesson_id).first()
    if not lesson:
        raise HTTPException(status_code=404, detail="Lesson not found")
    db.delete(lesson)
    record_audit_log(db, actor=admin, action="course.lesson.delete", target_type="lesson", target_id=lesson_id)
    db.commit()
    return {"deleted": True, "lesson_id": lesson_id}


@router.get("/assignment-requests/mine", response_model=List[CourseAssignmentRequestResponse])
def list_my_assignment_requests(
    db: Session = Depends(get_db),
    teacher: User = Depends(get_current_user),
):
    if teacher.role != "teacher":
        raise HTTPException(status_code=403, detail="Teacher account required")
    rows = (
        db.query(CourseAssignmentRequest)
        .filter(CourseAssignmentRequest.teacher_id == teacher.id)
        .order_by(CourseAssignmentRequest.id.desc())
        .all()
    )
    out = []
    for r in rows:
        out.append(
            CourseAssignmentRequestResponse(
                id=r.id,
                teacher_id=r.teacher_id,
                teacher_name=teacher.full_name,
                course_id=r.course_id,
                course_title=r.course.title if r.course else None,
                reason=r.reason,
                status=r.status,
                review_note=r.review_note,
                created_at=r.created_at,
                reviewed_at=r.reviewed_at,
            )
        )
    return out


@router.post("/{course_id}/request-assignment", response_model=CourseAssignmentRequestResponse, status_code=status.HTTP_201_CREATED)
def teacher_request_course_assignment(
    course_id: int,
    payload: CourseAssignmentRequestCreate,
    db: Session = Depends(get_db),
    teacher: User = Depends(get_current_approved_teacher),
):
    course = db.query(Course).filter(Course.id == course_id, Course.deleted_at.is_(None)).first()
    if not course:
        raise HTTPException(status_code=404, detail="Course not found")
    if is_teacher_assigned_to_course(db, teacher.id, course_id):
        raise HTTPException(status_code=400, detail="You are already assigned to this course.")
    existing = (
        db.query(CourseAssignmentRequest)
        .filter(
            CourseAssignmentRequest.teacher_id == teacher.id,
            CourseAssignmentRequest.course_id == course_id,
            CourseAssignmentRequest.status == "pending",
        )
        .first()
    )
    if existing:
        return CourseAssignmentRequestResponse(
            id=existing.id,
            teacher_id=existing.teacher_id,
            teacher_name=teacher.full_name,
            course_id=existing.course_id,
            course_title=course.title,
            reason=existing.reason,
            status=existing.status,
            created_at=existing.created_at,
        )

    req = CourseAssignmentRequest(
        teacher_id=teacher.id,
        course_id=course_id,
        reason=(payload.reason or "").strip() or None,
        status="pending",
    )
    db.add(req)
    db.flush()

    admin_ids = [r[0] for r in db.query(User.id).filter(User.role == "admin", User.is_active == True, User.deleted_at.is_(None)).all()]
    dispatch_notification(
        db,
        user_ids=admin_ids,
        kind="course_assignment_request",
        title="Teacher Course Assignment Request",
        body=f"{teacher.full_name} requested assignment to {course.title}.",
        sender_id=teacher.id,
        reference_type="course_assignment_request",
        reference_id=req.id,
        commit=False,
    )
    db.commit()
    db.refresh(req)
    return CourseAssignmentRequestResponse(
        id=req.id,
        teacher_id=req.teacher_id,
        teacher_name=teacher.full_name,
        course_id=req.course_id,
        course_title=course.title,
        reason=req.reason,
        status=req.status,
        created_at=req.created_at,
    )


@router.post("/report-issue", status_code=status.HTTP_201_CREATED)
def report_content_issue(
    payload: ContentIssueReportCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    if payload.course_id is None and payload.video_id is None:
        raise HTTPException(status_code=400, detail="Either course_id or video_id is required.")
    rtype = "video_issue" if payload.video_id is not None else "course_issue"
    report = Report(
        reporter_id=current_user.id,
        report_type=rtype,
        course_id=payload.course_id,
        video_id=payload.video_id,
        reason=payload.reason.strip(),
        details=payload.details.strip() if payload.details else None,
        status="open",
    )
    db.add(report)
    db.flush()
    admin_ids = [r[0] for r in db.query(User.id).filter(User.role == "admin", User.is_active == True, User.deleted_at.is_(None)).all()]
    dispatch_notification(
        db,
        user_ids=admin_ids,
        kind="content_issue",
        title="Content Issue Reported",
        body=f"{current_user.full_name} reported a {rtype.replace('_', ' ')}: {report.reason}",
        sender_id=current_user.id,
        reference_type="report",
        reference_id=report.id,
        commit=False,
    )
    db.commit()
    db.refresh(report)
    return {"submitted": True, "report_id": report.id, "status": report.status}


@router.get("/{course_id}", response_model=CourseResponse)
def get_course_detail(
    course_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    course = db.query(Course).filter(Course.id == course_id).first()
    if not course or (course.deleted_at is not None and current_user.role != "admin"):
        raise HTTPException(status_code=404, detail="Course not found")

    if not course.is_published:
        is_assigned = current_user.role == "teacher" and is_teacher_approved(current_user) and is_teacher_assigned_to_course(db, current_user.id, course_id)
        if current_user.role != "admin" and not is_assigned:
            raise HTTPException(status_code=404, detail="Course not found")

    res = _serialize_course(db, course, current_user)
    all_lessons = [l for m in course.modules for l in m.lessons]
    if all_lessons:
        lesson_ids = [l.id for l in all_lessons]
        completed_count = db.query(LessonProgress).filter(
            LessonProgress.student_id == current_user.id,
            LessonProgress.lesson_id.in_(lesson_ids),
            LessonProgress.is_completed == True,
        ).count()
        res.progress_percentage = round((completed_count / len(all_lessons)) * 100, 1)
    return res


@router.get("/{course_id}/students")
def list_course_enrolled_students(
    course_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    require_course_teacher_or_admin(db, course_id, current_user)
    rows = (
        db.query(Enrollment, User)
        .join(User, User.id == Enrollment.student_id)
        .filter(
            Enrollment.course_id == course_id,
            Enrollment.status != "removed",
            User.deleted_at.is_(None),
        )
        .all()
    )
    return [
        {
            "student_id": u.id,
            "full_name": u.full_name,
            "username": u.username,
            "avatar_url": u.avatar_url,
            "institution": u.institution,
            "grade_or_year": u.grade_or_year,
            "department": u.department,
            "progress_percentage": round(float(e.progress_percentage or 0.0), 1),
            "is_completed": bool(e.is_completed),
            "enrolled_at": e.enrolled_at,
        }
        for e, u in rows
    ]


@router.post("/{course_id}/admin/enroll-student", response_model=EnrollmentResponse)
def admin_enroll_student(
    course_id: int,
    payload: AdminEnrollStudentRequest,
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    course = db.query(Course).filter(Course.id == course_id, Course.deleted_at.is_(None)).first()
    if not course:
        raise HTTPException(status_code=404, detail="Course not found")
    student = db.query(User).filter(User.id == payload.student_id, User.deleted_at.is_(None)).first()
    if not student or student.role != "student":
        raise HTTPException(status_code=400, detail="Valid student account required")

    existing = (
        db.query(Enrollment)
        .filter(Enrollment.course_id == course_id, Enrollment.student_id == student.id)
        .first()
    )
    if existing:
        existing.status = "active"
        existing.removed_at = None
        existing.assigned_by_admin_id = admin.id
        db.commit()
        db.refresh(existing)
        return existing

    enrollment = Enrollment(
        student_id=student.id,
        course_id=course_id,
        status="active",
        assigned_by_admin_id=admin.id,
    )
    course.enrollment_count = (course.enrollment_count or 0) + 1
    db.add(enrollment)
    record_audit_log(
        db,
        actor=admin,
        action="course.enroll_student",
        target_type="course",
        target_id=course_id,
        details={"student_id": student.id},
    )
    db.commit()
    db.refresh(enrollment)
    return enrollment


@router.delete("/{course_id}/admin/enroll-student/{student_id}")
def admin_remove_student(
    course_id: int,
    student_id: int,
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    enrollment = (
        db.query(Enrollment)
        .filter(Enrollment.course_id == course_id, Enrollment.student_id == student_id)
        .first()
    )
    if not enrollment:
        raise HTTPException(status_code=404, detail="Enrollment not found")
    enrollment.status = "removed"
    enrollment.removed_at = _utc_now()
    record_audit_log(
        db,
        actor=admin,
        action="course.remove_student",
        target_type="course",
        target_id=course_id,
        details={"student_id": student_id},
    )
    db.commit()
    return {"removed": True, "course_id": course_id, "student_id": student_id}


@router.post("/{course_id}/enroll", response_model=EnrollmentResponse)
def enroll_course(
    course_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    course = db.query(Course).filter(Course.id == course_id, Course.deleted_at.is_(None), Course.is_published == True).first()
    if not course:
        raise HTTPException(status_code=404, detail="Course not found")

    existing = (
        db.query(Enrollment)
        .filter(
            Enrollment.course_id == course_id,
            Enrollment.student_id == current_user.id,
            Enrollment.status != "removed",
        )
        .first()
    )
    if existing:
        return existing

    removed_prev = (
        db.query(Enrollment)
        .filter(Enrollment.course_id == course_id, Enrollment.student_id == current_user.id)
        .first()
    )
    if removed_prev:
        removed_prev.status = "active"
        removed_prev.removed_at = None
        db.commit()
        db.refresh(removed_prev)
        return removed_prev

    enrollment = Enrollment(student_id=current_user.id, course_id=course_id, status="active")
    course.enrollment_count = (course.enrollment_count or 0) + 1
    db.add(enrollment)
    db.commit()
    db.refresh(enrollment)
    return enrollment


@router.post("/lessons/{lesson_id}/progress")
def update_lesson_progress(
    lesson_id: int,
    progress_in: LessonProgressUpdate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    progress = db.query(LessonProgress).filter(
        LessonProgress.lesson_id == lesson_id,
        LessonProgress.student_id == current_user.id,
    ).first()

    if not progress:
        progress = LessonProgress(
            student_id=current_user.id,
            lesson_id=lesson_id,
            is_completed=progress_in.is_completed,
            watched_seconds=progress_in.watched_seconds,
            completed_at=_utc_now() if progress_in.is_completed else None,
        )
        db.add(progress)
    else:
        progress.is_completed = progress_in.is_completed
        progress.watched_seconds = progress_in.watched_seconds
        if progress_in.is_completed and not progress.completed_at:
            progress.completed_at = _utc_now()

    db.commit()
    return {"status": "success", "is_completed": progress.is_completed}
