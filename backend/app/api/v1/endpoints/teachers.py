import json
import os
import re
import uuid
from datetime import datetime, timezone
from typing import List, Optional

from PIL import Image
from fastapi import APIRouter, Depends, File, Form, HTTPException, UploadFile, status
from fastapi.responses import FileResponse
from sqlalchemy import func
from sqlalchemy.orm import Session

from app.api.deps import (
    get_current_user,
    get_teacher_assigned_course_ids,
    is_teacher_approved,
)
from app.core.config import settings
from app.database.session import get_db
from app.models.course import Course, CourseAssignment, Enrollment
from app.models.governance import CourseAssignmentRequest, Report
from app.models.messaging import ConversationParticipant, InAppNotification
from app.models.quiz import Quiz, QuizAttempt
from app.models.study_group import ScheduledSession, StudyGroup
from app.models.teacher import TeacherDocument, TeacherProfile, TeacherVerification
from app.models.user import User
from app.schemas.teacher import (
    TeacherAssignedCourseItem,
    TeacherDocumentResponse,
    TeacherPrivateProfileResponse,
    TeacherProfileUpdateRequest,
    TeacherPublicProfileResponse,
    TeacherResubmitRequest,
    TeacherVerificationResponse,
)
from app.services.audit_service import dispatch_notification, record_audit_log

router = APIRouter()

BASE_DIR = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
PRIVATE_TEACHER_DOCS_DIR = os.path.join(BASE_DIR, "private_uploads", "teacher_docs")
os.makedirs(PRIVATE_TEACHER_DOCS_DIR, exist_ok=True)

ALLOWED_TEACHER_DOC_EXTS = {".pdf", ".doc", ".docx", ".jpg", ".jpeg", ".png", ".webp"}
ALLOWED_PIL_FORMATS = {"JPEG", "PNG", "WEBP"}
ALLOWED_DOC_TYPES = {"cv", "qualification", "id_card", "public_cv"}


def _utc_now() -> datetime:
    return datetime.now(timezone.utc)


def _safe_json_list(raw: Optional[str], fallback: List[str]) -> List[str]:
    if not raw:
        return list(fallback)
    try:
        parsed = json.loads(raw)
        if isinstance(parsed, list):
            return [str(x).strip() for x in parsed if str(x).strip()]
    except Exception:
        pass
    return list(fallback)


def ensure_teacher_profile(db: Session, user: User) -> TeacherProfile:
    prof = db.query(TeacherProfile).filter(TeacherProfile.user_id == user.id).first()
    if prof:
        return prof
    subjects = [user.department] if user.department else []
    prof = TeacherProfile(
        user_id=user.id,
        professional_title=user.qualification or "Educator",
        bio=user.bio,
        institution=user.institution,
        department=user.department,
        teaching_subjects_json=json.dumps(subjects),
        experience_years=0,
        qualifications=user.qualification,
        languages_json=json.dumps(["English"]),
        is_public_profile_enabled=True,
    )
    db.add(prof)
    db.flush()
    return prof


def _serialize_doc(doc: TeacherDocument) -> TeacherDocumentResponse:
    return TeacherDocumentResponse(
        id=doc.id,
        doc_type=doc.doc_type,
        original_filename=doc.original_filename,
        mime_type=doc.mime_type,
        file_size=doc.file_size,
        is_public=bool(doc.is_public),
        download_url=f"{settings.API_V1_STR}/teachers/documents/{doc.id}/download",
        created_at=doc.created_at,
    )


def _serialize_verification(v: Optional[TeacherVerification]) -> Optional[TeacherVerificationResponse]:
    if not v:
        return None
    return TeacherVerificationResponse(
        id=v.id,
        user_id=v.user_id,
        status=v.status,
        submission_count=v.submission_count,
        submitted_at=v.submitted_at,
        reviewed_at=v.reviewed_at,
        reviewer_id=v.reviewer_id,
        rejection_reason=v.rejection_reason,
        admin_notes=v.admin_notes,
    )


def _assigned_courses_for_teacher(db: Session, teacher_id: int) -> List[TeacherAssignedCourseItem]:
    course_ids = get_teacher_assigned_course_ids(db, teacher_id)
    if not course_ids:
        return []
    courses = (
        db.query(Course)
        .filter(Course.id.in_(course_ids), Course.deleted_at.is_(None))
        .order_by(Course.id.asc())
        .all()
    )
    assignments = {
        a.course_id: a.role_in_course
        for a in db.query(CourseAssignment)
        .filter(CourseAssignment.teacher_id == teacher_id, CourseAssignment.is_active == True)
        .all()
    }
    items: List[TeacherAssignedCourseItem] = []
    for c in courses:
        enrolled_cnt = (
            db.query(Enrollment)
            .filter(Enrollment.course_id == c.id, Enrollment.status != "removed")
            .count()
        )
        items.append(
            TeacherAssignedCourseItem(
                id=c.id,
                title=c.title,
                level=c.level,
                grade_level=c.grade_level,
                role_in_course=assignments.get(c.id, "primary" if c.teacher_id == teacher_id else "co_teacher"),
                is_published=bool(c.is_published),
                enrolled_students_count=enrolled_cnt,
            )
        )
    return items


def build_teacher_private_profile(db: Session, user: User) -> TeacherPrivateProfileResponse:
    prof = ensure_teacher_profile(db, user)
    latest_verif = (
        db.query(TeacherVerification)
        .filter(TeacherVerification.user_id == user.id)
        .order_by(TeacherVerification.id.desc())
        .first()
    )
    docs = (
        db.query(TeacherDocument)
        .filter(TeacherDocument.user_id == user.id, TeacherDocument.deleted_at.is_(None))
        .order_by(TeacherDocument.id.desc())
        .all()
    )
    return TeacherPrivateProfileResponse(
        user_id=user.id,
        email=user.email,
        full_name=user.full_name,
        username=user.username,
        phone=user.phone,
        avatar_url=user.avatar_url,
        verification_status=user.verification_status or "PENDING",
        professional_title=prof.professional_title,
        bio=prof.bio if prof.bio is not None else user.bio,
        institution=prof.institution or user.institution,
        department=prof.department or user.department,
        teaching_subjects=_safe_json_list(prof.teaching_subjects_json, []),
        experience_years=prof.experience_years or 0,
        qualifications=prof.qualifications or user.qualification,
        languages=_safe_json_list(prof.languages_json, ["English"]),
        is_public_profile_enabled=bool(prof.is_public_profile_enabled),
        public_cv_document_id=prof.public_cv_document_id,
        latest_verification=_serialize_verification(latest_verif),
        documents=[_serialize_doc(d) for d in docs],
        assigned_courses=_assigned_courses_for_teacher(db, user.id),
    )


def _require_teacher_role(user: User) -> None:
    if user.role != "teacher":
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Teacher role required.")


@router.get("/me/profile", response_model=TeacherPrivateProfileResponse)
def get_my_teacher_profile(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    _require_teacher_role(current_user)
    resp = build_teacher_private_profile(db, current_user)
    db.commit()
    return resp


@router.put("/me/profile", response_model=TeacherPrivateProfileResponse)
def update_my_teacher_profile(
    payload: TeacherProfileUpdateRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    _require_teacher_role(current_user)
    prof = ensure_teacher_profile(db, current_user)

    if payload.username is not None:
        taken = (
            db.query(User)
            .filter(func.lower(User.username) == payload.username, User.id != current_user.id)
            .first()
        )
        if taken:
            raise HTTPException(status_code=400, detail="That username is already taken.")
        current_user.username = payload.username

    if payload.full_name is not None and payload.full_name.strip():
        current_user.full_name = payload.full_name.strip()
    if payload.phone is not None:
        current_user.phone = payload.phone.strip() or None
    if payload.institution is not None:
        inst = payload.institution.strip() or None
        current_user.institution = inst
        prof.institution = inst
    if payload.department is not None:
        dept = payload.department.strip() or None
        current_user.department = dept
        prof.department = dept
    if payload.qualifications is not None:
        qual = payload.qualifications.strip() or None
        current_user.qualification = qual
        prof.qualifications = qual
    if payload.bio is not None:
        bio = payload.bio.strip() or None
        current_user.bio = bio
        prof.bio = bio
    if payload.professional_title is not None:
        prof.professional_title = payload.professional_title.strip() or None
    if payload.teaching_subjects is not None:
        cleaned = [s.strip() for s in payload.teaching_subjects if s and s.strip()]
        prof.teaching_subjects_json = json.dumps(cleaned)
    if payload.experience_years is not None:
        prof.experience_years = payload.experience_years
    if payload.languages is not None:
        cleaned_langs = [l.strip() for l in payload.languages if l and l.strip()]
        prof.languages_json = json.dumps(cleaned_langs or ["English"])
    if payload.is_public_profile_enabled is not None:
        prof.is_public_profile_enabled = payload.is_public_profile_enabled

    prof.updated_at = _utc_now()
    current_user.updated_at = _utc_now()
    db.commit()
    return build_teacher_private_profile(db, current_user)


@router.post("/me/documents", response_model=TeacherDocumentResponse, status_code=status.HTTP_201_CREATED)
async def upload_teacher_document(
    file: UploadFile = File(...),
    doc_type: str = Form("cv"),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    _require_teacher_role(current_user)
    dtype = (doc_type or "cv").strip().lower()
    if dtype not in ALLOWED_DOC_TYPES:
        raise HTTPException(
            status_code=400,
            detail="Unsupported document type. Allowed: cv, qualification, id_card, public_cv.",
        )

    original_name = os.path.basename(file.filename or "document")
    _, ext = os.path.splitext(original_name.lower())
    if ext not in ALLOWED_TEACHER_DOC_EXTS:
        raise HTTPException(
            status_code=400,
            detail="Unsupported file format. Allowed: PDF, DOC, DOCX, JPG, PNG, WEBP.",
        )

    max_bytes = settings.TEACHER_DOC_MAX_BYTES
    raw_bytes = await file.read(max_bytes + 1)
    size = len(raw_bytes)
    if size == 0:
        raise HTTPException(status_code=400, detail="Uploaded file is empty.")
    if size > max_bytes:
        raise HTTPException(status_code=413, detail=f"File exceeds the {max_bytes // (1024 * 1024)} MB upload limit.")

    # Basic content magic validation
    if ext == ".pdf" and not raw_bytes.startswith(b"%PDF-"):
        raise HTTPException(status_code=400, detail="Invalid PDF file header.")

    stored_filename = f"t{current_user.id}_{uuid.uuid4().hex}{ext}"
    stored_path = os.path.join(PRIVATE_TEACHER_DOCS_DIR, stored_filename)
    with open(stored_path, "wb") as f:
        f.write(raw_bytes)

    if ext in {".jpg", ".jpeg", ".png", ".webp"}:
        try:
            with Image.open(stored_path) as img:
                img.verify()
                if img.format not in ALLOWED_PIL_FORMATS:
                    raise ValueError("Invalid image format")
        except Exception:
            if os.path.exists(stored_path):
                os.remove(stored_path)
            raise HTTPException(status_code=400, detail="Uploaded image is corrupted or invalid.")

    latest_verif = (
        db.query(TeacherVerification)
        .filter(TeacherVerification.user_id == current_user.id)
        .order_by(TeacherVerification.id.desc())
        .first()
    )
    is_public = dtype == "public_cv"
    mime_map = {
        ".pdf": "application/pdf",
        ".doc": "application/msword",
        ".docx": "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
        ".jpg": "image/jpeg",
        ".jpeg": "image/jpeg",
        ".png": "image/png",
        ".webp": "image/webp",
    }

    doc = TeacherDocument(
        user_id=current_user.id,
        verification_id=latest_verif.id if latest_verif and not is_public else None,
        doc_type=dtype,
        original_filename=original_name,
        stored_filename=stored_filename,
        mime_type=file.content_type or mime_map.get(ext, "application/octet-stream"),
        file_size=size,
        storage_location=stored_path,
        is_public=is_public,
    )
    db.add(doc)
    db.flush()

    prof = ensure_teacher_profile(db, current_user)
    if is_public:
        prof.public_cv_document_id = doc.id

    record_audit_log(
        db,
        actor=current_user,
        action="teacher.document.upload",
        target_type="teacher_document",
        target_id=doc.id,
        details={"doc_type": dtype, "is_public": is_public},
    )
    db.commit()
    db.refresh(doc)
    return _serialize_doc(doc)


@router.get("/documents/{doc_id}/download")
def download_teacher_document(
    doc_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    doc = (
        db.query(TeacherDocument)
        .filter(TeacherDocument.id == doc_id, TeacherDocument.deleted_at.is_(None))
        .first()
    )
    if not doc:
        raise HTTPException(status_code=404, detail="Document not found.")

    # Strict private storage check: private verification CVs/docs ONLY for owner or Admin
    is_owner = doc.user_id == current_user.id
    is_admin = current_user.role == "admin"
    is_explicit_public_cv = bool(doc.is_public) and doc.doc_type == "public_cv"
    if not (is_owner or is_admin or is_explicit_public_cv):
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Private teacher verification documents cannot be accessed by unauthorized users.",
        )

    if not doc.storage_location or not os.path.isfile(doc.storage_location):
        raise HTTPException(status_code=404, detail="Stored document file not found.")

    return FileResponse(
        path=doc.storage_location,
        media_type=doc.mime_type or "application/octet-stream",
        filename=os.path.basename(doc.original_filename or doc.stored_filename),
    )


@router.delete("/me/documents/{doc_id}")
def delete_my_teacher_document(
    doc_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    _require_teacher_role(current_user)
    doc = (
        db.query(TeacherDocument)
        .filter(
            TeacherDocument.id == doc_id,
            TeacherDocument.user_id == current_user.id,
            TeacherDocument.deleted_at.is_(None),
        )
        .first()
    )
    if not doc:
        raise HTTPException(status_code=404, detail="Document not found.")
    doc.deleted_at = _utc_now()
    prof = db.query(TeacherProfile).filter(TeacherProfile.user_id == current_user.id).first()
    if prof and prof.public_cv_document_id == doc.id:
        prof.public_cv_document_id = None
    db.commit()
    return {"deleted": True, "id": doc_id}


@router.post("/me/resubmit", response_model=TeacherPrivateProfileResponse)
def resubmit_teacher_verification(
    payload: TeacherResubmitRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    _require_teacher_role(current_user)
    if (current_user.verification_status or "").upper() == "APPROVED":
        raise HTTPException(status_code=400, detail="Your teacher account is already approved.")

    prof = ensure_teacher_profile(db, current_user)
    last_verif = (
        db.query(TeacherVerification)
        .filter(TeacherVerification.user_id == current_user.id)
        .order_by(TeacherVerification.id.desc())
        .first()
    )
    next_count = (last_verif.submission_count + 1) if last_verif else 1
    snapshot = {
        "full_name": current_user.full_name,
        "username": current_user.username,
        "institution": prof.institution or current_user.institution,
        "department": prof.department or current_user.department,
        "subjects": _safe_json_list(prof.teaching_subjects_json, []),
        "qualifications": prof.qualifications or current_user.qualification,
        "note": payload.note,
    }
    verif = TeacherVerification(
        user_id=current_user.id,
        status="PENDING",
        submission_count=next_count,
        snapshot_json=json.dumps(snapshot),
    )
    db.add(verif)
    db.flush()

    # Attach latest private verification docs to this submission
    db.query(TeacherDocument).filter(
        TeacherDocument.user_id == current_user.id,
        TeacherDocument.deleted_at.is_(None),
        TeacherDocument.is_public == False,
    ).update({TeacherDocument.verification_id: verif.id}, synchronize_session=False)

    current_user.verification_status = "PENDING"
    record_audit_log(
        db,
        actor=current_user,
        action="teacher.verification.resubmit",
        target_type="teacher_verification",
        target_id=verif.id,
        decision="PENDING",
        reason=payload.note,
    )

    admin_ids = [r[0] for r in db.query(User.id).filter(User.role == "admin", User.is_active == True, User.deleted_at.is_(None)).all()]
    dispatch_notification(
        db,
        user_ids=admin_ids,
        kind="teacher_application",
        title="Teacher Application Resubmitted",
        body=f"{current_user.full_name} resubmitted teacher verification for review.",
        sender_id=current_user.id,
        reference_type="teacher_verification",
        reference_id=verif.id,
        commit=False,
    )
    db.commit()
    return build_teacher_private_profile(db, current_user)


@router.get("/me/dashboard")
def get_teacher_dashboard(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    _require_teacher_role(current_user)
    prof = ensure_teacher_profile(db, current_user)
    v_status = (current_user.verification_status or "PENDING").upper()
    latest_verif = (
        db.query(TeacherVerification)
        .filter(TeacherVerification.user_id == current_user.id)
        .order_by(TeacherVerification.id.desc())
        .first()
    )

    assigned_courses = _assigned_courses_for_teacher(db, current_user.id) if v_status == "APPROVED" else []
    assigned_course_ids = [c.id for c in assigned_courses]

    enrolled_students_list = []
    if assigned_course_ids:
        enroll_rows = (
            db.query(Enrollment, User, Course)
            .join(User, User.id == Enrollment.student_id)
            .join(Course, Course.id == Enrollment.course_id)
            .filter(
                Enrollment.course_id.in_(assigned_course_ids),
                Enrollment.status != "removed",
                User.deleted_at.is_(None),
            )
            .all()
        )
        for e, u, c in enroll_rows:
            enrolled_students_list.append(
                {
                    "student_id": u.id,
                    "full_name": u.full_name,
                    "username": u.username,
                    "avatar_url": u.avatar_url,
                    "course_id": c.id,
                    "course_title": c.title,
                    "progress_percentage": round(float(e.progress_percentage or 0.0), 1),
                    "is_completed": bool(e.is_completed),
                }
            )

    groups = (
        db.query(StudyGroup)
        .filter(StudyGroup.owner_teacher_id == current_user.id, StudyGroup.deleted_at.is_(None))
        .all()
        if v_status == "APPROVED"
        else []
    )

    upcoming_sessions = (
        db.query(ScheduledSession)
        .filter(ScheduledSession.teacher_id == current_user.id, ScheduledSession.status.in_(["scheduled", "live"]))
        .order_by(ScheduledSession.scheduled_start.asc())
        .limit(20)
        .all()
        if v_status == "APPROVED"
        else []
    )

    teacher_quizzes = (
        db.query(Quiz)
        .filter(
            Quiz.deleted_at.is_(None),
            (Quiz.created_by_teacher_id == current_user.id)
            | (Quiz.course_id.in_(assigned_course_ids) if assigned_course_ids else False),
        )
        .order_by(Quiz.id.desc())
        .all()
        if v_status == "APPROVED"
        else []
    )
    quiz_ids = [q.id for q in teacher_quizzes]
    grading_tasks = []
    if quiz_ids:
        attempt_rows = (
            db.query(QuizAttempt, User, Quiz)
            .join(User, User.id == QuizAttempt.student_id)
            .join(Quiz, Quiz.id == QuizAttempt.quiz_id)
            .filter(QuizAttempt.quiz_id.in_(quiz_ids))
            .order_by(QuizAttempt.id.desc())
            .limit(30)
            .all()
        )
        for att, stu, qz in attempt_rows:
            grading_tasks.append(
                {
                    "attempt_id": att.id,
                    "quiz_id": qz.id,
                    "quiz_title": qz.title,
                    "student_id": stu.id,
                    "student_name": stu.full_name,
                    "score": att.score,
                    "max_score": att.max_score,
                    "percentage": att.percentage,
                    "status": att.status,
                    "submitted_at": att.submitted_at,
                }
            )

    unread_messages = sum(
        p.unread_count or 0
        for p in db.query(ConversationParticipant)
        .filter(
            ConversationParticipant.user_id == current_user.id,
            ConversationParticipant.request_status == "accepted",
            ConversationParticipant.is_deleted_for_user == False,
        )
        .all()
    )
    unread_notifications = (
        db.query(InAppNotification)
        .filter(InAppNotification.user_id == current_user.id, InAppNotification.is_read == False)
        .count()
    )

    assignment_reqs = (
        db.query(CourseAssignmentRequest)
        .filter(CourseAssignmentRequest.teacher_id == current_user.id)
        .order_by(CourseAssignmentRequest.id.desc())
        .all()
    )

    docs_count = (
        db.query(TeacherDocument)
        .filter(TeacherDocument.user_id == current_user.id, TeacherDocument.deleted_at.is_(None))
        .count()
    )

    avg_quiz_score = 0.0
    if grading_tasks:
        avg_quiz_score = round(sum(float(g["percentage"] or 0.0) for g in grading_tasks) / len(grading_tasks), 1)

    db.commit()
    return {
        "verification_status": v_status,
        "is_approved": v_status == "APPROVED",
        "rejection_reason": latest_verif.rejection_reason if latest_verif else None,
        "submission_count": latest_verif.submission_count if latest_verif else 0,
        "documents_count": docs_count,
        "profile": {
            "user_id": current_user.id,
            "full_name": current_user.full_name,
            "username": current_user.username,
            "avatar_url": current_user.avatar_url,
            "professional_title": prof.professional_title,
            "bio": prof.bio,
            "institution": prof.institution or current_user.institution,
            "department": prof.department or current_user.department,
            "teaching_subjects": _safe_json_list(prof.teaching_subjects_json, []),
            "qualifications": prof.qualifications or current_user.qualification,
            "experience_years": prof.experience_years or 0,
            "languages": _safe_json_list(prof.languages_json, ["English"]),
        },
        "assigned_courses": [c.model_dump() for c in assigned_courses],
        "enrolled_students": enrolled_students_list,
        "unique_students_count": len({s["student_id"] for s in enrolled_students_list}),
        "study_groups": [
            {
                "id": g.id,
                "conversation_id": g.conversation_id,
                "name": g.name,
                "description": g.description,
                "course_id": g.course_id,
                "status": g.status,
            }
            for g in groups
        ],
        "upcoming_sessions": [
            {
                "id": s.id,
                "title": s.title,
                "description": s.description,
                "course_id": s.course_id,
                "group_id": s.group_id,
                "scheduled_start": s.scheduled_start,
                "duration_minutes": s.duration_minutes,
                "status": s.status,
            }
            for s in upcoming_sessions
        ],
        "quizzes": [
            {
                "id": q.id,
                "title": q.title,
                "course_id": q.course_id,
                "status": q.status,
                "is_published": q.is_published,
                "is_ai_generated": q.is_ai_generated,
                "questions_count": len(q.questions),
            }
            for q in teacher_quizzes
        ],
        "grading_tasks": grading_tasks,
        "pending_reviews_count": sum(1 for g in grading_tasks if g["status"] == "needs_review"),
        "unread_messages_count": unread_messages,
        "unread_notifications_count": unread_notifications,
        "assignment_requests": [
            {
                "id": r.id,
                "course_id": r.course_id,
                "course_title": r.course.title if r.course else None,
                "status": r.status,
                "reason": r.reason,
                "review_note": r.review_note,
            }
            for r in assignment_reqs
        ],
        "analytics": {
            "assigned_courses_count": len(assigned_courses),
            "enrolled_students_count": len({s["student_id"] for s in enrolled_students_list}),
            "study_groups_count": len(groups),
            "quizzes_count": len(teacher_quizzes),
            "average_student_quiz_score": avg_quiz_score,
        },
    }


@router.get("/{teacher_id}/public-profile", response_model=TeacherPublicProfileResponse)
def get_public_teacher_profile(
    teacher_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """
    Student-safe teacher profile view.
    NEVER exposes email, phone, private CV, or verification documents.
    """
    teacher = (
        db.query(User)
        .filter(
            User.id == teacher_id,
            User.role == "teacher",
            User.is_active == True,
            User.deleted_at.is_(None),
        )
        .first()
    )
    if not teacher:
        raise HTTPException(status_code=404, detail="Teacher not found.")
    prof = ensure_teacher_profile(db, teacher)

    if current_user.id != teacher.id and current_user.role != "admin":
        if not prof.is_public_profile_enabled or not is_teacher_approved(teacher):
            raise HTTPException(status_code=404, detail="Teacher profile is not publicly available.")

    public_cv_url: Optional[str] = None
    if prof.public_cv_document_id:
        pub_doc = (
            db.query(TeacherDocument)
            .filter(
                TeacherDocument.id == prof.public_cv_document_id,
                TeacherDocument.user_id == teacher.id,
                TeacherDocument.is_public == True,
                TeacherDocument.doc_type == "public_cv",
                TeacherDocument.deleted_at.is_(None),
            )
            .first()
        )
        if pub_doc:
            public_cv_url = f"{settings.API_V1_STR}/teachers/documents/{pub_doc.id}/download"

    db.commit()
    return TeacherPublicProfileResponse(
        user_id=teacher.id,
        full_name=teacher.full_name,
        username=teacher.username,
        avatar_url=teacher.avatar_url,
        professional_title=prof.professional_title,
        bio=prof.bio if prof.bio is not None else teacher.bio,
        institution=prof.institution or teacher.institution,
        department=prof.department or teacher.department,
        teaching_subjects=_safe_json_list(prof.teaching_subjects_json, []),
        experience_years=prof.experience_years or 0,
        qualifications=prof.qualifications or teacher.qualification,
        languages=_safe_json_list(prof.languages_json, ["English"]),
        is_verified_teacher=is_teacher_approved(teacher),
        verification_status=teacher.verification_status or "PENDING",
        public_cv_download_url=public_cv_url,
        assigned_courses=_assigned_courses_for_teacher(db, teacher.id),
    )
