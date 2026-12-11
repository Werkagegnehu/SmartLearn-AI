import json
import os
from datetime import datetime, timezone
from typing import Optional

from fastapi import APIRouter, Depends, HTTPException, Query, status
from pydantic import BaseModel, Field
from sqlalchemy import or_
from sqlalchemy.orm import Session

from app.api.deps import get_current_active_admin
from app.core.config import settings
from app.database.session import engine, get_db
from app.models.course import Course, CourseAssignment
from app.models.governance import AuditLog, CourseAssignmentRequest, Report
from app.models.library import Resource
from app.models.messaging import AbuseReport
from app.models.quiz import Quiz
from app.models.study_group import StudyGroup
from app.models.teacher import TeacherDocument, TeacherVerification
from app.models.user import User
from app.models.video import Video
from app.schemas.teacher import TeacherVerificationDecisionRequest
from app.services.audit_service import dispatch_notification, record_audit_log

router = APIRouter()


def _utc_now() -> datetime:
    return datetime.now(timezone.utc)


class SuspendUserRequest(BaseModel):
    is_suspended: bool
    reason: Optional[str] = Field(default=None, max_length=500)


class AssignmentRequestDecision(BaseModel):
    decision: str  # approve, reject
    review_note: Optional[str] = Field(default=None, max_length=500)


class ReportResolutionRequest(BaseModel):
    status: str = "resolved"  # investigating, resolved, dismissed
    resolution_note: Optional[str] = Field(default=None, max_length=1000)


class AdminGroupStatusUpdate(BaseModel):
    status: str  # active, suspended, archived


class AdminBroadcastNotification(BaseModel):
    title: str = Field(..., min_length=2, max_length=140)
    body: str = Field(..., min_length=2, max_length=1000)
    target_role: Optional[str] = None  # None = all active users, or student/teacher


@router.get("/overview")
def get_admin_overview(
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    total_users = db.query(User).filter(User.deleted_at.is_(None)).count()
    students_count = db.query(User).filter(User.role == "student", User.deleted_at.is_(None)).count()
    teachers_count = db.query(User).filter(User.role == "teacher", User.deleted_at.is_(None)).count()
    pending_teachers = db.query(User).filter(
        User.role == "teacher", User.verification_status == "PENDING", User.deleted_at.is_(None)
    ).count()
    approved_teachers = db.query(User).filter(
        User.role == "teacher", User.verification_status == "APPROVED", User.deleted_at.is_(None)
    ).count()
    rejected_teachers = db.query(User).filter(
        User.role == "teacher", User.verification_status == "REJECTED", User.deleted_at.is_(None)
    ).count()
    suspended_users = db.query(User).filter(User.is_suspended == True, User.deleted_at.is_(None)).count()

    courses_count = db.query(Course).filter(Course.deleted_at.is_(None)).count()
    published_courses = db.query(Course).filter(Course.deleted_at.is_(None), Course.is_published == True).count()
    videos_count = db.query(Video).filter(Video.deleted_at.is_(None)).count()
    resources_count = db.query(Resource).count()
    groups_count = db.query(StudyGroup).filter(StudyGroup.deleted_at.is_(None)).count()
    quizzes_count = db.query(Quiz).filter(Quiz.deleted_at.is_(None)).count()
    open_reports = db.query(Report).filter(Report.status.in_(["open", "investigating"])).count()
    open_abuse_reports = db.query(AbuseReport).filter(AbuseReport.status == "open").count()
    pending_assignments = db.query(CourseAssignmentRequest).filter(CourseAssignmentRequest.status == "pending").count()

    return {
        "database_engine": "PostgreSQL" if not str(engine.url).startswith("sqlite") else "SQLite",
        "users": {
            "total": total_users,
            "students": students_count,
            "teachers": teachers_count,
            "pending_teachers": pending_teachers,
            "approved_teachers": approved_teachers,
            "rejected_teachers": rejected_teachers,
            "suspended": suspended_users,
        },
        "content": {
            "courses_total": courses_count,
            "courses_published": published_courses,
            "videos_total": videos_count,
            "library_resources_total": resources_count,
            "study_groups_total": groups_count,
            "quizzes_total": quizzes_count,
        },
        "pending_actions": {
            "teacher_verifications": pending_teachers,
            "open_reports": open_reports + open_abuse_reports,
            "course_assignment_requests": pending_assignments,
        },
        "ai_providers": get_admin_ai_status(admin=admin),
    }


@router.get("/ai-status")
def get_admin_ai_status(admin: User = Depends(get_current_active_admin)):
    return {
        "default_provider": os.getenv("AI_PROVIDER", settings.DEFAULT_AI_PROVIDER),
        "providers": [
            {
                "id": "openrouter",
                "name": "OpenRouter (GPT-4o, Claude, DeepSeek)",
                "configured": bool((os.getenv("OPENROUTER_API_KEY") or "").strip()),
                "model": os.getenv("OPENROUTER_MODEL", "openai/gpt-4o"),
            },
            {
                "id": "openai",
                "name": "OpenAI Direct",
                "configured": bool((os.getenv("OPENAI_API_KEY") or settings.OPENAI_API_KEY or "").strip()),
            },
            {
                "id": "gemini",
                "name": "Google Gemini",
                "configured": bool((os.getenv("GEMINI_API_KEY") or settings.GEMINI_API_KEY or "").strip()),
            },
            {
                "id": "claude",
                "name": "Anthropic Claude",
                "configured": bool((os.getenv("ANTHROPIC_API_KEY") or settings.ANTHROPIC_API_KEY or "").strip()),
            },
        ],
    }


@router.get("/users")
def list_users_admin(
    role: Optional[str] = None,
    verification_status: Optional[str] = None,
    is_suspended: Optional[bool] = None,
    include_deleted: bool = False,
    search: Optional[str] = None,
    limit: int = Query(50, ge=1, le=200),
    offset: int = Query(0, ge=0),
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    q = db.query(User)
    if not include_deleted:
        q = q.filter(User.deleted_at.is_(None))
    if role and role != "all":
        q = q.filter(User.role == role)
    if verification_status and verification_status != "all":
        q = q.filter(User.verification_status == verification_status.upper())
    if is_suspended is not None:
        q = q.filter(User.is_suspended == is_suspended)
    if search and search.strip():
        pat = f"%{search.strip()}%"
        q = q.filter(or_(User.full_name.ilike(pat), User.email.ilike(pat), User.username.ilike(pat)))

    total = q.count()
    rows = q.order_by(User.id.desc()).offset(offset).limit(limit).all()
    return {
        "total": total,
        "items": [
            {
                "id": u.id,
                "email": u.email,
                "username": u.username,
                "full_name": u.full_name,
                "role": u.role,
                "institution": u.institution,
                "department": u.department,
                "qualification": u.qualification,
                "is_active": bool(u.is_active),
                "is_verified": bool(u.is_verified),
                "is_suspended": bool(u.is_suspended),
                "suspension_reason": u.suspension_reason,
                "verification_status": u.verification_status,
                "deleted_at": u.deleted_at,
                "created_at": u.created_at,
            }
            for u in rows
        ],
    }


@router.post("/users/{user_id}/suspend")
def suspend_or_restore_user_account(
    user_id: int,
    payload: SuspendUserRequest,
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    if user_id == admin.id:
        raise HTTPException(status_code=400, detail="Administrators cannot suspend their own account.")
    user = db.query(User).filter(User.id == user_id).first()
    if not user:
        raise HTTPException(status_code=404, detail="User not found")
    if payload.is_suspended and not (payload.reason or "").strip():
        raise HTTPException(status_code=400, detail="A suspension reason is required.")

    user.is_suspended = payload.is_suspended
    user.suspension_reason = payload.reason.strip() if payload.is_suspended and payload.reason else None
    user.token_version = (user.token_version or 1) + 1
    record_audit_log(
        db,
        actor=admin,
        action="user.suspend" if payload.is_suspended else "user.unsuspend",
        target_type="user",
        target_id=user.id,
        decision="suspended" if payload.is_suspended else "active",
        reason=user.suspension_reason,
    )
    if not payload.is_suspended:
        dispatch_notification(
            db,
            user_ids=[user.id],
            kind="account_status",
            title="Account Reactivated",
            body="Your SmartLearn AI account suspension has been lifted.",
            sender_id=admin.id,
            commit=False,
        )
    db.commit()
    return {"user_id": user.id, "is_suspended": user.is_suspended, "suspension_reason": user.suspension_reason}


@router.delete("/users/{user_id}")
def soft_delete_user(
    user_id: int,
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    if user_id == admin.id:
        raise HTTPException(status_code=400, detail="Administrators cannot delete their own account.")
    user = db.query(User).filter(User.id == user_id).first()
    if not user:
        raise HTTPException(status_code=404, detail="User not found")
    user.deleted_at = _utc_now()
    user.is_active = False
    user.token_version = (user.token_version or 1) + 1
    record_audit_log(db, actor=admin, action="user.soft_delete", target_type="user", target_id=user.id)
    db.commit()
    return {"deleted": True, "user_id": user.id}


@router.post("/users/{user_id}/restore")
def restore_user(
    user_id: int,
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    user = db.query(User).filter(User.id == user_id).first()
    if not user:
        raise HTTPException(status_code=404, detail="User not found")
    user.deleted_at = None
    user.is_active = True
    record_audit_log(db, actor=admin, action="user.restore", target_type="user", target_id=user.id)
    db.commit()
    return {"restored": True, "user_id": user.id}


@router.get("/teacher-verifications")
def list_teacher_verifications(
    status_filter: str = Query("PENDING", alias="status"),
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    q = db.query(User).filter(User.role == "teacher", User.deleted_at.is_(None))
    st = status_filter.strip().upper()
    if st != "ALL":
        q = q.filter(User.verification_status == st)
    teachers = q.order_by(User.created_at.desc()).all()

    out = []
    for t in teachers:
        latest_v = (
            db.query(TeacherVerification)
            .filter(TeacherVerification.user_id == t.id)
            .order_by(TeacherVerification.id.desc())
            .first()
        )
        docs = (
            db.query(TeacherDocument)
            .filter(TeacherDocument.user_id == t.id, TeacherDocument.deleted_at.is_(None))
            .order_by(TeacherDocument.id.desc())
            .all()
        )
        out.append(
            {
                "user_id": t.id,
                "full_name": t.full_name,
                "email": t.email,
                "username": t.username,
                "phone": t.phone,
                "institution": t.institution,
                "department": t.department,
                "qualification": t.qualification,
                "bio": t.bio,
                "education_level": t.education_level,
                "grade_or_year": t.grade_or_year,
                "learning_goals": t.learning_goals,
                "avatar_url": t.avatar_url,
                "created_at": t.created_at,
                "verification_status": t.verification_status,
                "verification_id": latest_v.id if latest_v else None,
                "submission_count": latest_v.submission_count if latest_v else 1,
                "submitted_at": latest_v.submitted_at if latest_v else t.created_at,
                "reviewed_at": latest_v.reviewed_at if latest_v else None,
                "rejection_reason": latest_v.rejection_reason if latest_v else None,
                "admin_notes": latest_v.admin_notes if latest_v else None,
                "documents": [
                    {
                        "id": d.id,
                        "doc_type": d.doc_type,
                        "original_filename": d.original_filename,
                        "mime_type": d.mime_type,
                        "file_size": d.file_size,
                        "download_url": f"{settings.API_V1_STR}/teachers/documents/{d.id}/download",
                    }
                    for d in docs
                ],
            }
        )
    return out


@router.get("/teacher-verifications/{user_id}")
def get_teacher_verification_details(
    user_id: int,
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    t = db.query(User).filter(User.id == user_id, User.role == "teacher", User.deleted_at.is_(None)).first()
    if not t:
        raise HTTPException(status_code=404, detail="Teacher not found")
    latest_v = (
        db.query(TeacherVerification)
        .filter(TeacherVerification.user_id == t.id)
        .order_by(TeacherVerification.id.desc())
        .first()
    )
    docs = (
        db.query(TeacherDocument)
        .filter(TeacherDocument.user_id == t.id, TeacherDocument.deleted_at.is_(None))
        .order_by(TeacherDocument.id.desc())
        .all()
    )
    return {
        "user_id": t.id,
        "full_name": t.full_name,
        "email": t.email,
        "username": t.username,
        "phone": t.phone,
        "institution": t.institution,
        "department": t.department,
        "qualification": t.qualification,
        "bio": t.bio,
        "education_level": t.education_level,
        "grade_or_year": t.grade_or_year,
        "learning_goals": t.learning_goals,
        "avatar_url": t.avatar_url,
        "created_at": t.created_at,
        "verification_status": t.verification_status,
        "verification_id": latest_v.id if latest_v else None,
        "submission_count": latest_v.submission_count if latest_v else 1,
        "submitted_at": latest_v.submitted_at if latest_v else t.created_at,
        "reviewed_at": latest_v.reviewed_at if latest_v else None,
        "rejection_reason": latest_v.rejection_reason if latest_v else None,
        "admin_notes": latest_v.admin_notes if latest_v else None,
        "documents": [
            {
                "id": d.id,
                "doc_type": d.doc_type,
                "original_filename": d.original_filename,
                "mime_type": d.mime_type,
                "file_size": d.file_size,
                "download_url": f"{settings.API_V1_STR}/teachers/documents/{d.id}/download",
            }
            for d in docs
        ],
    }


@router.post("/teacher-verifications/{user_id}/approve")
def approve_teacher_verification(
    user_id: int,
    payload: TeacherVerificationDecisionRequest = TeacherVerificationDecisionRequest(),
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    teacher = db.query(User).filter(User.id == user_id, User.role == "teacher", User.deleted_at.is_(None)).first()
    if not teacher:
        raise HTTPException(status_code=404, detail="Teacher application not found")

    now = _utc_now()
    teacher.verification_status = "APPROVED"
    latest_v = (
        db.query(TeacherVerification)
        .filter(TeacherVerification.user_id == teacher.id)
        .order_by(TeacherVerification.id.desc())
        .first()
    )
    if not latest_v:
        latest_v = TeacherVerification(user_id=teacher.id, status="APPROVED", submission_count=1)
        db.add(latest_v)
    latest_v.status = "APPROVED"
    latest_v.reviewed_at = now
    latest_v.reviewer_id = admin.id
    latest_v.rejection_reason = None
    latest_v.admin_notes = payload.admin_notes

    record_audit_log(
        db,
        actor=admin,
        action="teacher_verification.approve",
        target_type="teacher_verification",
        target_id=teacher.id,
        decision="APPROVED",
        reason=payload.admin_notes,
    )
    dispatch_notification(
        db,
        user_ids=[teacher.id],
        kind="teacher_approval",
        title="Teacher Account Approved",
        body="Congratulations! Your SmartLearn AI teacher account has been verified and approved. All teaching tools are now unlocked.",
        sender_id=admin.id,
        reference_type="teacher_verification",
        reference_id=teacher.id,
        commit=False,
    )
    db.commit()
    return {"user_id": teacher.id, "verification_status": "APPROVED", "reviewed_at": now}


@router.post("/teacher-verifications/{user_id}/reject")
def reject_teacher_verification(
    user_id: int,
    payload: TeacherVerificationDecisionRequest,
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    reason = (payload.reason or "").strip()
    if not reason:
        raise HTTPException(status_code=400, detail="A clear rejection reason is required.")

    teacher = db.query(User).filter(User.id == user_id, User.role == "teacher", User.deleted_at.is_(None)).first()
    if not teacher:
        raise HTTPException(status_code=404, detail="Teacher application not found")

    now = _utc_now()
    teacher.verification_status = "REJECTED"
    latest_v = (
        db.query(TeacherVerification)
        .filter(TeacherVerification.user_id == teacher.id)
        .order_by(TeacherVerification.id.desc())
        .first()
    )
    if not latest_v:
        latest_v = TeacherVerification(user_id=teacher.id, status="REJECTED", submission_count=1)
        db.add(latest_v)
    latest_v.status = "REJECTED"
    latest_v.reviewed_at = now
    latest_v.reviewer_id = admin.id
    latest_v.rejection_reason = reason
    latest_v.admin_notes = payload.admin_notes

    record_audit_log(
        db,
        actor=admin,
        action="teacher_verification.reject",
        target_type="teacher_verification",
        target_id=teacher.id,
        decision="REJECTED",
        reason=reason,
    )
    dispatch_notification(
        db,
        user_ids=[teacher.id],
        kind="teacher_rejection",
        title="Teacher Verification Needs Attention",
        body=f"Your verification was not approved yet: {reason}. You can update your profile/documents and resubmit.",
        sender_id=admin.id,
        reference_type="teacher_verification",
        reference_id=teacher.id,
        metadata={"rejection_reason": reason},
        commit=False,
    )
    db.commit()
    return {"user_id": teacher.id, "verification_status": "REJECTED", "rejection_reason": reason, "reviewed_at": now}


@router.get("/course-assignment-requests")
def list_course_assignment_requests(
    status_filter: str = Query("pending", alias="status"),
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    q = db.query(CourseAssignmentRequest)
    if status_filter and status_filter.lower() != "all":
        q = q.filter(CourseAssignmentRequest.status == status_filter.lower())
    rows = q.order_by(CourseAssignmentRequest.id.desc()).all()
    return [
        {
            "id": r.id,
            "teacher_id": r.teacher_id,
            "teacher_name": r.teacher.full_name if r.teacher else None,
            "course_id": r.course_id,
            "course_title": r.course.title if r.course else None,
            "reason": r.reason,
            "status": r.status,
            "review_note": r.review_note,
            "created_at": r.created_at,
            "reviewed_at": r.reviewed_at,
        }
        for r in rows
    ]


@router.post("/course-assignment-requests/{req_id}/decide")
def decide_course_assignment_request(
    req_id: int,
    payload: AssignmentRequestDecision,
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    req = db.query(CourseAssignmentRequest).filter(CourseAssignmentRequest.id == req_id).first()
    if not req:
        raise HTTPException(status_code=404, detail="Request not found")
    dec = payload.decision.strip().lower()
    if dec not in ("approve", "reject"):
        raise HTTPException(status_code=400, detail="Decision must be 'approve' or 'reject'.")

    req.status = "approved" if dec == "approve" else "rejected"
    req.reviewed_by_id = admin.id
    req.review_note = payload.review_note
    req.reviewed_at = _utc_now()

    if dec == "approve":
        existing = (
            db.query(CourseAssignment)
            .filter(CourseAssignment.course_id == req.course_id, CourseAssignment.teacher_id == req.teacher_id)
            .first()
        )
        if existing:
            existing.is_active = True
            existing.revoked_at = None
        else:
            db.add(
                CourseAssignment(
                    course_id=req.course_id,
                    teacher_id=req.teacher_id,
                    role_in_course="co_teacher",
                    assigned_by_id=admin.id,
                    is_active=True,
                )
            )

    record_audit_log(
        db,
        actor=admin,
        action=f"course_assignment_request.{req.status}",
        target_type="course_assignment_request",
        target_id=req.id,
        decision=req.status,
        reason=payload.review_note,
    )
    dispatch_notification(
        db,
        user_ids=[req.teacher_id],
        kind="course_assignment",
        title=f"Course Request {req.status.title()}",
        body=f"Your request for {req.course.title if req.course else 'course'} was {req.status}.",
        sender_id=admin.id,
        reference_type="course",
        reference_id=req.course_id,
        commit=False,
    )
    db.commit()
    return {"id": req.id, "status": req.status}


@router.get("/reports")
def list_all_reports_admin(
    status_filter: Optional[str] = Query(None, alias="status"),
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    q = db.query(Report)
    if status_filter and status_filter != "all":
        q = q.filter(Report.status == status_filter)
    reports = q.order_by(Report.id.desc()).limit(100).all()

    abuse_q = db.query(AbuseReport)
    if status_filter and status_filter != "all":
        abuse_q = abuse_q.filter(AbuseReport.status == status_filter)
    abuse_rows = abuse_q.order_by(AbuseReport.id.desc()).limit(100).all()

    items = [
        {
            "source": "report",
            "id": r.id,
            "report_type": r.report_type,
            "reporter_id": r.reporter_id,
            "reporter_name": r.reporter.full_name if r.reporter else None,
            "reported_user_id": r.reported_user_id,
            "course_id": r.course_id,
            "video_id": r.video_id,
            "group_id": r.group_id,
            "reason": r.reason,
            "details": r.details,
            "status": r.status,
            "resolution_note": r.resolution_note,
            "created_at": r.created_at,
        }
        for r in reports
    ]
    for ar in abuse_rows:
        items.append(
            {
                "source": "abuse_report",
                "id": ar.id,
                "report_type": "abuse",
                "reporter_id": ar.reporter_id,
                "reporter_name": None,
                "reported_user_id": ar.reported_user_id,
                "conversation_id": ar.conversation_id,
                "message_id": ar.message_id,
                "reason": ar.reason,
                "details": ar.details,
                "status": ar.status,
                "resolution_note": None,
                "created_at": ar.created_at,
            }
        )
    items.sort(key=lambda x: str(x.get("created_at") or ""), reverse=True)
    return items


@router.post("/reports/{report_id}/resolve")
def resolve_report_admin(
    report_id: int,
    payload: ReportResolutionRequest,
    source: str = Query("report"),
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    st = payload.status.strip().lower()
    if st not in ("investigating", "resolved", "dismissed"):
        raise HTTPException(status_code=400, detail="Invalid report status.")

    if source == "abuse_report":
        ar = db.query(AbuseReport).filter(AbuseReport.id == report_id).first()
        if not ar:
            raise HTTPException(status_code=404, detail="Abuse report not found")
        ar.status = st
        record_audit_log(
            db,
            actor=admin,
            action="abuse_report.resolve",
            target_type="abuse_report",
            target_id=ar.id,
            decision=st,
            reason=payload.resolution_note,
        )
        db.commit()
        return {"id": ar.id, "status": ar.status, "source": "abuse_report"}

    rep = db.query(Report).filter(Report.id == report_id).first()
    if not rep:
        raise HTTPException(status_code=404, detail="Report not found")
    rep.status = st
    rep.resolved_by_id = admin.id
    rep.resolution_note = payload.resolution_note
    rep.resolved_at = _utc_now()

    record_audit_log(
        db,
        actor=admin,
        action="report.resolve",
        target_type="report",
        target_id=rep.id,
        decision=st,
        reason=payload.resolution_note,
    )
    dispatch_notification(
        db,
        user_ids=[rep.reporter_id],
        kind="report_update",
        title="Report Updated",
        body=f"Your report ({rep.reason}) status is now: {st}.",
        sender_id=admin.id,
        reference_type="report",
        reference_id=rep.id,
        commit=False,
    )
    db.commit()
    return {"id": rep.id, "status": rep.status, "source": "report"}


@router.get("/groups")
def list_all_groups_admin(
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    groups = db.query(StudyGroup).filter(StudyGroup.deleted_at.is_(None)).order_by(StudyGroup.id.desc()).all()
    return [
        {
            "id": g.id,
            "name": g.name,
            "description": g.description,
            "course_id": g.course_id,
            "course_title": g.course.title if g.course else None,
            "owner_teacher_id": g.owner_teacher_id,
            "owner_name": g.owner_teacher.full_name if g.owner_teacher else None,
            "status": g.status,
            "members_count": len([m for m in g.members if m.status == "active"]),
            "created_at": g.created_at,
        }
        for g in groups
    ]


@router.patch("/groups/{group_id}")
def update_group_status_admin(
    group_id: int,
    payload: AdminGroupStatusUpdate,
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    st = payload.status.strip().lower()
    if st not in ("active", "suspended", "archived"):
        raise HTTPException(status_code=400, detail="Status must be active, suspended, or archived.")
    grp = db.query(StudyGroup).filter(StudyGroup.id == group_id).first()
    if not grp:
        raise HTTPException(status_code=404, detail="Study group not found")
    grp.status = st
    record_audit_log(db, actor=admin, action="study_group.status", target_type="study_group", target_id=grp.id, decision=st)
    db.commit()
    return {"id": grp.id, "status": grp.status}


@router.get("/audit-logs")
def list_audit_logs_admin(
    action: Optional[str] = None,
    target_type: Optional[str] = None,
    limit: int = Query(60, ge=1, le=200),
    offset: int = Query(0, ge=0),
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    q = db.query(AuditLog)
    if action:
        q = q.filter(AuditLog.action.ilike(f"%{action.strip()}%"))
    if target_type:
        q = q.filter(AuditLog.target_type == target_type.strip())
    rows = q.order_by(AuditLog.id.desc()).offset(offset).limit(limit).all()
    return [
        {
            "id": row.id,
            "actor_id": row.actor_id,
            "actor_email": row.actor_email,
            "action": row.action,
            "target_type": row.target_type,
            "target_id": row.target_id,
            "decision": row.decision,
            "reason": row.reason,
            "details": json.loads(row.details_json) if row.details_json else None,
            "ip_address": row.ip_address,
            "created_at": row.created_at,
        }
        for row in rows
    ]


@router.post("/notifications/broadcast")
def broadcast_admin_notification(
    payload: AdminBroadcastNotification,
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    q = db.query(User.id).filter(User.is_active == True, User.is_suspended == False, User.deleted_at.is_(None))
    if payload.target_role and payload.target_role in ("student", "teacher"):
        q = q.filter(User.role == payload.target_role)
    target_ids = [r[0] for r in q.all()]
    created = dispatch_notification(
        db,
        user_ids=target_ids,
        kind="admin_announcement",
        title=payload.title.strip(),
        body=payload.body.strip(),
        sender_id=admin.id,
        commit=False,
    )
    record_audit_log(
        db,
        actor=admin,
        action="notification.broadcast",
        target_type="notification",
        details={"target_role": payload.target_role or "all", "count": len(created)},
    )
    db.commit()
    return {"sent_count": len(created)}
