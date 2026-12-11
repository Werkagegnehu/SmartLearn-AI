import json
import os
import secrets
import uuid
from datetime import datetime, timedelta, timezone
from typing import List, Optional, Set

from PIL import Image
from fastapi import APIRouter, Depends, File, HTTPException, Query, UploadFile, status
from fastapi.responses import FileResponse
from sqlalchemy import func, or_
from sqlalchemy.orm import Session

from app.api.deps import (
    get_current_approved_teacher_or_admin,
    get_current_user,
    is_student_enrolled_in_course,
    is_teacher_approved,
    require_course_teacher_or_admin,
)
from app.core.config import settings
from app.database.session import get_db
from app.models.course import Course, Enrollment
from app.models.governance import Report
from app.models.messaging import ChatMessage, Conversation, ConversationParticipant
from app.models.study_group import GroupInvitation, GroupMember, ScheduledSession, StudyGroup
from app.models.user import User
from app.schemas.study_group import (
    GroupAnnouncementCreate,
    GroupInvitationCreate,
    GroupInvitationResponse,
    GroupJoinByCodeRequest,
    GroupMemberAddRequest,
    GroupMemberCandidateResponse,
    GroupMemberResponse,
    GroupMemberRoleUpdate,
    GroupNotificationPrefsUpdate,
    GroupReportRequest,
    ScheduledSessionCreate,
    StudyGroupCreate,
    StudyGroupSummaryResponse,
    StudyGroupUpdate,
)
from app.services.audit_service import dispatch_notification, record_audit_log
from app.services.messaging_ws import ws_manager

router = APIRouter()

BASE_DIR = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
GROUP_PHOTOS_DIR = os.path.join(BASE_DIR, "uploads", "group_photos")
os.makedirs(GROUP_PHOTOS_DIR, exist_ok=True)
ALLOWED_IMAGE_EXTS = {".jpg", ".jpeg", ".png", ".webp"}
ALLOWED_PIL_FORMATS = {"JPEG", "PNG", "WEBP"}


def _utc_now() -> datetime:
    return datetime.now(timezone.utc)


def _is_expired(dt: datetime) -> bool:
    aware = dt if dt.tzinfo is not None else dt.replace(tzinfo=timezone.utc)
    return _utc_now() > aware


def _require_group_member(
    db: Session,
    group_id: int,
    user: User,
    *,
    allow_admin: bool = True,
) -> tuple[StudyGroup, Optional[GroupMember]]:
    grp = db.query(StudyGroup).filter(StudyGroup.id == group_id, StudyGroup.deleted_at.is_(None)).first()
    if not grp:
        raise HTTPException(status_code=404, detail="Study group not found.")
    member = (
        db.query(GroupMember)
        .filter(GroupMember.group_id == group_id, GroupMember.user_id == user.id)
        .first()
    )
    if user.role == "admin" and allow_admin:
        return grp, member
    if not member or member.status != "active":
        raise HTTPException(status_code=403, detail="You are not an active member of this private study group.")
    if grp.status == "suspended":
        raise HTTPException(status_code=403, detail="This study group has been suspended by an administrator.")
    return grp, member


def _require_group_moderator(db: Session, group_id: int, user: User) -> tuple[StudyGroup, Optional[GroupMember]]:
    grp, member = _require_group_member(db, group_id, user, allow_admin=True)
    if user.role == "admin":
        return grp, member
    if not is_teacher_approved(user) or not member or member.role not in ("owner", "co_teacher"):
        raise HTTPException(status_code=403, detail="Group teacher moderator privileges required.")
    return grp, member


def _serialize_group_summary(
    db: Session,
    grp: StudyGroup,
    my_member: Optional[GroupMember],
    viewer: User,
) -> StudyGroupSummaryResponse:
    active_members = [m for m in grp.members if m.status == "active"]
    pending_cnt = len([m for m in grp.members if m.status == "pending"])
    conv_part = (
        db.query(ConversationParticipant)
        .filter(
            ConversationParticipant.conversation_id == grp.conversation_id,
            ConversationParticipant.user_id == viewer.id,
        )
        .first()
    )
    is_mod = viewer.role == "admin" or (my_member is not None and my_member.role in ("owner", "co_teacher"))
    active_code: Optional[str] = None
    if is_mod:
        active_invs = sorted(
            [
                inv
                for inv in grp.invitations
                if inv.status == "active"
                and not _is_expired(inv.expires_at)
                and (inv.max_uses is None or (inv.use_count or 0) < inv.max_uses)
            ],
            key=lambda i: i.id,
            reverse=True,
        )
        if active_invs:
            active_code = active_invs[0].invite_code

    return StudyGroupSummaryResponse(
        id=grp.id,
        conversation_id=grp.conversation_id,
        course_id=grp.course_id,
        course_title=grp.course.title if grp.course else None,
        owner_teacher_id=grp.owner_teacher_id,
        owner_name=grp.owner_teacher.full_name if grp.owner_teacher else None,
        name=grp.name,
        description=grp.description,
        photo_url=f"{settings.API_V1_STR}/groups/{grp.id}/photo" if grp.photo_url else None,
        status=grp.status,
        is_private=True,
        requires_approval=bool(grp.requires_approval),
        my_role=my_member.role if my_member else ("admin" if viewer.role == "admin" else "student"),
        my_status=my_member.status if my_member else "admin",
        members_count=len(active_members),
        pending_requests_count=pending_cnt if is_mod else 0,
        unread_count=conv_part.unread_count if conv_part else 0,
        pinned_message_id=grp.pinned_message_id,
        active_invite_code=active_code,
        notify_messages=bool(my_member.notify_messages) if my_member else True,
        notify_announcements=bool(my_member.notify_announcements) if my_member else True,
        notify_calls=bool(my_member.notify_calls) if my_member else True,
        created_at=grp.created_at,
    )


def _sync_conv_participant(
    db: Session,
    *,
    conversation_id: int,
    user_id: int,
    role_in_conv: str,
    active: bool,
) -> None:
    part = (
        db.query(ConversationParticipant)
        .filter(
            ConversationParticipant.conversation_id == conversation_id,
            ConversationParticipant.user_id == user_id,
        )
        .first()
    )
    if active:
        if part:
            part.role_in_conv = role_in_conv
            part.request_status = "accepted"
            part.is_deleted_for_user = False
        else:
            db.add(
                ConversationParticipant(
                    conversation_id=conversation_id,
                    user_id=user_id,
                    role_in_conv=role_in_conv,
                    request_status="accepted",
                )
            )
    else:
        if part:
            db.delete(part)


@router.post("/", response_model=StudyGroupSummaryResponse, status_code=status.HTTP_201_CREATED)
def create_study_group(
    payload: StudyGroupCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_approved_teacher_or_admin),
):
    course = (
        require_course_teacher_or_admin(db, payload.course_id, current_user)
        if payload.course_id is not None
        else None
    )

    conv = Conversation(
        kind="group",
        title=payload.name.strip(),
        description=payload.description.strip() if payload.description else None,
        course_id=course.id if course else None,
        created_by_id=current_user.id,
        last_message_at=_utc_now(),
    )
    db.add(conv)
    db.flush()

    grp = StudyGroup(
        conversation_id=conv.id,
        course_id=course.id if course else None,
        owner_teacher_id=current_user.id,
        name=payload.name.strip(),
        description=payload.description.strip() if payload.description else None,
        status="active",
        is_private=True,
        requires_approval=payload.requires_approval,
    )
    db.add(grp)
    db.flush()

    owner_member = GroupMember(
        group_id=grp.id,
        user_id=current_user.id,
        role="owner",
        status="active",
    )
    db.add(owner_member)
    _sync_conv_participant(db, conversation_id=conv.id, user_id=current_user.id, role_in_conv="owner", active=True)

    invited_ids: Set[int] = set()
    for uid in payload.member_user_ids:
        if uid == current_user.id:
            continue
        target = (
            db.query(User)
            .filter(User.id == uid, User.is_active == True, User.is_suspended == False, User.deleted_at.is_(None))
            .first()
        )
        if not target:
            continue
        member_role = "co_teacher" if target.role == "teacher" and is_teacher_approved(target) else "student"
        db.add(GroupMember(group_id=grp.id, user_id=target.id, role=member_role, status="active"))
        _sync_conv_participant(
            db,
            conversation_id=conv.id,
            user_id=target.id,
            role_in_conv="owner" if member_role == "co_teacher" else "member",
            active=True,
        )
        invited_ids.add(target.id)

    if payload.auto_create_invite:
        db.add(
            GroupInvitation(
                group_id=grp.id,
                invited_by_id=current_user.id,
                invited_user_id=None,
                invite_code=f"SLG-{secrets.token_urlsafe(8)}",
                status="active",
                max_uses=100,
                use_count=0,
                expires_at=_utc_now() + timedelta(hours=168),
            )
        )

    if invited_ids:
        course_label = course.title if course else "Teacher Study Group"
        dispatch_notification(
            db,
            user_ids=invited_ids,
            kind="group_invite",
            title=f"Added to Study Group: {grp.name}",
            body=f"{current_user.full_name} added you to {grp.name} ({course_label}).",
            conversation_id=conv.id,
            sender_id=current_user.id,
            reference_type="study_group",
            reference_id=grp.id,
            commit=False,
        )

    record_audit_log(
        db,
        actor=current_user,
        action="study_group.create",
        target_type="study_group",
        target_id=grp.id,
        details={"course_id": course.id if course else None, "name": grp.name, "added_members": len(invited_ids)},
    )
    db.commit()
    db.refresh(grp)
    return _serialize_group_summary(db, grp, owner_member, current_user)


@router.get("/", response_model=List[StudyGroupSummaryResponse])
def list_my_study_groups(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Returns ONLY private study groups the user belongs to (never publicly searchable)."""
    if current_user.role == "admin":
        groups = db.query(StudyGroup).filter(StudyGroup.deleted_at.is_(None)).order_by(StudyGroup.id.desc()).all()
        out = []
        for g in groups:
            m = next((mm for mm in g.members if mm.user_id == current_user.id), None)
            out.append(_serialize_group_summary(db, g, m, current_user))
        return out

    memberships = (
        db.query(GroupMember, StudyGroup)
        .join(StudyGroup, StudyGroup.id == GroupMember.group_id)
        .filter(
            GroupMember.user_id == current_user.id,
            GroupMember.status.in_(["active", "pending"]),
            StudyGroup.deleted_at.is_(None),
            StudyGroup.status != "suspended",
        )
        .order_by(StudyGroup.id.desc())
        .all()
    )
    return [_serialize_group_summary(db, grp, mem, current_user) for mem, grp in memberships]


@router.get("/{group_id}")
def get_study_group_detail(
    group_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    grp, my_member = _require_group_member(db, group_id, current_user, allow_admin=True)
    is_mod = current_user.role == "admin" or (my_member is not None and my_member.role in ("owner", "co_teacher"))

    members_out = []
    pending_out = []
    for m in grp.members:
        u = m.user or db.query(User).filter(User.id == m.user_id).first()
        if not u or u.deleted_at is not None:
            continue
        item = GroupMemberResponse(
            user_id=u.id,
            full_name=u.full_name,
            username=u.username,
            avatar_url=u.avatar_url,
            user_role=u.role,
            group_role=m.role,
            status=m.status,
            joined_at=m.joined_at,
        )
        if m.status == "active":
            members_out.append(item)
        elif m.status == "pending" and is_mod:
            pending_out.append(item)

    invitations_out = []
    if is_mod:
        for inv in sorted(grp.invitations, key=lambda i: i.id, reverse=True):
            if inv.status == "active":
                invitations_out.append(
                    GroupInvitationResponse(
                        id=inv.id,
                        group_id=inv.group_id,
                        invited_user_id=inv.invited_user_id,
                        invite_code=inv.invite_code,
                        invite_link=f"smartlearn://group-join/{inv.invite_code}",
                        status="expired" if _is_expired(inv.expires_at) else inv.status,
                        max_uses=inv.max_uses,
                        use_count=inv.use_count,
                        expires_at=inv.expires_at,
                        created_at=inv.created_at,
                    )
                )

    pinned_msg = None
    if grp.pinned_message_id:
        pm = db.query(ChatMessage).filter(ChatMessage.id == grp.pinned_message_id, ChatMessage.is_deleted == False).first()
        if pm:
            pinned_msg = {
                "id": pm.id,
                "body": pm.body,
                "sender_name": pm.sender.full_name if pm.sender else "Teacher",
                "created_at": pm.created_at,
            }

    sessions = (
        db.query(ScheduledSession)
        .filter(ScheduledSession.group_id == grp.id)
        .order_by(ScheduledSession.scheduled_start.asc())
        .all()
    )

    return {
        "group": _serialize_group_summary(db, grp, my_member, current_user),
        "members": members_out,
        "pending_requests": pending_out,
        "invitations": invitations_out,
        "pinned_message": pinned_msg,
        "scheduled_sessions": [
            {
                "id": s.id,
                "title": s.title,
                "description": s.description,
                "scheduled_start": s.scheduled_start,
                "duration_minutes": s.duration_minutes,
                "status": s.status,
                "call_session_id": s.call_session_id,
            }
            for s in sessions
        ],
    }


@router.patch("/{group_id}", response_model=StudyGroupSummaryResponse)
def update_study_group(
    group_id: int,
    payload: StudyGroupUpdate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    grp, member = _require_group_moderator(db, group_id, current_user)
    if payload.name is not None:
        grp.name = payload.name.strip()
        if grp.conversation:
            grp.conversation.title = grp.name
    if payload.description is not None:
        grp.description = payload.description.strip() or None
        if grp.conversation:
            grp.conversation.description = grp.description
    if payload.requires_approval is not None:
        grp.requires_approval = payload.requires_approval
    if payload.status is not None and payload.status in ("active", "archived"):
        grp.status = payload.status
    grp.updated_at = _utc_now()
    db.commit()
    db.refresh(grp)
    return _serialize_group_summary(db, grp, member, current_user)


@router.post("/{group_id}/photo")
async def upload_group_photo(
    group_id: int,
    file: UploadFile = File(...),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    grp, _ = _require_group_moderator(db, group_id, current_user)
    ext = os.path.splitext((file.filename or "").lower())[1]
    if ext not in ALLOWED_IMAGE_EXTS:
        raise HTTPException(status_code=400, detail="Allowed formats: JPG, PNG, WEBP.")
    raw = await file.read(5 * 1024 * 1024 + 1)
    if not raw or len(raw) > 5 * 1024 * 1024:
        raise HTTPException(status_code=400, detail="Group photo must be between 1 byte and 5 MB.")
    fname = f"grp_{grp.id}_{uuid.uuid4().hex}{ext}"
    fpath = os.path.join(GROUP_PHOTOS_DIR, fname)
    with open(fpath, "wb") as out_f:
        out_f.write(raw)
    try:
        with Image.open(fpath) as img:
            img.verify()
            if img.format not in ALLOWED_PIL_FORMATS:
                raise ValueError("Invalid image")
    except Exception:
        if os.path.exists(fpath):
            os.remove(fpath)
        raise HTTPException(status_code=400, detail="Corrupted image file.")

    grp.photo_url = fpath
    db.commit()
    return {"photo_url": f"{settings.API_V1_STR}/groups/{grp.id}/photo"}


@router.get("/{group_id}/photo")
def get_group_photo(
    group_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    grp, _ = _require_group_member(db, group_id, current_user, allow_admin=True)
    if not grp.photo_url or not os.path.isfile(grp.photo_url):
        raise HTTPException(status_code=404, detail="Group photo not found.")
    return FileResponse(path=grp.photo_url)


@router.post("/{group_id}/invitations", response_model=GroupInvitationResponse, status_code=status.HTTP_201_CREATED)
def create_group_invitation(
    group_id: int,
    payload: GroupInvitationCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    grp, _ = _require_group_moderator(db, group_id, current_user)
    if payload.invited_user_id is not None:
        target = db.query(User).filter(User.id == payload.invited_user_id, User.is_active == True, User.deleted_at.is_(None)).first()
        if not target:
            raise HTTPException(status_code=404, detail="Invited user not found.")
        if target.role == "student" and grp.course_id and not is_student_enrolled_in_course(db, target.id, grp.course_id):
            raise HTTPException(status_code=403, detail="Only students enrolled in the group's course can be invited.")

    code = f"SLG-{secrets.token_urlsafe(8)}"
    inv = GroupInvitation(
        group_id=grp.id,
        invited_by_id=current_user.id,
        invited_user_id=payload.invited_user_id,
        invite_code=code,
        status="active",
        max_uses=1 if payload.invited_user_id else payload.max_uses,
        use_count=0,
        expires_at=_utc_now() + timedelta(hours=payload.expires_in_hours),
    )
    db.add(inv)
    db.flush()

    if payload.invited_user_id:
        dispatch_notification(
            db,
            user_ids=[payload.invited_user_id],
            kind="group_invite",
            title=f"Study Group Invitation: {grp.name}",
            body=f"{current_user.full_name} invited you to join {grp.name}. Invite code: {code}",
            sender_id=current_user.id,
            reference_type="study_group",
            reference_id=grp.id,
            metadata={"invite_code": code},
            commit=False,
        )

    db.commit()
    db.refresh(inv)
    return GroupInvitationResponse(
        id=inv.id,
        group_id=inv.group_id,
        invited_user_id=inv.invited_user_id,
        invite_code=inv.invite_code,
        invite_link=f"smartlearn://group-join/{inv.invite_code}",
        status=inv.status,
        max_uses=inv.max_uses,
        use_count=inv.use_count,
        expires_at=inv.expires_at,
        created_at=inv.created_at,
    )


@router.delete("/{group_id}/invitations/{invitation_id}")
def revoke_group_invitation(
    group_id: int,
    invitation_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    _require_group_moderator(db, group_id, current_user)
    inv = (
        db.query(GroupInvitation)
        .filter(GroupInvitation.id == invitation_id, GroupInvitation.group_id == group_id)
        .first()
    )
    if not inv:
        raise HTTPException(status_code=404, detail="Invitation not found.")
    inv.status = "revoked"
    db.commit()
    return {"revoked": True, "invitation_id": invitation_id}


@router.post("/join-by-code", response_model=StudyGroupSummaryResponse)
def join_study_group_by_code(
    payload: GroupJoinByCodeRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    raw_code = payload.invite_code.strip().strip('"\'`')
    low = raw_code.lower()
    prefix = "smartlearn://group-join/"
    if prefix in low:
        idx = low.index(prefix) + len(prefix)
        raw_code = raw_code[idx:].strip().split("?")[0].split("/")[0].strip()

    inv = (
        db.query(GroupInvitation)
        .filter(func.lower(GroupInvitation.invite_code) == raw_code.lower())
        .first()
    )
    if not inv or inv.status != "active":
        raise HTTPException(status_code=404, detail="Invitation link or code is invalid or revoked.")
    if _is_expired(inv.expires_at):
        inv.status = "expired"
        db.commit()
        raise HTTPException(status_code=400, detail="This invitation link has expired.")
    if inv.max_uses is not None and inv.use_count >= inv.max_uses:
        inv.status = "used"
        db.commit()
        raise HTTPException(status_code=400, detail="This invitation has reached its usage limit.")
    if inv.invited_user_id is not None and inv.invited_user_id != current_user.id:
        raise HTTPException(status_code=403, detail="This personal invitation belongs to another user.")

    grp = db.query(StudyGroup).filter(StudyGroup.id == inv.group_id, StudyGroup.deleted_at.is_(None)).first()
    if not grp or grp.status != "active":
        raise HTTPException(status_code=404, detail="Study group is unavailable.")

    if (
        current_user.role == "student"
        and grp.course_id
        and inv.invited_user_id != current_user.id
        and not is_student_enrolled_in_course(db, current_user.id, grp.course_id)
    ):
        raise HTTPException(
            status_code=403,
            detail="You must be enrolled in this course to join its private study group.",
        )

    existing = (
        db.query(GroupMember)
        .filter(GroupMember.group_id == grp.id, GroupMember.user_id == current_user.id)
        .first()
    )
    if existing and existing.status == "active":
        return _serialize_group_summary(db, grp, existing, current_user)

    # Personal invitation auto-activates; shared code respects group.requires_approval
    needs_approval = bool(grp.requires_approval) and (inv.invited_user_id != current_user.id)
    if existing and existing.status == "pending" and needs_approval:
        return _serialize_group_summary(db, grp, existing, current_user)

    target_status = "pending" if needs_approval else "active"

    if existing:
        existing.status = target_status
        existing.role = "student" if current_user.role == "student" else existing.role
        member = existing
    else:
        member = GroupMember(
            group_id=grp.id,
            user_id=current_user.id,
            role="student" if current_user.role == "student" else "co_teacher",
            status=target_status,
        )
        db.add(member)

    inv.use_count = (inv.use_count or 0) + 1
    if inv.max_uses is not None and inv.use_count >= inv.max_uses:
        inv.status = "used"

    if target_status == "active":
        _sync_conv_participant(db, conversation_id=grp.conversation_id, user_id=current_user.id, role_in_conv="member", active=True)
    else:
        mod_ids = [
            m.user_id
            for m in grp.members
            if m.status == "active" and m.role in ("owner", "co_teacher")
        ]
        dispatch_notification(
            db,
            user_ids=mod_ids,
            kind="group_join_request",
            title=f"Join Request for {grp.name}",
            body=f"{current_user.full_name} requested to join {grp.name}.",
            sender_id=current_user.id,
            reference_type="study_group",
            reference_id=grp.id,
            commit=False,
        )

    db.commit()
    db.refresh(member)
    return _serialize_group_summary(db, grp, member, current_user)


@router.get("/{group_id}/member-candidates", response_model=List[GroupMemberCandidateResponse])
def list_group_member_candidates(
    group_id: int,
    q: Optional[str] = Query(default=None),
    limit: int = Query(default=30, ge=1, le=100),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    grp, _ = _require_group_moderator(db, group_id, current_user)
    active_ids = {
        m.user_id for m in grp.members if m.status == "active"
    }
    enrolled_ids: Set[int] = set()
    if grp.course_id:
        enrolled_ids = {
            r[0]
            for r in db.query(Enrollment.student_id)
            .filter(Enrollment.course_id == grp.course_id, Enrollment.status != "removed")
            .all()
        }

    query = db.query(User).filter(
        User.is_active == True,
        User.is_suspended == False,
        User.deleted_at.is_(None),
        User.id != current_user.id,
        User.role.in_(["student", "teacher"]),
    )
    if active_ids:
        query = query.filter(~User.id.in_(active_ids))

    term = (q or "").strip()
    if term:
        clean = term.lstrip("@")
        pat = f"%{clean}%"
        query = query.filter(
            or_(
                User.full_name.ilike(pat),
                User.username.ilike(pat),
                func.lower(User.email) == term.lower(),
            )
        )

    candidates = query.order_by(User.full_name.asc()).limit(limit).all()
    out = [
        GroupMemberCandidateResponse(
            user_id=u.id,
            full_name=u.full_name,
            username=u.username,
            avatar_url=u.avatar_url,
            user_role=u.role,
            is_enrolled=(u.id in enrolled_ids) if grp.course_id else False,
        )
        for u in candidates
    ]
    if grp.course_id:
        out.sort(key=lambda c: (not c.is_enrolled, c.full_name.lower()))
    return out


@router.post("/{group_id}/members", response_model=List[GroupMemberResponse], status_code=status.HTTP_201_CREATED)
def add_group_members(
    group_id: int,
    payload: GroupMemberAddRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    grp, _ = _require_group_moderator(db, group_id, current_user)
    role_norm = payload.role.strip().lower()
    if role_norm not in ("student", "co_teacher"):
        raise HTTPException(status_code=400, detail="Role must be 'student' or 'co_teacher'.")

    target_users: dict[int, User] = {}
    req_ids: List[int] = []
    if payload.user_id is not None:
        req_ids.append(payload.user_id)
    req_ids.extend(payload.user_ids)

    if req_ids:
        rows = (
            db.query(User)
            .filter(
                User.id.in_(set(req_ids)),
                User.is_active == True,
                User.is_suspended == False,
                User.deleted_at.is_(None),
            )
            .all()
        )
        for u in rows:
            target_users[u.id] = u

    if payload.identifier and payload.identifier.strip():
        ident = payload.identifier.strip().lstrip("@").lower()
        found = (
            db.query(User)
            .filter(
                User.is_active == True,
                User.is_suspended == False,
                User.deleted_at.is_(None),
                or_(
                    func.lower(User.email) == payload.identifier.strip().lower(),
                    func.lower(User.username) == ident,
                ),
            )
            .first()
        )
        if not found:
            raise HTTPException(
                status_code=404,
                detail=f'No active user found matching "{payload.identifier.strip()}".',
            )
        target_users[found.id] = found

    if not target_users:
        raise HTTPException(status_code=400, detail="Specify at least one valid user to add.")

    added_members: List[GroupMember] = []
    notified_ids: Set[int] = set()

    for target in target_users.values():
        if target.id == grp.owner_teacher_id:
            continue
        assigned_role = role_norm
        if assigned_role == "co_teacher":
            if current_user.role != "admin" and grp.owner_teacher_id != current_user.id:
                raise HTTPException(status_code=403, detail="Only group owner or Admin can add co-teachers.")
            if not is_teacher_approved(target):
                raise HTTPException(status_code=400, detail="Only approved teachers can be added as co-teachers.")

        mem = (
            db.query(GroupMember)
            .filter(GroupMember.group_id == grp.id, GroupMember.user_id == target.id)
            .first()
        )
        if mem:
            was_active = mem.status == "active"
            mem.status = "active"
            mem.role = assigned_role
            if not was_active:
                notified_ids.add(target.id)
        else:
            mem = GroupMember(
                group_id=grp.id,
                user_id=target.id,
                role=assigned_role,
                status="active",
            )
            db.add(mem)
            notified_ids.add(target.id)

        _sync_conv_participant(
            db,
            conversation_id=grp.conversation_id,
            user_id=target.id,
            role_in_conv="owner" if assigned_role == "co_teacher" else "member",
            active=True,
        )
        added_members.append(mem)

    if notified_ids:
        dispatch_notification(
            db,
            user_ids=notified_ids,
            kind="group_invite",
            title=f"Added to Study Group: {grp.name}",
            body=f"{current_user.full_name} added you to {grp.name}.",
            conversation_id=grp.conversation_id,
            sender_id=current_user.id,
            reference_type="study_group",
            reference_id=grp.id,
            commit=False,
        )

    record_audit_log(
        db,
        actor=current_user,
        action="study_group.add_members",
        target_type="study_group",
        target_id=grp.id,
        details={"added_user_ids": sorted(target_users.keys())},
    )
    db.commit()

    out: List[GroupMemberResponse] = []
    for m in added_members:
        db.refresh(m)
        u = target_users[m.user_id]
        out.append(
            GroupMemberResponse(
                user_id=u.id,
                full_name=u.full_name,
                username=u.username,
                avatar_url=u.avatar_url,
                user_role=u.role,
                group_role=m.role,
                status=m.status,
                joined_at=m.joined_at,
            )
        )
    return out


@router.post("/{group_id}/members/{user_id}/approve")
def approve_group_join_request(
    group_id: int,
    user_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    grp, _ = _require_group_moderator(db, group_id, current_user)
    member = (
        db.query(GroupMember)
        .filter(GroupMember.group_id == group_id, GroupMember.user_id == user_id)
        .first()
    )
    if not member:
        raise HTTPException(status_code=404, detail="Join request not found.")
    member.status = "active"
    _sync_conv_participant(db, conversation_id=grp.conversation_id, user_id=user_id, role_in_conv="member", active=True)
    dispatch_notification(
        db,
        user_ids=[user_id],
        kind="group_invite",
        title=f"Approved for {grp.name}",
        body=f"Your request to join {grp.name} was approved.",
        conversation_id=grp.conversation_id,
        sender_id=current_user.id,
        reference_type="study_group",
        reference_id=grp.id,
        commit=False,
    )
    db.commit()
    return {"approved": True, "group_id": group_id, "user_id": user_id}


@router.post("/{group_id}/members/{user_id}/reject")
def reject_group_join_request(
    group_id: int,
    user_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    _require_group_moderator(db, group_id, current_user)
    member = (
        db.query(GroupMember)
        .filter(GroupMember.group_id == group_id, GroupMember.user_id == user_id, GroupMember.status == "pending")
        .first()
    )
    if not member:
        raise HTTPException(status_code=404, detail="Pending request not found.")
    member.status = "removed"
    db.commit()
    return {"rejected": True, "group_id": group_id, "user_id": user_id}


@router.delete("/{group_id}/members/{user_id}")
def remove_group_member(
    group_id: int,
    user_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    grp, _ = _require_group_moderator(db, group_id, current_user)
    if user_id == grp.owner_teacher_id:
        raise HTTPException(status_code=400, detail="Cannot remove the group owner.")
    member = (
        db.query(GroupMember)
        .filter(GroupMember.group_id == group_id, GroupMember.user_id == user_id)
        .first()
    )
    if not member:
        raise HTTPException(status_code=404, detail="Member not found.")
    member.status = "removed"
    _sync_conv_participant(db, conversation_id=grp.conversation_id, user_id=user_id, role_in_conv="member", active=False)
    db.commit()
    return {"removed": True, "group_id": group_id, "user_id": user_id}


@router.post("/{group_id}/members/{user_id}/role")
def appoint_group_co_teacher(
    group_id: int,
    user_id: int,
    payload: GroupMemberRoleUpdate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    grp, _ = _require_group_moderator(db, group_id, current_user)
    if current_user.role != "admin" and grp.owner_teacher_id != current_user.id:
        raise HTTPException(status_code=403, detail="Only the group owner or Admin can change member roles.")
    role_norm = payload.role.strip().lower()
    if role_norm not in ("co_teacher", "student"):
        raise HTTPException(status_code=400, detail="Role must be 'co_teacher' or 'student'.")

    target = db.query(User).filter(User.id == user_id, User.is_active == True, User.deleted_at.is_(None)).first()
    if not target:
        raise HTTPException(status_code=404, detail="User not found.")
    if role_norm == "co_teacher" and not is_teacher_approved(target):
        raise HTTPException(status_code=400, detail="Only approved teachers can be appointed as co-teachers.")

    member = (
        db.query(GroupMember)
        .filter(GroupMember.group_id == group_id, GroupMember.user_id == user_id)
        .first()
    )
    if not member:
        member = GroupMember(group_id=group_id, user_id=user_id, role=role_norm, status="active")
        db.add(member)
    else:
        member.role = role_norm
        member.status = "active"
    _sync_conv_participant(
        db,
        conversation_id=grp.conversation_id,
        user_id=user_id,
        role_in_conv="owner" if role_norm == "co_teacher" else "member",
        active=True,
    )
    db.commit()
    return {"group_id": group_id, "user_id": user_id, "role": role_norm}


@router.post("/{group_id}/leave")
def leave_study_group(
    group_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    grp, member = _require_group_member(db, group_id, current_user, allow_admin=False)
    if grp.owner_teacher_id == current_user.id:
        raise HTTPException(status_code=400, detail="Group owner cannot leave without archiving or transferring ownership.")
    if member:
        member.status = "left"
    _sync_conv_participant(db, conversation_id=grp.conversation_id, user_id=current_user.id, role_in_conv="member", active=False)
    db.commit()
    return {"left": True, "group_id": group_id}


@router.patch("/{group_id}/notifications")
def update_group_notification_prefs(
    group_id: int,
    payload: GroupNotificationPrefsUpdate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    grp, member = _require_group_member(db, group_id, current_user, allow_admin=False)
    if payload.notify_messages is not None:
        member.notify_messages = payload.notify_messages
    if payload.notify_announcements is not None:
        member.notify_announcements = payload.notify_announcements
    if payload.notify_calls is not None:
        member.notify_calls = payload.notify_calls

    part = (
        db.query(ConversationParticipant)
        .filter(
            ConversationParticipant.conversation_id == grp.conversation_id,
            ConversationParticipant.user_id == current_user.id,
        )
        .first()
    )
    if part and payload.notify_messages is not None:
        part.is_muted = not payload.notify_messages
    db.commit()
    return {
        "notify_messages": member.notify_messages,
        "notify_announcements": member.notify_announcements,
        "notify_calls": member.notify_calls,
    }


@router.post("/{group_id}/announcements", status_code=status.HTTP_201_CREATED)
def post_group_announcement(
    group_id: int,
    payload: GroupAnnouncementCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    grp, _ = _require_group_moderator(db, group_id, current_user)
    msg = ChatMessage(
        conversation_id=grp.conversation_id,
        sender_id=current_user.id,
        client_msg_id=f"ann-{uuid.uuid4().hex[:16]}",
        message_type="text",
        body=f"📢 {payload.title.strip()}\n\n{payload.body.strip()}",
        is_announcement=True,
        is_pinned=payload.pin,
        metadata_json=json.dumps(payload.metadata) if payload.metadata else None,
        delivery_status="sent",
    )
    db.add(msg)
    db.flush()

    if payload.pin:
        grp.pinned_message_id = msg.id
    if grp.conversation:
        grp.conversation.last_message_id = msg.id
        grp.conversation.last_message_preview = f"📢 {payload.title.strip()}"[:140]
        grp.conversation.last_message_at = _utc_now()

    active_members = [m for m in grp.members if m.status == "active" and m.user_id != current_user.id]
    notify_ids = [m.user_id for m in active_members if m.notify_announcements]
    dispatch_notification(
        db,
        user_ids=notify_ids,
        kind="group_announcement",
        title=f"{grp.name}: {payload.title.strip()}",
        body=payload.body.strip()[:200],
        conversation_id=grp.conversation_id,
        sender_id=current_user.id,
        reference_type="study_group",
        reference_id=grp.id,
        commit=False,
    )
    db.commit()
    ws_manager.broadcast_sync(
        [m.user_id for m in grp.members if m.status == "active"],
        {
            "event": "group.announcement",
            "group_id": grp.id,
            "conversation_id": grp.conversation_id,
            "message_id": msg.id,
            "pinned": payload.pin,
        },
    )
    return {"message_id": msg.id, "pinned": payload.pin, "group_id": grp.id}


@router.post("/{group_id}/sessions", status_code=status.HTTP_201_CREATED)
def schedule_group_video_session(
    group_id: int,
    payload: ScheduledSessionCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    grp, _ = _require_group_moderator(db, group_id, current_user)
    sess = ScheduledSession(
        course_id=grp.course_id,
        group_id=grp.id,
        teacher_id=current_user.id,
        title=payload.title.strip(),
        description=payload.description.strip() if payload.description else None,
        scheduled_start=payload.scheduled_start,
        duration_minutes=payload.duration_minutes,
        status="scheduled",
    )
    db.add(sess)
    db.flush()

    msg = ChatMessage(
        conversation_id=grp.conversation_id,
        sender_id=current_user.id,
        client_msg_id=f"sess-{uuid.uuid4().hex[:16]}",
        message_type="system",
        body=f"🎥 Scheduled Live Class: {sess.title} ({sess.duration_minutes} mins)",
        metadata_json=json.dumps({"scheduled_session_id": sess.id, "scheduled_start": payload.scheduled_start.isoformat()}),
        delivery_status="sent",
    )
    db.add(msg)
    db.flush()
    if grp.conversation:
        grp.conversation.last_message_id = msg.id
        grp.conversation.last_message_preview = msg.body[:140]
        grp.conversation.last_message_at = _utc_now()

    notify_ids = [m.user_id for m in grp.members if m.status == "active" and m.user_id != current_user.id]
    dispatch_notification(
        db,
        user_ids=notify_ids,
        kind="scheduled_session",
        title=f"Class Scheduled in {grp.name}",
        body=f"{sess.title} starts at {payload.scheduled_start.strftime('%Y-%m-%d %H:%M UTC')}.",
        conversation_id=grp.conversation_id,
        sender_id=current_user.id,
        reference_type="scheduled_session",
        reference_id=sess.id,
        commit=False,
    )
    db.commit()
    db.refresh(sess)
    return {
        "id": sess.id,
        "group_id": grp.id,
        "course_id": grp.course_id,
        "title": sess.title,
        "scheduled_start": sess.scheduled_start,
        "duration_minutes": sess.duration_minutes,
        "status": sess.status,
    }


@router.post("/{group_id}/report", status_code=status.HTTP_201_CREATED)
def report_group_issue(
    group_id: int,
    payload: Optional[GroupReportRequest] = None,
    reason: Optional[str] = None,
    details: Optional[str] = None,
    message_id: Optional[int] = None,
    reported_user_id: Optional[int] = None,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    grp, _ = _require_group_member(db, group_id, current_user, allow_admin=True)
    final_reason = (payload.reason if payload else (reason or "")).strip()
    if len(final_reason) < 2:
        raise HTTPException(status_code=400, detail="Report reason must be at least 2 characters.")
    final_details = (payload.details if payload else details)
    rep = Report(
        reporter_id=current_user.id,
        report_type="group_message",
        reported_user_id=payload.reported_user_id if payload else reported_user_id,
        group_id=grp.id,
        conversation_id=grp.conversation_id,
        message_id=payload.message_id if payload else message_id,
        reason=final_reason,
        details=final_details.strip() if final_details else None,
        status="open",
    )
    db.add(rep)
    db.commit()
    db.refresh(rep)
    return {"submitted": True, "report_id": rep.id}
