from contextlib import contextmanager
from datetime import datetime, timezone
import json
import logging
import os
import re
import secrets
import uuid
from typing import Any, Dict, Iterator, List, Optional, Set, Tuple

from fastapi import (
    APIRouter,
    Depends,
    File,
    Form,
    HTTPException,
    Query,
    UploadFile,
    WebSocket,
    WebSocketDisconnect,
    status,
)
from fastapi.responses import FileResponse
from PIL import Image
from sqlalchemy import func, or_
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.api.deps import (
    get_current_user,
    get_teacher_assigned_course_ids,
    is_teacher_approved,
    is_teacher_assigned_to_course,
)
from app.core.config import settings
from app.database.session import get_db
from app.models.course import Course, CourseAssignment, Enrollment
from app.models.messaging import (
    AbuseReport,
    CallSession,
    ChatAttachment,
    ChatMessage,
    Conversation,
    ConversationParticipant,
    InAppNotification,
    UserBlock,
)
from app.models.study_group import GroupMember, StudyGroup
from app.models.user import User
from app.schemas.messaging import (
    AbuseReportCreate,
    ChatAttachmentResponse,
    ChatMessageResponse,
    ChatReplySnippet,
    ChatUserSummary,
    ConversationActionUpdate,
    ConversationParticipantResponse,
    ConversationReadRequest,
    ConversationSummaryResponse,
    DirectConversationCreate,
    FindInviteResponse,
    GroupConversationCreate,
    InAppNotificationResponse,
    MessageEditRequest,
    MessageForwardRequest,
    MessageSendRequest,
    MessagingPrivacyResponse,
    MessagingPrivacyUpdate,
    MessagingSummaryResponse,
    PushTokenRegister,
    RequestResponseAction,
    UsernameClaimRequest,
)
from app.services.messaging_ws import ws_manager
from app.services.push_service import PushNotificationService
from app.services.security import JWTError, jwt

logger = logging.getLogger(__name__)
router = APIRouter()

BASE_DIR = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
CHAT_ATTACHMENTS_DIR = os.path.join(BASE_DIR, "uploads", "chat_attachments")
os.makedirs(CHAT_ATTACHMENTS_DIR, exist_ok=True)

MAX_CHAT_ATTACHMENT_BYTES = 20 * 1024 * 1024  # 20 MB
ALLOWED_IMAGE_EXTS = {".jpg", ".jpeg", ".png", ".webp"}
ALLOWED_DOC_EXTS = {".pdf", ".docx", ".pptx", ".txt"}
ALLOWED_CHAT_EXTS = ALLOWED_IMAGE_EXTS | ALLOWED_DOC_EXTS
ALLOWED_PIL_FORMATS = {"JPEG", "PNG", "WEBP"}


def _utc_now() -> datetime:
    return datetime.now(timezone.utc)


def _normalize_digits(raw: str) -> str:
    return re.sub(r"\D+", "", raw or "")


def _get_block_flags(db: Session, viewer_id: int, other_id: int) -> Tuple[bool, bool]:
    if viewer_id == other_id:
        return False, False
    blocks = (
        db.query(UserBlock)
        .filter(
            or_(
                (UserBlock.blocker_id == viewer_id) & (UserBlock.blocked_id == other_id),
                (UserBlock.blocker_id == other_id) & (UserBlock.blocked_id == viewer_id),
            )
        )
        .all()
    )
    has_blocked = any(b.blocker_id == viewer_id and b.blocked_id == other_id for b in blocks)
    blocked_by = any(b.blocker_id == other_id and b.blocked_id == viewer_id for b in blocks)
    return has_blocked, blocked_by


def _blocked_user_ids(db: Session, viewer_id: int) -> Set[int]:
    rows = (
        db.query(UserBlock)
        .filter((UserBlock.blocker_id == viewer_id) | (UserBlock.blocked_id == viewer_id))
        .all()
    )
    ids: Set[int] = set()
    for r in rows:
        ids.add(r.blocked_id if r.blocker_id == viewer_id else r.blocker_id)
    return ids


def _to_chat_user(
    db: Session,
    target: User,
    viewer_id: int,
    *,
    block_pair: Optional[Tuple[bool, bool]] = None,
) -> ChatUserSummary:
    """Builds a privacy-safe user summary that NEVER exposes email or phone."""
    has_blocked, blocked_by = block_pair if block_pair is not None else _get_block_flags(db, viewer_id, target.id)
    allow_presence = bool(target.show_online_status) and not has_blocked and not blocked_by
    is_online = ws_manager.is_online(target.id) if allow_presence else False
    last_active = target.last_active if allow_presence else None
    return ChatUserSummary(
        id=target.id,
        full_name=target.full_name,
        username=target.username,
        role=target.role,
        institution=target.institution,
        department=target.department,
        qualification=target.qualification,
        education_level=target.education_level,
        avatar_url=target.avatar_url,
        is_online=is_online,
        last_active=last_active,
        has_blocked=has_blocked,
        blocked_by=blocked_by,
    )


def _require_participant(db: Session, conv_id: int, user_id: int) -> Tuple[Conversation, ConversationParticipant]:
    conv = db.query(Conversation).filter(Conversation.id == conv_id).first()
    if not conv:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Conversation not found.")
    part = (
        db.query(ConversationParticipant)
        .filter(
            ConversationParticipant.conversation_id == conv_id,
            ConversationParticipant.user_id == user_id,
        )
        .first()
    )
    if not part:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Not authorized to access this conversation.")
    return conv, part


def _has_teacher_student_course_link(db: Session, user_a: User, user_b: User) -> bool:
    teacher_user: Optional[User] = None
    student_id: Optional[int] = None
    if user_a.role == "teacher" and user_b.role == "student":
        teacher_user, student_id = user_a, user_b.id
    elif user_b.role == "teacher" and user_a.role == "student":
        teacher_user, student_id = user_b, user_a.id
    if teacher_user is None or student_id is None or not is_teacher_approved(teacher_user):
        return False

    enrollments = (
        db.query(Enrollment)
        .filter(
            Enrollment.student_id == student_id,
            Enrollment.course_id.isnot(None),
            Enrollment.status != "removed",
        )
        .all()
    )
    return any(
        e.course_id is not None and is_teacher_assigned_to_course(db, teacher_user.id, e.course_id)
        for e in enrollments
    )


def _serialize_attachment(att: ChatAttachment) -> ChatAttachmentResponse:
    return ChatAttachmentResponse(
        id=att.id,
        original_filename=att.original_filename,
        mime_type=att.mime_type,
        file_size=att.file_size,
        attachment_type=att.attachment_type,
        download_url=f"{settings.API_V1_STR}/messages/attachments/{att.id}",
        created_at=att.created_at,
    )


def _serialize_message(db: Session, msg: ChatMessage) -> ChatMessageResponse:
    sender = msg.sender or db.query(User).filter(User.id == msg.sender_id).first()
    reply_snippet: Optional[ChatReplySnippet] = None
    if msg.reply_to_message_id:
        parent = db.query(ChatMessage).filter(ChatMessage.id == msg.reply_to_message_id).first()
        if parent:
            p_sender = db.query(User).filter(User.id == parent.sender_id).first()
            reply_snippet = ChatReplySnippet(
                id=parent.id,
                sender_id=parent.sender_id,
                sender_name=p_sender.full_name if p_sender else "User",
                body="This message was deleted" if parent.is_deleted else parent.body,
                is_deleted=parent.is_deleted,
            )

    forwarded_name: Optional[str] = None
    if msg.forwarded_from_user_id:
        fwd_user = db.query(User).filter(User.id == msg.forwarded_from_user_id).first()
        if fwd_user:
            forwarded_name = fwd_user.full_name

    attachments_list: List[ChatAttachmentResponse] = []
    if not msg.is_deleted:
        atts = (
            db.query(ChatAttachment)
            .filter(ChatAttachment.message_id == msg.id)
            .order_by(ChatAttachment.id.asc())
            .all()
        )
        attachments_list = [_serialize_attachment(a) for a in atts]

    return ChatMessageResponse(
        id=msg.id,
        conversation_id=msg.conversation_id,
        sender_id=msg.sender_id,
        sender_name=sender.full_name if sender else "User",
        sender_role=sender.role if sender else "student",
        sender_avatar_url=sender.avatar_url if sender else None,
        client_msg_id=msg.client_msg_id,
        message_type=msg.message_type,
        body="This message was deleted" if msg.is_deleted else msg.body,
        reply_to=reply_snippet,
        forwarded_from_name=forwarded_name,
        is_edited=msg.is_edited,
        edited_at=msg.edited_at,
        is_deleted=msg.is_deleted,
        is_pinned=bool(getattr(msg, "is_pinned", False)),
        is_announcement=bool(getattr(msg, "is_announcement", False)),
        delivery_status=msg.delivery_status,
        attachments=attachments_list,
        created_at=msg.created_at or _utc_now(),
    )


def _serialize_conversation(
    db: Session,
    conv: Conversation,
    my_part: ConversationParticipant,
    viewer_id: int,
) -> ConversationSummaryResponse:
    parts = (
        db.query(ConversationParticipant)
        .filter(ConversationParticipant.conversation_id == conv.id)
        .all()
    )
    peer_summary: Optional[ChatUserSummary] = None
    peer_req_status = "accepted"
    if conv.kind == "direct":
        other_part = next((p for p in parts if p.user_id != viewer_id), None)
        if other_part:
            peer_req_status = other_part.request_status
            other_user = db.query(User).filter(User.id == other_part.user_id).first()
            if other_user:
                peer_summary = _to_chat_user(db, other_user, viewer_id)

    last_sender_id: Optional[int] = None
    last_status: Optional[str] = None
    if conv.last_message_id:
        last_msg = db.query(ChatMessage).filter(ChatMessage.id == conv.last_message_id).first()
        if last_msg and (my_part.cleared_before_message_id is None or last_msg.id > my_part.cleared_before_message_id):
            last_sender_id = last_msg.sender_id
            last_status = last_msg.delivery_status

    preview = conv.last_message_preview
    if conv.last_message_id and my_part.cleared_before_message_id and conv.last_message_id <= my_part.cleared_before_message_id:
        preview = None

    return ConversationSummaryResponse(
        id=conv.id,
        kind=conv.kind,
        title=conv.title,
        description=conv.description,
        course_id=conv.course_id,
        peer=peer_summary,
        participants_count=len(parts),
        request_status=my_part.request_status,
        peer_request_status=peer_req_status,
        is_pinned=my_part.is_pinned,
        is_muted=my_part.is_muted,
        is_archived=my_part.is_archived,
        unread_count=my_part.unread_count,
        last_message_id=conv.last_message_id,
        last_message_preview=preview,
        last_message_sender_id=last_sender_id,
        last_message_delivery_status=last_status,
        last_message_at=conv.last_message_at,
        updated_at=conv.updated_at,
    )


def _preview_for_message(message_type: str, body: str, attachments: List[ChatAttachment]) -> str:
    cleaned = (body or "").strip()
    if cleaned:
        return cleaned[:140]
    if attachments:
        first = attachments[0]
        if first.attachment_type == "image":
            return "Photo" if len(attachments) == 1 else f"{len(attachments)} photos"
        return f"File: {first.original_filename}"[:140]
    if message_type == "image":
        return "Photo"
    if message_type == "file":
        return "Attachment"
    return ""


def _persist_and_broadcast_message(
    db: Session,
    *,
    conv: Conversation,
    sender_part: ConversationParticipant,
    sender: User,
    payload: MessageSendRequest,
    forwarded_from_user_id: Optional[int] = None,
) -> Tuple[ChatMessageResponse, List[int], List[Dict[str, Any]]]:
    if sender_part.request_status == "declined":
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="You declined this message request.",
        )

    all_parts = (
        db.query(ConversationParticipant)
        .filter(ConversationParticipant.conversation_id == conv.id)
        .all()
    )
    if conv.kind == "direct":
        other_parts = [p for p in all_parts if p.user_id != sender.id]
        for op in other_parts:
            has_blocked, blocked_by = _get_block_flags(db, sender.id, op.user_id)
            if has_blocked or blocked_by:
                raise HTTPException(
                    status_code=status.HTTP_403_FORBIDDEN,
                    detail="Messaging is blocked between these users.",
                )
            if op.request_status == "declined":
                raise HTTPException(
                    status_code=status.HTTP_403_FORBIDDEN,
                    detail="Your message request was declined.",
                )

    # Idempotency check using client-generated client_msg_id
    existing = (
        db.query(ChatMessage)
        .filter(
            ChatMessage.conversation_id == conv.id,
            ChatMessage.client_msg_id == payload.client_msg_id,
        )
        .first()
    )
    if existing:
        if existing.sender_id != sender.id:
            raise HTTPException(status_code=status.HTTP_409_CONFLICT, detail="Client message ID collision.")
        return _serialize_message(db, existing), [], []

    # Validate attachments belong to uploader & are unbound (or bound to same conv)
    attached_rows: List[ChatAttachment] = []
    if payload.attachment_ids:
        attached_rows = (
            db.query(ChatAttachment)
            .filter(
                ChatAttachment.id.in_(payload.attachment_ids),
                ChatAttachment.uploader_id == sender.id,
            )
            .all()
        )
        if len(attached_rows) != len(set(payload.attachment_ids)):
            raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="One or more attachments are invalid.")
        for att in attached_rows:
            if att.message_id is not None:
                raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Attachment already used.")

    body_text = (payload.body or "").strip()
    if not body_text and not attached_rows:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Message text or attachment is required.")

    effective_type = payload.message_type
    if attached_rows and effective_type == "text":
        effective_type = "image" if all(a.attachment_type == "image" for a in attached_rows) else "file"

    if payload.reply_to_message_id:
        reply_target = (
            db.query(ChatMessage)
            .filter(
                ChatMessage.id == payload.reply_to_message_id,
                ChatMessage.conversation_id == conv.id,
            )
            .first()
        )
        if not reply_target:
            raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Reply target message not found.")

    other_user_ids = [p.user_id for p in all_parts if p.user_id != sender.id]
    any_recipient_online = any(ws_manager.is_online(uid) for uid in other_user_ids)
    now = _utc_now()

    msg = ChatMessage(
        conversation_id=conv.id,
        sender_id=sender.id,
        client_msg_id=payload.client_msg_id,
        message_type=effective_type,
        body=body_text,
        reply_to_message_id=payload.reply_to_message_id,
        forwarded_from_user_id=forwarded_from_user_id,
        delivery_status="delivered" if any_recipient_online else "sent",
    )
    db.add(msg)
    try:
        db.flush()
    except IntegrityError:
        db.rollback()
        existing = (
            db.query(ChatMessage)
            .filter(
                ChatMessage.conversation_id == conv.id,
                ChatMessage.client_msg_id == payload.client_msg_id,
            )
            .first()
        )
        if existing and existing.sender_id == sender.id:
            return _serialize_message(db, existing), [], []
        raise

    for att in attached_rows:
        att.conversation_id = conv.id
        att.message_id = msg.id

    # If recipient replies to a pending message request, auto-accept the request
    if sender_part.request_status == "pending":
        sender_part.request_status = "accepted"
    sender_part.is_deleted_for_user = False
    sender_part.last_read_message_id = msg.id
    sender_part.unread_count = 0

    preview = _preview_for_message(effective_type, body_text, attached_rows)
    conv.last_message_id = msg.id
    conv.last_message_preview = preview
    conv.last_message_at = now
    conv.updated_at = now

    notifications_to_dispatch: List[Dict[str, Any]] = []
    for part in all_parts:
        if part.user_id == sender.id:
            continue
        part.is_deleted_for_user = False
        part.unread_count = (part.unread_count or 0) + 1
        recipient = db.query(User).filter(User.id == part.user_id).first()
        if recipient and not part.is_muted and recipient.notify_messages:
            notif_kind = "message_request" if part.request_status == "pending" else "message"
            title = (
                f"{sender.full_name} sent a message request"
                if notif_kind == "message_request"
                else (conv.title if conv.kind == "group" and conv.title else sender.full_name)
            )
            notif_body = preview or "Sent an attachment"
            notif = InAppNotification(
                user_id=recipient.id,
                kind=notif_kind,
                title=title[:155],
                body=notif_body,
                conversation_id=conv.id,
                sender_id=sender.id,
                is_read=False,
            )
            db.add(notif)
            db.flush()
            notifications_to_dispatch.append(
                {
                    "user_id": recipient.id,
                    "device_token": recipient.fcm_device_token,
                    "notification": {
                        "id": notif.id,
                        "kind": notif.kind,
                        "title": notif.title,
                        "body": notif.body,
                        "conversation_id": conv.id,
                        "sender_id": sender.id,
                        "is_read": False,
                        "created_at": (notif.created_at or now).isoformat(),
                    },
                }
            )

    db.commit()
    db.refresh(msg)
    serialized = _serialize_message(db, msg)
    participant_ids = [p.user_id for p in all_parts]
    return serialized, participant_ids, notifications_to_dispatch


def _dispatch_realtime_and_push(
    serialized_msg: ChatMessageResponse,
    participant_ids: List[int],
    notifications_to_dispatch: List[Dict[str, Any]],
) -> None:
    if not participant_ids:
        return
    msg_dict = serialized_msg.model_dump(mode="json")
    ws_manager.broadcast_sync(
        participant_ids,
        {
            "event": "message.new",
            "conversation_id": serialized_msg.conversation_id,
            "message": msg_dict,
        },
    )
    for item in notifications_to_dispatch:
        uid = item["user_id"]
        notif_dict = item["notification"]
        ws_manager.broadcast_sync(
            [uid],
            {
                "event": "notification.new",
                "notification": notif_dict,
            },
        )
        PushNotificationService.send_chat_notification(
            device_token=item.get("device_token"),
            title=notif_dict["title"],
            body=notif_dict["body"],
            conversation_id=serialized_msg.conversation_id,
            kind=notif_dict["kind"],
        )


def _mark_conversation_read_internal(
    db: Session,
    *,
    conv_id: int,
    reader: User,
    my_part: ConversationParticipant,
    last_read_message_id: Optional[int] = None,
) -> Tuple[int, List[int], int]:
    latest_query = db.query(ChatMessage).filter(ChatMessage.conversation_id == conv_id)
    if last_read_message_id is not None:
        latest_query = latest_query.filter(ChatMessage.id <= last_read_message_id)
    latest_msg = latest_query.order_by(ChatMessage.id.desc()).first()
    effective_read_id = latest_msg.id if latest_msg else (my_part.last_read_message_id or 0)

    if effective_read_id > 0:
        db.query(ChatMessage).filter(
            ChatMessage.conversation_id == conv_id,
            ChatMessage.id <= effective_read_id,
            ChatMessage.sender_id != reader.id,
            ChatMessage.delivery_status != "read",
        ).update({ChatMessage.delivery_status: "read"}, synchronize_session=False)

    if effective_read_id > (my_part.last_read_message_id or 0):
        my_part.last_read_message_id = effective_read_id
    my_part.unread_count = 0

    db.query(InAppNotification).filter(
        InAppNotification.user_id == reader.id,
        InAppNotification.conversation_id == conv_id,
        InAppNotification.is_read == False,
    ).update({InAppNotification.is_read: True}, synchronize_session=False)

    db.commit()

    all_parts = (
        db.query(ConversationParticipant)
        .filter(ConversationParticipant.conversation_id == conv_id)
        .all()
    )
    other_ids = [p.user_id for p in all_parts if p.user_id != reader.id]
    return effective_read_id, other_ids, len(other_ids)


# ==================================================
# PRIVACY, DISCOVERABILITY, PUSH & USERNAME INVITES
# ==================================================


@router.get("/privacy", response_model=MessagingPrivacyResponse)
def get_messaging_privacy(current_user: User = Depends(get_current_user)):
    return MessagingPrivacyResponse(
        allow_email_discovery=bool(current_user.allow_email_discovery),
        allow_phone_discovery=bool(current_user.allow_phone_discovery),
        allow_message_requests=bool(current_user.allow_message_requests),
        show_online_status=bool(current_user.show_online_status),
        notify_messages=bool(current_user.notify_messages),
        push_configured=PushNotificationService.is_configured(),
    )


@router.patch("/privacy", response_model=MessagingPrivacyResponse)
def update_messaging_privacy(
    payload: MessagingPrivacyUpdate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    if payload.allow_email_discovery is not None:
        current_user.allow_email_discovery = payload.allow_email_discovery
    if payload.allow_phone_discovery is not None:
        current_user.allow_phone_discovery = payload.allow_phone_discovery
    if payload.allow_message_requests is not None:
        current_user.allow_message_requests = payload.allow_message_requests
    if payload.show_online_status is not None:
        current_user.show_online_status = payload.show_online_status
    if payload.notify_messages is not None:
        current_user.notify_messages = payload.notify_messages
    current_user.updated_at = _utc_now()
    db.commit()
    db.refresh(current_user)
    return get_messaging_privacy(current_user)


@router.get("/push/status")
def get_push_status(current_user: User = Depends(get_current_user)):
    return {
        "push_configured": PushNotificationService.is_configured(),
        "has_device_token": bool(current_user.fcm_device_token),
        "notify_messages": bool(current_user.notify_messages),
    }


@router.post("/push-token")
def register_push_token(
    payload: PushTokenRegister,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    current_user.fcm_device_token = payload.fcm_device_token.strip()
    db.commit()
    return {
        "saved": True,
        "push_configured": PushNotificationService.is_configured(),
    }


@router.delete("/push-token")
def unregister_push_token(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    current_user.fcm_device_token = None
    db.commit()
    return {"removed": True}


@router.patch("/me/username")
def claim_my_username(
    payload: UsernameClaimRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    taken = (
        db.query(User)
        .filter(func.lower(User.username) == payload.username, User.id != current_user.id)
        .first()
    )
    if taken:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="That username is already taken.",
        )
    current_user.username = payload.username
    current_user.updated_at = _utc_now()
    db.commit()
    db.refresh(current_user)
    return {
        "username": current_user.username,
        "invite_link": f"smartlearn://connect/@{current_user.username}",
    }


@router.get("/me/invite")
def get_my_invite(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    return {
        "username": current_user.username,
        "invite_link": f"smartlearn://connect/@{current_user.username}" if current_user.username else None,
        "user": _to_chat_user(db, current_user, current_user.id),
    }


@router.get("/invite/{username}", response_model=FindInviteResponse)
def resolve_username_invite(
    username: str,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    cleaned = username.strip().lstrip("@").lower()
    if not cleaned:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Username is required.")
    target = (
        db.query(User)
        .filter(
            func.lower(User.username) == cleaned,
            User.is_active == True,
            User.profile_visibility != "private",
        )
        .first()
    )
    if not target or target.id == current_user.id:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="User not found for this invite.")
    has_blocked, blocked_by = _get_block_flags(db, current_user.id, target.id)
    if has_blocked or blocked_by:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Unable to connect with this user.")
    return FindInviteResponse(
        user=_to_chat_user(db, target, current_user.id, block_pair=(has_blocked, blocked_by)),
        invite_link=f"smartlearn://connect/@{target.username}",
    )


# ==================================================
# FIND & CONNECT (STRICT PRIVACY SEARCH & DIRECTORIES)
# ==================================================


@router.get("/search", response_model=List[ChatUserSummary])
def search_users_to_connect(
    q: str = Query("", max_length=120),
    mode: str = Query("username"),  # username, email, phone, name, all
    role: Optional[str] = Query(None),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    cleaned = q.strip()
    mode_norm = mode.strip().lower()
    if mode_norm not in {"username", "email", "phone", "name", "all"}:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Invalid search mode.")
    if mode_norm != "name" and len(cleaned) < 2:
        raise HTTPException(status_code=status.HTTP_422_UNPROCESSABLE_ENTITY, detail="Query must be at least 2 characters.")

    blocked_ids = _blocked_user_ids(db, current_user.id)
    results_map: Dict[int, User] = {}

    def _collect(user_row: Optional[User]) -> None:
        if not user_row or user_row.id == current_user.id:
            return
        if not user_row.is_active or user_row.is_suspended or user_row.deleted_at is not None:
            return
        if user_row.profile_visibility == "private":
            return
        if user_row.id in blocked_ids:
            return
        results_map[user_row.id] = user_row

    if mode_norm == "name":
        name_query = db.query(User).filter(
            User.is_active == True,
            User.is_suspended == False,
            User.deleted_at.is_(None),
            User.profile_visibility != "private",
            User.id != current_user.id,
        )
        if role and role.strip().lower() in {"student", "teacher"}:
            name_query = name_query.filter(User.role == role.strip().lower())
        if cleaned:
            term_clean = cleaned.lstrip("@")
            term = f"%{term_clean}%"
            name_query = name_query.filter(
                or_(
                    User.full_name.ilike(term),
                    User.username.ilike(term),
                    User.department.ilike(term),
                    User.institution.ilike(term),
                )
            )
        for cand in name_query.order_by(User.full_name.asc()).limit(50).all():
            _collect(cand)
        return [_to_chat_user(db, u, current_user.id) for u in results_map.values()]

    # Allow invite link paste directly in username/all search (smartlearn://connect/@username)
    invite_match = re.search(r"@([a-zA-Z0-9._]{3,30})", cleaned)
    if mode_norm in {"username", "all"}:
        uname = (invite_match.group(1) if invite_match else cleaned).strip().lstrip("@").lower()
        if uname:
            # 1. Exact username match
            u = db.query(User).filter(func.lower(User.username) == uname).first()
            if u:
                _collect(u)
            # 2. Prefix/partial username match
            partial_matches = (
                db.query(User)
                .filter(
                    User.username.ilike(f"%{uname}%"),
                    User.is_active == True,
                    User.deleted_at.is_(None),
                )
                .limit(20)
                .all()
            )
            for cand in partial_matches:
                _collect(cand)
            # 3. Fallback: match by full_name or email prefix if no username match
            if not results_map:
                name_matches = (
                    db.query(User)
                    .filter(
                        or_(
                            User.full_name.ilike(f"%{uname}%"),
                            User.email.ilike(f"{uname}%"),
                        ),
                        User.is_active == True,
                        User.deleted_at.is_(None),
                    )
                    .limit(20)
                    .all()
                )
                for cand in name_matches:
                    _collect(cand)

    if mode_norm in {"email", "all"} and "@" in cleaned and not cleaned.startswith("@"):
        email_norm = cleaned.lower()
        u = (
            db.query(User)
            .filter(
                func.lower(User.email) == email_norm,
                User.is_verified == True,
                User.allow_email_discovery == True,
            )
            .first()
        )
        _collect(u)

    if mode_norm in {"phone", "all"}:
        digits = _normalize_digits(cleaned)
        if len(digits) >= 7:
            phone_candidates = (
                db.query(User)
                .filter(
                    User.allow_phone_discovery == True,
                    User.phone.isnot(None),
                    User.is_active == True,
                )
                .all()
            )
            for cand in phone_candidates:
                cand_digits = _normalize_digits(cand.phone or "")
                if not cand_digits:
                    continue
                if cand_digits == digits or (len(digits) >= 9 and len(cand_digits) >= 9 and cand_digits[-9:] == digits[-9:]):
                    _collect(cand)

    return [_to_chat_user(db, u, current_user.id) for u in results_map.values()]


@router.get("/directory/teachers", response_model=List[ChatUserSummary])
def list_teacher_directory(
    q: Optional[str] = None,
    institution: Optional[str] = None,
    department: Optional[str] = None,
    course_id: Optional[int] = None,
    limit: int = Query(40, ge=1, le=100),
    offset: int = Query(0, ge=0),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    blocked_ids = _blocked_user_ids(db, current_user.id)
    query = db.query(User).filter(
        User.role == "teacher",
        User.is_active == True,
        User.is_suspended == False,
        User.deleted_at.is_(None),
        User.verification_status == "APPROVED",
        User.profile_visibility != "private",
        User.id != current_user.id,
    )
    if blocked_ids:
        query = query.filter(~User.id.in_(blocked_ids))
    if institution and institution.strip():
        query = query.filter(User.institution.ilike(f"%{institution.strip()}%"))
    if department and department.strip():
        query = query.filter(User.department.ilike(f"%{department.strip()}%"))
    if course_id is not None:
        course = db.query(Course).filter(Course.id == course_id, Course.deleted_at.is_(None)).first()
        if not course:
            return []
        assigned_tids = {
            r[0]
            for r in db.query(CourseAssignment.teacher_id)
            .filter(CourseAssignment.course_id == course_id, CourseAssignment.is_active == True)
            .all()
        }
        if course.teacher_id:
            assigned_tids.add(course.teacher_id)
        if not assigned_tids:
            return []
        query = query.filter(User.id.in_(assigned_tids))
    if q and q.strip():
        clean_q = q.strip().lstrip("@")
        term = f"%{clean_q}%"
        course_teacher_ids = [
            c.teacher_id
            for c in db.query(Course.teacher_id)
            .filter(Course.deleted_at.is_(None), or_(Course.title.ilike(term), Course.tags.ilike(term)))
            .all()
        ]
        filters = [
            User.full_name.ilike(term),
            User.username.ilike(term),
            User.institution.ilike(term),
            User.department.ilike(term),
            User.qualification.ilike(term),
        ]
        if course_teacher_ids:
            filters.append(User.id.in_(course_teacher_ids))
        query = query.filter(or_(*filters))

    rows = query.order_by(User.full_name.asc()).offset(offset).limit(limit).all()
    return [_to_chat_user(db, u, current_user.id) for u in rows]


@router.get("/directory/students", response_model=List[ChatUserSummary])
def list_authorized_student_directory(
    q: Optional[str] = None,
    course_id: Optional[int] = None,
    limit: int = Query(40, ge=1, le=100),
    offset: int = Query(0, ge=0),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    if current_user.role not in {"teacher", "admin"}:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Student directory access is restricted to authorized teachers.",
        )
    if current_user.role == "teacher" and not is_teacher_approved(current_user):
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Teacher approval is required before viewing enrolled students.",
        )

    blocked_ids = _blocked_user_ids(db, current_user.id)
    if current_user.role == "admin":
        authorized_ids: Optional[Set[int]] = None
    else:
        authorized_ids = set()
        if course_id is not None:
            if not is_teacher_assigned_to_course(db, current_user.id, course_id):
                raise HTTPException(
                    status_code=status.HTTP_403_FORBIDDEN,
                    detail="Not authorized to list students for this course.",
                )
            enrolled = (
                db.query(Enrollment.student_id)
                .filter(Enrollment.course_id == course_id, Enrollment.status != "removed")
                .all()
            )
            authorized_ids.update(r[0] for r in enrolled)
        else:
            teacher_course_ids = get_teacher_assigned_course_ids(db, current_user.id)
            if teacher_course_ids:
                enrolled = (
                    db.query(Enrollment.student_id)
                    .filter(Enrollment.course_id.in_(teacher_course_ids), Enrollment.status != "removed")
                    .all()
                )
                authorized_ids.update(r[0] for r in enrolled)

            # Students who already have an authorized conversation with this teacher
            my_conv_ids = [
                r[0]
                for r in db.query(ConversationParticipant.conversation_id)
                .filter(ConversationParticipant.user_id == current_user.id)
                .all()
            ]
            if my_conv_ids:
                peers = (
                    db.query(ConversationParticipant.user_id)
                    .filter(
                        ConversationParticipant.conversation_id.in_(my_conv_ids),
                        ConversationParticipant.user_id != current_user.id,
                    )
                    .all()
                )
                authorized_ids.update(r[0] for r in peers)

    query = db.query(User).filter(
        User.role == "student",
        User.is_active == True,
        User.is_suspended == False,
        User.deleted_at.is_(None),
        User.id != current_user.id,
    )
    if authorized_ids is not None:
        if not authorized_ids:
            return []
        query = query.filter(User.id.in_(authorized_ids))
    if blocked_ids:
        query = query.filter(~User.id.in_(blocked_ids))
    if q and q.strip():
        clean_q = q.strip().lstrip("@")
        term = f"%{clean_q}%"
        query = query.filter(
            or_(
                User.full_name.ilike(term),
                User.username.ilike(term),
                User.department.ilike(term),
                User.institution.ilike(term),
            )
        )

    rows = query.order_by(User.full_name.asc()).offset(offset).limit(limit).all()
    return [_to_chat_user(db, u, current_user.id) for u in rows]


# ==================================================
# SUMMARY, CONVERSATIONS & REQUESTS
# ==================================================


@router.get("/summary", response_model=MessagingSummaryResponse)
def get_messaging_summary(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    parts = (
        db.query(ConversationParticipant)
        .filter(
            ConversationParticipant.user_id == current_user.id,
            ConversationParticipant.is_deleted_for_user == False,
        )
        .all()
    )
    total_unread = sum(
        (p.unread_count or 0)
        for p in parts
        if p.request_status == "accepted" and not p.is_archived
    )
    pending_requests = sum(
        1 for p in parts if p.request_status == "pending" and not p.is_archived
    )
    unread_notifs = (
        db.query(InAppNotification)
        .filter(InAppNotification.user_id == current_user.id, InAppNotification.is_read == False)
        .count()
    )
    return MessagingSummaryResponse(
        total_unread_messages=total_unread,
        pending_requests_count=pending_requests,
        unread_notifications_count=unread_notifs,
        push_configured=PushNotificationService.is_configured(),
    )


@router.get("/conversations", response_model=List[ConversationSummaryResponse])
def list_conversations(
    tab: str = Query("all"),  # all, unread, students, teachers, requests, archived
    q: Optional[str] = None,
    limit: int = Query(30, ge=1, le=100),
    offset: int = Query(0, ge=0),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    tab_norm = tab.strip().lower()
    if tab_norm not in {"all", "unread", "students", "teachers", "requests", "archived"}:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Invalid tab filter.")

    my_parts = (
        db.query(ConversationParticipant)
        .join(Conversation, Conversation.id == ConversationParticipant.conversation_id)
        .filter(
            ConversationParticipant.user_id == current_user.id,
            ConversationParticipant.is_deleted_for_user == False,
            ConversationParticipant.request_status != "declined",
        )
        .order_by(
            ConversationParticipant.is_pinned.desc(),
            func.coalesce(Conversation.last_message_at, Conversation.created_at).desc(),
        )
        .all()
    )

    search_term = q.strip().lower() if q and q.strip() else None
    items: List[ConversationSummaryResponse] = []
    for part in my_parts:
        conv = part.conversation
        if tab_norm == "archived":
            if not part.is_archived:
                continue
        else:
            if part.is_archived:
                continue
            if tab_norm == "requests":
                if part.request_status != "pending":
                    continue
            elif part.request_status == "pending":
                # Keep pending inbound requests separated into the Requests section
                continue

        summary = _serialize_conversation(db, conv, part, current_user.id)

        if tab_norm == "unread" and summary.unread_count <= 0:
            continue
        if tab_norm == "students":
            if conv.kind == "direct":
                if not summary.peer or summary.peer.role != "student":
                    continue
            else:
                continue
        if tab_norm == "teachers":
            if conv.kind == "direct":
                if not summary.peer or summary.peer.role != "teacher":
                    continue
            else:
                continue

        if search_term:
            haystack = " ".join(
                filter(
                    None,
                    [
                        summary.title,
                        summary.peer.full_name if summary.peer else None,
                        summary.peer.username if summary.peer else None,
                        summary.peer.department if summary.peer else None,
                        summary.peer.institution if summary.peer else None,
                        summary.last_message_preview,
                    ],
                )
            ).lower()
            if search_term not in haystack:
                continue

        items.append(summary)

    return items[offset : offset + limit]


@router.post("/conversations/direct", response_model=ConversationSummaryResponse)
def create_or_get_direct_conversation(
    payload: DirectConversationCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    target: Optional[User] = None
    if payload.target_user_id is not None:
        target = db.query(User).filter(User.id == payload.target_user_id, User.is_active == True, User.deleted_at.is_(None)).first()
    elif payload.username:
        uname = payload.username.strip().lstrip("@").lower()
        target = db.query(User).filter(func.lower(User.username) == uname, User.is_active == True, User.deleted_at.is_(None)).first()

    if not target:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Target user not found.")
    if target.id == current_user.id:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Cannot start a conversation with yourself.")

    has_blocked, blocked_by = _get_block_flags(db, current_user.id, target.id)
    if has_blocked or blocked_by:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Cannot message a blocked user.")

    low_id, high_id = sorted([current_user.id, target.id])
    direct_key = f"{low_id}:{high_id}"

    existing = db.query(Conversation).filter(Conversation.direct_key == direct_key).first()
    if existing:
        my_part = (
            db.query(ConversationParticipant)
            .filter(
                ConversationParticipant.conversation_id == existing.id,
                ConversationParticipant.user_id == current_user.id,
            )
            .first()
        )
        if my_part:
            my_part.is_deleted_for_user = False
            my_part.is_archived = False
            my_part.request_status = "accepted"
            # Ensure target user is also accepted so chat is open for both
            other_part = (
                db.query(ConversationParticipant)
                .filter(
                    ConversationParticipant.conversation_id == existing.id,
                    ConversationParticipant.user_id != current_user.id,
                )
                .first()
            )
            if other_part and other_part.request_status != "accepted":
                other_part.request_status = "accepted"
            db.commit()
            return _serialize_conversation(db, existing, my_part, current_user.id)

    conv = Conversation(
        kind="direct",
        created_by_id=current_user.id,
        direct_key=direct_key,
    )
    db.add(conv)
    db.flush()

    my_part = ConversationParticipant(
        conversation_id=conv.id,
        user_id=current_user.id,
        role_in_conv="owner",
        request_status="accepted",
    )
    # Direct conversations between students and teachers are accepted immediately
    target_part = ConversationParticipant(
        conversation_id=conv.id,
        user_id=target.id,
        role_in_conv="member",
        request_status="accepted",
    )
    db.add(my_part)
    db.add(target_part)

    if target.notify_messages:
        notif = InAppNotification(
            user_id=target.id,
            kind="message",
            title=f"Connected with {current_user.full_name}",
            body=f"{current_user.full_name} started a conversation with you on SmartLearn.",
            conversation_id=conv.id,
            sender_id=current_user.id,
            is_read=False,
        )
        db.add(notif)

    db.commit()
    db.refresh(conv)
    db.refresh(my_part)
    return _serialize_conversation(db, conv, my_part, current_user.id)


@router.post("/conversations/groups", response_model=ConversationSummaryResponse, status_code=status.HTTP_201_CREATED)
def create_class_group_conversation(
    payload: GroupConversationCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    if current_user.role not in {"teacher", "admin"}:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Only teachers or administrators can create class group conversations.",
        )
    if current_user.role == "teacher" and not is_teacher_approved(current_user):
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Teacher verification approval is required before creating groups.",
        )

    member_ids: Set[int] = set(payload.member_user_ids)
    if payload.course_id is not None:
        course = db.query(Course).filter(Course.id == payload.course_id, Course.deleted_at.is_(None)).first()
        if not course:
            raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Course not found.")
        if current_user.role != "admin" and not is_teacher_assigned_to_course(db, current_user.id, course.id):
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Only the assigned course instructor can create a group chat for this course.",
            )
        enrolled_rows = (
            db.query(Enrollment.student_id)
            .filter(Enrollment.course_id == payload.course_id, Enrollment.status != "removed")
            .all()
        )
        member_ids.update(r[0] for r in enrolled_rows)

    member_ids.discard(current_user.id)
    blocked_ids = _blocked_user_ids(db, current_user.id)
    valid_members: List[User] = []
    if member_ids:
        valid_members = (
            db.query(User)
            .filter(User.id.in_(member_ids), User.is_active == True)
            .all()
        )
    valid_members = [m for m in valid_members if m.id not in blocked_ids]

    conv = Conversation(
        kind="group",
        title=payload.title.strip(),
        description=payload.description.strip() if payload.description else None,
        course_id=payload.course_id,
        created_by_id=current_user.id,
        last_message_at=_utc_now(),
    )
    db.add(conv)
    db.flush()

    owner_part = ConversationParticipant(
        conversation_id=conv.id,
        user_id=current_user.id,
        role_in_conv="owner",
        request_status="accepted",
    )
    db.add(owner_part)

    for m in valid_members:
        db.add(
            ConversationParticipant(
                conversation_id=conv.id,
                user_id=m.id,
                role_in_conv="member",
                request_status="accepted",
            )
        )
        if m.notify_messages:
            db.add(
                InAppNotification(
                    user_id=m.id,
                    kind="group_invite",
                    title=f"Added to {conv.title}",
                    body=f"{current_user.full_name} added you to class conversation {conv.title}.",
                    conversation_id=conv.id,
                    sender_id=current_user.id,
                    is_read=False,
                )
            )

    db.commit()
    db.refresh(conv)
    db.refresh(owner_part)
    return _serialize_conversation(db, conv, owner_part, current_user.id)


@router.get("/conversations/{conv_id}/participants", response_model=List[ConversationParticipantResponse])
def list_conversation_participants(
    conv_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    _, _ = _require_participant(db, conv_id, current_user.id)
    parts = (
        db.query(ConversationParticipant)
        .filter(ConversationParticipant.conversation_id == conv_id)
        .all()
    )
    res: List[ConversationParticipantResponse] = []
    for p in parts:
        u = db.query(User).filter(User.id == p.user_id).first()
        if u:
            res.append(
                ConversationParticipantResponse(
                    user=_to_chat_user(db, u, current_user.id),
                    role_in_conv=p.role_in_conv,
                    request_status=p.request_status,
                )
            )
    return res


@router.post("/conversations/{conv_id}/request-response", response_model=ConversationSummaryResponse)
def respond_to_message_request(
    conv_id: int,
    payload: RequestResponseAction,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    conv, my_part = _require_participant(db, conv_id, current_user.id)
    if payload.action == "accept":
        my_part.request_status = "accepted"
        my_part.is_archived = False
        # Notify the initiator when accepted
        other = (
            db.query(ConversationParticipant)
            .filter(
                ConversationParticipant.conversation_id == conv.id,
                ConversationParticipant.user_id != current_user.id,
            )
            .first()
        )
        if other:
            other_user = db.query(User).filter(User.id == other.user_id).first()
            if other_user and other_user.notify_messages:
                db.add(
                    InAppNotification(
                        user_id=other_user.id,
                        kind="request_accepted",
                        title=f"{current_user.full_name} accepted your request",
                        body="You can now message each other in SmartLearn.",
                        conversation_id=conv.id,
                        sender_id=current_user.id,
                        is_read=False,
                    )
                )
        db.commit()
        ws_manager.broadcast_sync(
            [p.user_id for p in conv.participants],
            {
                "event": "request.updated",
                "conversation_id": conv.id,
                "status": "accepted",
                "actor_id": current_user.id,
            },
        )
    else:
        my_part.request_status = "declined"
        my_part.unread_count = 0
        db.commit()

    db.refresh(my_part)
    return _serialize_conversation(db, conv, my_part, current_user.id)


@router.patch("/conversations/{conv_id}", response_model=ConversationSummaryResponse)
def update_conversation_settings(
    conv_id: int,
    payload: ConversationActionUpdate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    conv, my_part = _require_participant(db, conv_id, current_user.id)
    if payload.is_pinned is not None:
        my_part.is_pinned = payload.is_pinned
    if payload.is_muted is not None:
        my_part.is_muted = payload.is_muted
    if payload.is_archived is not None:
        my_part.is_archived = payload.is_archived
    db.commit()
    db.refresh(my_part)
    return _serialize_conversation(db, conv, my_part, current_user.id)


@router.delete("/conversations/{conv_id}")
def delete_conversation_for_user(
    conv_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    conv, my_part = _require_participant(db, conv_id, current_user.id)
    my_part.is_deleted_for_user = True
    my_part.unread_count = 0
    if conv.last_message_id:
        my_part.cleared_before_message_id = conv.last_message_id
    db.commit()
    return {"deleted": True, "conversation_id": conv_id}


# ==================================================
# MESSAGES: HISTORY, SEND, EDIT, DELETE, FORWARD, READ
# ==================================================


@router.get("/conversations/{conv_id}/messages", response_model=List[ChatMessageResponse])
def get_conversation_messages(
    conv_id: int,
    before_id: Optional[int] = Query(None, ge=1),
    after_id: Optional[int] = Query(None, ge=0),
    limit: int = Query(30, ge=1, le=100),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    _, my_part = _require_participant(db, conv_id, current_user.id)
    query = db.query(ChatMessage).filter(ChatMessage.conversation_id == conv_id)
    if my_part.cleared_before_message_id:
        query = query.filter(ChatMessage.id > my_part.cleared_before_message_id)
    if after_id is not None:
        rows = query.filter(ChatMessage.id > after_id).order_by(ChatMessage.id.asc()).limit(limit).all()
    else:
        if before_id is not None:
            query = query.filter(ChatMessage.id < before_id)
        rows = query.order_by(ChatMessage.id.desc()).limit(limit).all()
        rows.reverse()

    visible: List[ChatMessage] = []
    for m in rows:
        raw_hidden = getattr(m, "deleted_for_user_ids_json", None)
        if raw_hidden:
            try:
                if current_user.id in json.loads(raw_hidden):
                    continue
            except Exception:
                pass
        visible.append(m)

    return [_serialize_message(db, m) for m in visible]


@router.post("/conversations/{conv_id}/messages", response_model=ChatMessageResponse, status_code=status.HTTP_201_CREATED)
def send_message_rest(
    conv_id: int,
    payload: MessageSendRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    conv, my_part = _require_participant(db, conv_id, current_user.id)
    msg_resp, participant_ids, notifs = _persist_and_broadcast_message(
        db,
        conv=conv,
        sender_part=my_part,
        sender=current_user,
        payload=payload,
    )
    _dispatch_realtime_and_push(msg_resp, participant_ids, notifs)
    return msg_resp


@router.patch("/messages/{message_id}", response_model=ChatMessageResponse)
def edit_message(
    message_id: int,
    payload: MessageEditRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    msg = db.query(ChatMessage).filter(ChatMessage.id == message_id).first()
    if not msg:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Message not found.")
    conv, _ = _require_participant(db, msg.conversation_id, current_user.id)
    if msg.sender_id != current_user.id:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="You can only edit your own messages.")
    if msg.is_deleted:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Deleted messages cannot be edited.")

    now = _utc_now()
    msg.body = payload.body.strip()
    msg.is_edited = True
    msg.edited_at = now
    if conv.last_message_id == msg.id:
        conv.last_message_preview = msg.body[:140]
        conv.updated_at = now
    db.commit()
    db.refresh(msg)

    serialized = _serialize_message(db, msg)
    participant_ids = [p.user_id for p in conv.participants]
    ws_manager.broadcast_sync(
        participant_ids,
        {
            "event": "message.edited",
            "conversation_id": conv.id,
            "message": serialized.model_dump(mode="json"),
        },
    )
    return serialized


@router.delete("/messages/{message_id}", response_model=ChatMessageResponse)
def delete_message(
    message_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    msg = db.query(ChatMessage).filter(ChatMessage.id == message_id).first()
    if not msg:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Message not found.")
    conv, my_part = _require_participant(db, msg.conversation_id, current_user.id)
    can_moderate = False
    if current_user.role == "admin":
        can_moderate = True
    elif conv.kind == "group" and is_teacher_approved(current_user):
        if my_part.role_in_conv == "owner":
            can_moderate = True
        else:
            grp = db.query(StudyGroup).filter(StudyGroup.conversation_id == conv.id).first()
            if grp:
                gm = (
                    db.query(GroupMember)
                    .filter(
                        GroupMember.group_id == grp.id,
                        GroupMember.user_id == current_user.id,
                        GroupMember.status == "active",
                        GroupMember.role.in_(["owner", "co_teacher"]),
                    )
                    .first()
                )
                can_moderate = gm is not None
    if msg.sender_id != current_user.id and not can_moderate:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="You can only delete your own messages.")

    now = _utc_now()
    msg.is_deleted = True
    msg.deleted_at = now
    msg.body = "This message was deleted"
    if conv.last_message_id == msg.id:
        conv.last_message_preview = "This message was deleted"
        conv.updated_at = now
    db.commit()
    db.refresh(msg)

    serialized = _serialize_message(db, msg)
    participant_ids = [p.user_id for p in conv.participants]
    ws_manager.broadcast_sync(
        participant_ids,
        {
            "event": "message.deleted",
            "conversation_id": conv.id,
            "message_id": msg.id,
            "message": serialized.model_dump(mode="json"),
        },
    )
    return serialized


@router.post("/messages/{message_id}/delete-for-self")
def delete_message_for_self(
    message_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    msg = db.query(ChatMessage).filter(ChatMessage.id == message_id).first()
    if not msg:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Message not found.")
    _require_participant(db, msg.conversation_id, current_user.id)
    try:
        hidden = set(json.loads(msg.deleted_for_user_ids_json or "[]"))
    except Exception:
        hidden = set()
    hidden.add(current_user.id)
    msg.deleted_for_user_ids_json = json.dumps(sorted(hidden))
    db.commit()
    return {"deleted_for_self": True, "message_id": message_id}


@router.post("/conversations/{conv_id}/messages/{message_id}/pin")
def toggle_pin_message(
    conv_id: int,
    message_id: int,
    pin: bool = True,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    conv, my_part = _require_participant(db, conv_id, current_user.id)
    if current_user.role != "admin" and not (is_teacher_approved(current_user) and my_part.role_in_conv == "owner"):
        grp = db.query(StudyGroup).filter(StudyGroup.conversation_id == conv.id).first()
        gm = (
            db.query(GroupMember)
            .filter(
                GroupMember.group_id == grp.id,
                GroupMember.user_id == current_user.id,
                GroupMember.status == "active",
                GroupMember.role.in_(["owner", "co_teacher"]),
            )
            .first()
            if grp
            else None
        )
        if not gm:
            raise HTTPException(status_code=403, detail="Only group teachers or admins can pin messages.")

    msg = db.query(ChatMessage).filter(ChatMessage.id == message_id, ChatMessage.conversation_id == conv_id).first()
    if not msg:
        raise HTTPException(status_code=404, detail="Message not found.")
    msg.is_pinned = pin
    grp = db.query(StudyGroup).filter(StudyGroup.conversation_id == conv_id).first()
    if grp:
        grp.pinned_message_id = msg.id if pin else (None if grp.pinned_message_id == msg.id else grp.pinned_message_id)
    db.commit()
    ws_manager.broadcast_sync(
        [p.user_id for p in conv.participants],
        {"event": "message.pinned", "conversation_id": conv_id, "message_id": msg.id, "is_pinned": pin},
    )
    return {"message_id": msg.id, "is_pinned": pin}


@router.post("/messages/{message_id}/forward", response_model=List[ChatMessageResponse])
def forward_message(
    message_id: int,
    payload: MessageForwardRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    src_msg = db.query(ChatMessage).filter(ChatMessage.id == message_id).first()
    if not src_msg or src_msg.is_deleted:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Source message not found.")
    _require_participant(db, src_msg.conversation_id, current_user.id)

    src_attachments = (
        db.query(ChatAttachment).filter(ChatAttachment.message_id == src_msg.id).all()
    )

    forwarded_results: List[ChatMessageResponse] = []
    for target_conv_id in payload.target_conversation_ids:
        target_conv, target_part = _require_participant(db, target_conv_id, current_user.id)

        cloned_att_ids: List[int] = []
        for att in src_attachments:
            cloned_att = ChatAttachment(
                uploader_id=current_user.id,
                original_filename=att.original_filename,
                stored_filename=att.stored_filename,
                mime_type=att.mime_type,
                file_size=att.file_size,
                storage_location=att.storage_location,
                attachment_type=att.attachment_type,
            )
            db.add(cloned_att)
            db.flush()
            cloned_att_ids.append(cloned_att.id)

        msg_req = MessageSendRequest(
            client_msg_id=f"fwd-{uuid.uuid4().hex[:20]}",
            message_type=src_msg.message_type if src_msg.message_type in {"text", "image", "file"} else "text",
            body=src_msg.body,
            attachment_ids=cloned_att_ids,
        )
        msg_resp, participant_ids, notifs = _persist_and_broadcast_message(
            db,
            conv=target_conv,
            sender_part=target_part,
            sender=current_user,
            payload=msg_req,
            forwarded_from_user_id=src_msg.sender_id,
        )
        _dispatch_realtime_and_push(msg_resp, participant_ids, notifs)
        forwarded_results.append(msg_resp)

    return forwarded_results


@router.post("/conversations/{conv_id}/read")
def mark_conversation_read(
    conv_id: int,
    payload: ConversationReadRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    _, my_part = _require_participant(db, conv_id, current_user.id)
    read_up_to, other_ids, _ = _mark_conversation_read_internal(
        db,
        conv_id=conv_id,
        reader=current_user,
        my_part=my_part,
        last_read_message_id=payload.last_read_message_id,
    )
    if read_up_to > 0 and other_ids:
        ws_manager.broadcast_sync(
            other_ids,
            {
                "event": "message.status",
                "conversation_id": conv_id,
                "reader_id": current_user.id,
                "last_read_message_id": read_up_to,
                "status": "read",
            },
        )
    return {"conversation_id": conv_id, "last_read_message_id": read_up_to, "unread_count": 0}


# ==================================================
# PROTECTED ATTACHMENTS (NO PUBLIC URLS)
# ==================================================


@router.post("/attachments/upload", response_model=ChatAttachmentResponse, status_code=status.HTTP_201_CREATED)
async def upload_chat_attachment(
    file: UploadFile = File(...),
    conversation_id: Optional[int] = Form(None),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    if conversation_id is not None:
        _require_participant(db, conversation_id, current_user.id)

    original_name = os.path.basename(file.filename or "attachment")
    _, ext = os.path.splitext(original_name.lower())
    if ext not in ALLOWED_CHAT_EXTS:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Unsupported file format. Allowed: PDF, DOCX, PPTX, TXT, JPG, PNG, WEBP.",
        )

    attachment_type = "image" if ext in ALLOWED_IMAGE_EXTS else "document"
    raw_bytes = await file.read(MAX_CHAT_ATTACHMENT_BYTES + 1)
    file_size = len(raw_bytes)
    if file_size == 0:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Uploaded file is empty.")
    if file_size > MAX_CHAT_ATTACHMENT_BYTES:
        raise HTTPException(
            status_code=status.HTTP_413_REQUEST_ENTITY_TOO_LARGE,
            detail="Attachment exceeds the 20 MB limit.",
        )

    stored_filename = f"{uuid.uuid4().hex}{ext}"
    stored_path = os.path.join(CHAT_ATTACHMENTS_DIR, stored_filename)
    with open(stored_path, "wb") as out_f:
        out_f.write(raw_bytes)

    if attachment_type == "image":
        try:
            with Image.open(stored_path) as img:
                img.verify()
                if img.format not in ALLOWED_PIL_FORMATS:
                    raise ValueError("Unsupported image encoding")
        except Exception:
            if os.path.exists(stored_path):
                os.remove(stored_path)
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Uploaded image is invalid or corrupted.",
            )

    mime_map = {
        ".pdf": "application/pdf",
        ".docx": "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
        ".pptx": "application/vnd.openxmlformats-officedocument.presentationml.presentation",
        ".txt": "text/plain",
        ".jpg": "image/jpeg",
        ".jpeg": "image/jpeg",
        ".png": "image/png",
        ".webp": "image/webp",
    }
    att = ChatAttachment(
        uploader_id=current_user.id,
        conversation_id=conversation_id,
        original_filename=original_name,
        stored_filename=stored_filename,
        mime_type=file.content_type or mime_map.get(ext, "application/octet-stream"),
        file_size=file_size,
        storage_location=stored_path,
        attachment_type=attachment_type,
    )
    db.add(att)
    db.commit()
    db.refresh(att)
    return _serialize_attachment(att)


@router.get("/attachments/{attachment_id}")
def download_protected_attachment(
    attachment_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    att = db.query(ChatAttachment).filter(ChatAttachment.id == attachment_id).first()
    if not att:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Attachment not found.")

    if att.uploader_id != current_user.id:
        if att.conversation_id is None:
            raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Not authorized to access this attachment.")
        _require_participant(db, att.conversation_id, current_user.id)

    if att.message_id is not None:
        parent_msg = db.query(ChatMessage).filter(ChatMessage.id == att.message_id).first()
        if parent_msg and parent_msg.is_deleted:
            raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Attachment was deleted with its message.")

    if not att.storage_location or not os.path.isfile(att.storage_location):
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Attachment file missing on server.")

    safe_name = os.path.basename(att.original_filename or att.stored_filename)
    return FileResponse(
        path=att.storage_location,
        media_type=att.mime_type or "application/octet-stream",
        filename=safe_name,
    )


# ==================================================
# BLOCKING, REPORTING & NOTIFICATIONS CENTER
# ==================================================


@router.get("/blocks", response_model=List[ChatUserSummary])
def list_blocked_users(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    blocks = db.query(UserBlock).filter(UserBlock.blocker_id == current_user.id).all()
    if not blocks:
        return []
    users = db.query(User).filter(User.id.in_([b.blocked_id for b in blocks])).all()
    return [_to_chat_user(db, u, current_user.id, block_pair=(True, False)) for u in users]


@router.post("/blocks/{user_id}")
def block_user(
    user_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    if user_id == current_user.id:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Cannot block yourself.")
    target = db.query(User).filter(User.id == user_id).first()
    if not target:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="User not found.")
    existing = (
        db.query(UserBlock)
        .filter(UserBlock.blocker_id == current_user.id, UserBlock.blocked_id == user_id)
        .first()
    )
    if not existing:
        db.add(UserBlock(blocker_id=current_user.id, blocked_id=user_id))
        db.commit()
    return {"blocked": True, "user_id": user_id}


@router.delete("/blocks/{user_id}")
def unblock_user(
    user_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    db.query(UserBlock).filter(
        UserBlock.blocker_id == current_user.id,
        UserBlock.blocked_id == user_id,
    ).delete(synchronize_session=False)
    db.commit()
    return {"blocked": False, "user_id": user_id}


@router.post("/reports", status_code=status.HTTP_201_CREATED)
def submit_abuse_report(
    payload: AbuseReportCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    if payload.reported_user_id == current_user.id:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Cannot report yourself.")
    target = db.query(User).filter(User.id == payload.reported_user_id).first()
    if not target:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Reported user not found.")
    if payload.conversation_id is not None:
        _require_participant(db, payload.conversation_id, current_user.id)

    report = AbuseReport(
        reporter_id=current_user.id,
        reported_user_id=payload.reported_user_id,
        conversation_id=payload.conversation_id,
        message_id=payload.message_id,
        reason=payload.reason.strip(),
        details=payload.details.strip() if payload.details else None,
        status="open",
    )
    db.add(report)
    db.commit()
    db.refresh(report)
    return {
        "submitted": True,
        "report_id": report.id,
        "message": "Your report has been submitted for safety review.",
    }


@router.get("/notifications", response_model=List[InAppNotificationResponse])
def list_in_app_notifications(
    limit: int = Query(40, ge=1, le=100),
    offset: int = Query(0, ge=0),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    rows = (
        db.query(InAppNotification)
        .filter(InAppNotification.user_id == current_user.id)
        .order_by(InAppNotification.created_at.desc(), InAppNotification.id.desc())
        .offset(offset)
        .limit(limit)
        .all()
    )
    return [
        InAppNotificationResponse(
            id=n.id,
            kind=n.kind,
            title=n.title,
            body=n.body,
            conversation_id=n.conversation_id,
            sender_id=n.sender_id,
            is_read=n.is_read,
            created_at=n.created_at or _utc_now(),
        )
        for n in rows
    ]


@router.post("/notifications/{notification_id}/read")
def mark_notification_read(
    notification_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    notif = (
        db.query(InAppNotification)
        .filter(
            InAppNotification.id == notification_id,
            InAppNotification.user_id == current_user.id,
        )
        .first()
    )
    if not notif:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Notification not found.")
    notif.is_read = True
    db.commit()
    return {"read": True, "id": notification_id}


@router.post("/notifications/read-all")
def mark_all_notifications_read(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    db.query(InAppNotification).filter(
        InAppNotification.user_id == current_user.id,
        InAppNotification.is_read == False,
    ).update({InAppNotification.is_read: True}, synchronize_session=False)
    db.commit()
    return {"read_all": True}


# ==================================================
# AUTHENTICATED WEBSOCKETS (LIVE MESSAGES & TYPING)
# ==================================================


@router.post("/ws-ticket")
def issue_websocket_ticket(current_user: User = Depends(get_current_user)):
    """
    Issues a single-use short-lived opaque ticket for WebSocket handshakes
    when headers cannot be attached cleanly, avoiding JWTs in URLs/logs.
    """
    ticket = ws_manager.create_ws_ticket(
        user_id=current_user.id,
        role=current_user.role,
        token_version=current_user.token_version or 1,
    )
    return {"ticket": ticket, "expires_in_seconds": 45}


def _authenticate_websocket(db: Session, websocket: WebSocket, ticket: Optional[str]) -> Optional[User]:
    user_id: Optional[int] = None
    token_tv: Optional[int] = None

    auth_header = websocket.headers.get("authorization") or ""
    if auth_header.lower().startswith("bearer "):
        raw_token = auth_header.split(" ", 1)[1].strip()
        try:
            payload = jwt.decode(raw_token, settings.SECRET_KEY, algorithms=[settings.ALGORITHM])
            user_id = int(payload.get("sub"))
            token_tv = payload.get("tv")
        except (JWTError, TypeError, ValueError):
            return None
    elif ticket:
        consumed = ws_manager.consume_ws_ticket(ticket)
        if not consumed:
            return None
        user_id, _, token_tv = consumed
    else:
        return None

    user = db.query(User).filter(User.id == user_id).first()
    if not user or not user.is_active:
        return None
    expected_tv = user.token_version or 1
    if (expected_tv > 1 or token_tv is not None) and token_tv != expected_tv:
        return None
    return user


def _peer_ids_for_presence(db: Session, user_id: int) -> List[int]:
    conv_ids = [
        r[0]
        for r in db.query(ConversationParticipant.conversation_id)
        .filter(ConversationParticipant.user_id == user_id)
        .all()
    ]
    if not conv_ids:
        return []
    blocked = _blocked_user_ids(db, user_id)
    peer_rows = (
        db.query(ConversationParticipant.user_id)
        .filter(
            ConversationParticipant.conversation_id.in_(conv_ids),
            ConversationParticipant.user_id != user_id,
        )
        .distinct()
        .all()
    )
    return [r[0] for r in peer_rows if r[0] not in blocked]


@contextmanager
def _ws_db_session(websocket: WebSocket) -> Iterator[Session]:
    """Resolves active get_db dependency (including test overrides) per WebSocket operation."""
    dep_fn = websocket.app.dependency_overrides.get(get_db, get_db)
    gen = dep_fn()
    db = next(gen)
    try:
        yield db
    finally:
        try:
            next(gen, None)
        except StopIteration:
            pass


@router.websocket("/ws")
async def messaging_websocket_endpoint(
    websocket: WebSocket,
    ticket: Optional[str] = Query(default=None),
):
    user_id: Optional[int] = None
    with _ws_db_session(websocket) as db:
        user = _authenticate_websocket(db, websocket, ticket)
        if user is None:
            await websocket.close(code=4401)
            return

        user_id = user.id
        show_presence = bool(user.show_online_status)
        await ws_manager.connect(user_id, websocket)

        # Update pending sent messages targeting this user to 'delivered' on reconnect
        my_conv_ids = [
            r[0]
            for r in db.query(ConversationParticipant.conversation_id)
            .filter(ConversationParticipant.user_id == user_id)
            .all()
        ]
        if my_conv_ids:
            db.query(ChatMessage).filter(
                ChatMessage.conversation_id.in_(my_conv_ids),
                ChatMessage.sender_id != user_id,
                ChatMessage.delivery_status == "sent",
            ).update({ChatMessage.delivery_status: "delivered"}, synchronize_session=False)
            user.last_active = _utc_now()
            db.commit()

        if show_presence:
            peers = _peer_ids_for_presence(db, user_id)
            await ws_manager.broadcast_async(
                peers,
                {
                    "event": "presence.update",
                    "user_id": user_id,
                    "is_online": True,
                    "last_active": _utc_now().isoformat(),
                },
            )

    try:
        while True:
            incoming = await websocket.receive_json()
            if not isinstance(incoming, dict):
                continue
            ev_type = (incoming.get("type") or "").strip().lower()

            if ev_type == "ping":
                await websocket.send_json({"event": "pong"})
                continue

            conv_id = incoming.get("conversation_id")
            if not isinstance(conv_id, int):
                continue

            with _ws_db_session(websocket) as loop_db:
                user_row = loop_db.query(User).filter(User.id == user_id).first()
                if not user_row or not user_row.is_active:
                    await websocket.close(code=4401)
                    break

                try:
                    conv, my_part = _require_participant(loop_db, conv_id, user_id)
                except HTTPException as exc:
                    await websocket.send_json({"event": "error", "detail": exc.detail})
                    continue

                if ev_type in {"typing.start", "typing.stop"}:
                    other_ids = [
                        p.user_id for p in conv.participants if p.user_id != user_id
                    ]
                    blocked = _blocked_user_ids(loop_db, user_id)
                    targets = [oid for oid in other_ids if oid not in blocked]
                    await ws_manager.broadcast_async(
                        targets,
                        {
                            "event": "typing",
                            "conversation_id": conv_id,
                            "user_id": user_id,
                            "full_name": user_row.full_name,
                            "is_typing": ev_type == "typing.start",
                        },
                    )
                elif ev_type == "message.send":
                    try:
                        req_payload = MessageSendRequest(
                            client_msg_id=str(incoming.get("client_msg_id") or f"ws-{secrets.token_hex(8)}"),
                            message_type=str(incoming.get("message_type") or "text"),
                            body=str(incoming.get("body") or ""),
                            attachment_ids=list(incoming.get("attachment_ids") or []),
                            reply_to_message_id=incoming.get("reply_to_message_id"),
                        )
                        msg_resp, participant_ids, notifs = _persist_and_broadcast_message(
                            loop_db,
                            conv=conv,
                            sender_part=my_part,
                            sender=user_row,
                            payload=req_payload,
                        )
                        await ws_manager.broadcast_async(
                            participant_ids,
                            {
                                "event": "message.new",
                                "conversation_id": conv_id,
                                "message": msg_resp.model_dump(mode="json"),
                            },
                        )
                        for item in notifs:
                            await ws_manager.broadcast_async(
                                [item["user_id"]],
                                {"event": "notification.new", "notification": item["notification"]},
                            )
                            PushNotificationService.send_chat_notification(
                                device_token=item.get("device_token"),
                                title=item["notification"]["title"],
                                body=item["notification"]["body"],
                                conversation_id=conv_id,
                                kind=item["notification"]["kind"],
                            )
                    except HTTPException as exc:
                        await websocket.send_json({"event": "error", "detail": exc.detail})
                elif ev_type == "message.read":
                    read_up_to, other_ids, _ = _mark_conversation_read_internal(
                        loop_db,
                        conv_id=conv_id,
                        reader=user_row,
                        my_part=my_part,
                        last_read_message_id=incoming.get("last_read_message_id"),
                    )
                    if read_up_to > 0 and other_ids:
                        await ws_manager.broadcast_async(
                            other_ids,
                            {
                                "event": "message.status",
                                "conversation_id": conv_id,
                                "reader_id": user_id,
                                "last_read_message_id": read_up_to,
                                "status": "read",
                            },
                        )
                elif ev_type == "call.signal":
                    call_id = incoming.get("call_id")
                    signal_type = incoming.get("signal_type")
                    sig_payload = incoming.get("payload") or {}
                    target_uid = incoming.get("target_user_id")
                    if isinstance(call_id, int) and signal_type:
                        call_row = loop_db.query(CallSession).filter(CallSession.id == call_id).first()
                        if call_row and call_row.status not in ("ended", "declined", "missed"):
                            try:
                                c_parts = json.loads(call_row.participants_json or "[]")
                            except Exception:
                                c_parts = []
                            allowed_uids = {p.get("user_id") for p in c_parts if p.get("user_id")}
                            allowed_uids.add(call_row.initiated_by_id)
                            if user_id in allowed_uids:
                                targets = (
                                    [target_uid]
                                    if isinstance(target_uid, int) and target_uid in allowed_uids
                                    else [uid for uid in allowed_uids if uid != user_id]
                                )
                                from app.api.v1.endpoints.calls import record_call_signal
                                seq = record_call_signal(
                                    call_row.id,
                                    from_user_id=user_id,
                                    target_user_ids=targets,
                                    signal_type=signal_type,
                                    payload=sig_payload,
                                )
                                await ws_manager.broadcast_async(
                                    targets,
                                    {
                                        "event": "call.signal",
                                        "seq": seq,
                                        "call_id": call_row.id,
                                        "room_code": call_row.room_code,
                                        "from_user_id": user_id,
                                        "signal_type": signal_type,
                                        "payload": sig_payload,
                                    },
                                )
    except WebSocketDisconnect:
        pass
    except Exception:
        pass
    finally:
        if user_id is not None:
            went_offline = ws_manager.disconnect(user_id, websocket)
            if went_offline:
                with _ws_db_session(websocket) as off_db:
                    user_row = off_db.query(User).filter(User.id == user_id).first()
                    if user_row:
                        user_row.last_active = _utc_now()
                        off_db.commit()
                        if user_row.show_online_status:
                            peers = _peer_ids_for_presence(off_db, user_id)
                            await ws_manager.broadcast_async(
                                peers,
                                {
                                    "event": "presence.update",
                                    "user_id": user_id,
                                    "is_online": False,
                                    "last_active": _utc_now().isoformat(),
                                },
                            )
