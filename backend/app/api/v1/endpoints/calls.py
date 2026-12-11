import base64
import hashlib
import hmac
import json
import os
import secrets
import threading
import time
from datetime import datetime, timedelta, timezone
from typing import Any, Dict, List, Optional

from fastapi import APIRouter, Depends, HTTPException, Query, status
from sqlalchemy.orm import Session

from app.api.deps import get_current_user, is_teacher_approved, is_teacher_assigned_to_course
from app.core.config import settings
from app.database.session import get_db
from app.models.course import Course, CourseAssignment, Enrollment
from app.models.messaging import CallSession, Conversation, ConversationParticipant, UserBlock
from app.models.study_group import GroupMember, ScheduledSession, StudyGroup
from app.models.user import User
from app.schemas.call import CallConfigResponse, CallCreateRequest, CallIceServer, CallSessionResponse, CallSignalRequest
from app.services.audit_service import dispatch_notification
from app.services.messaging_ws import ws_manager

router = APIRouter()

_call_signal_lock = threading.Lock()
_call_signals_by_call_id: Dict[int, List[Dict[str, Any]]] = {}
_call_seq_counters: Dict[int, int] = {}


def record_call_signal(
    call_id: int,
    *,
    from_user_id: int,
    target_user_ids: List[int],
    signal_type: str,
    payload: Dict[str, Any],
) -> int:
    """Buffers recent call signals per call session so flaky mobile WS connections never drop offers/ICE."""
    now_ts = time.monotonic()
    with _call_signal_lock:
        seq = _call_seq_counters.get(call_id, 0) + 1
        _call_seq_counters[call_id] = seq
        bucket = _call_signals_by_call_id.setdefault(call_id, [])
        bucket.append(
            {
                "seq": seq,
                "call_id": call_id,
                "from_user_id": from_user_id,
                "target_user_ids": list(target_user_ids),
                "signal_type": signal_type,
                "payload": payload,
                "ts": now_ts,
            }
        )
        cutoff = now_ts - 7200.0
        _call_signals_by_call_id[call_id] = [
            item for item in bucket[-200:] if item["ts"] >= cutoff
        ]
        return seq


def _utc_now() -> datetime:
    return datetime.now(timezone.utc)


def _call_infra_config() -> CallConfigResponse:
    enabled = (os.getenv("VIDEO_CALL_ENABLED") or str(settings.VIDEO_CALL_ENABLED)).lower() in ("1", "true", "yes")
    provider = (os.getenv("VIDEO_CALL_PROVIDER") or settings.VIDEO_CALL_PROVIDER or "webrtc").strip().lower()
    stun_raw = (os.getenv("WEBRTC_STUN_URLS") or settings.WEBRTC_STUN_URLS or "").strip()
    turn_url = (os.getenv("WEBRTC_TURN_URL") or settings.WEBRTC_TURN_URL or "").strip()
    turn_user = (os.getenv("WEBRTC_TURN_USERNAME") or settings.WEBRTC_TURN_USERNAME or "").strip()
    turn_cred = (os.getenv("WEBRTC_TURN_CREDENTIAL") or settings.WEBRTC_TURN_CREDENTIAL or "").strip()
    livekit_url = (os.getenv("LIVEKIT_URL") or settings.LIVEKIT_URL or "").strip() or None
    livekit_key = (os.getenv("LIVEKIT_API_KEY") or settings.LIVEKIT_API_KEY or "").strip()
    livekit_secret = (os.getenv("LIVEKIT_API_SECRET") or settings.LIVEKIT_API_SECRET or "").strip()

    ice_servers: List[CallIceServer] = []
    if stun_raw:
        urls = [u.strip() for u in stun_raw.split(",") if u.strip()]
        if urls:
            ice_servers.append(CallIceServer(urls=urls))
    if turn_url:
        ice_servers.append(
            CallIceServer(
                urls=[u.strip() for u in turn_url.split(",") if u.strip()],
                username=turn_user or None,
                credential=turn_cred or None,
            )
        )

    if provider == "livekit":
        configured = bool(enabled and livekit_url and livekit_key and livekit_secret)
        msg = (
            "LiveKit SFU configured."
            if configured
            else "Video calling unavailable: set VIDEO_CALL_ENABLED=true, VIDEO_CALL_PROVIDER=livekit, LIVEKIT_URL, LIVEKIT_API_KEY, and LIVEKIT_API_SECRET in backend/.env."
        )
        return CallConfigResponse(
            configured=configured,
            provider="livekit",
            ice_servers=ice_servers,
            livekit_url=livekit_url,
            setup_message=msg,
        )

    configured = bool(enabled and (ice_servers or turn_url))
    msg = (
        "WebRTC peer-to-peer signaling with STUN/TURN configured."
        if configured
        else "Video calling unavailable: configure VIDEO_CALL_ENABLED=true and WEBRTC_STUN_URLS / WEBRTC_TURN_URL in backend/.env."
    )
    return CallConfigResponse(
        configured=configured,
        provider="webrtc",
        ice_servers=ice_servers,
        livekit_url=None,
        setup_message=msg,
    )


def _sign_room_token(*, room_code: str, user_id: int, role: str, provider: str) -> str:
    secret = (os.getenv("VIDEO_CALL_ROOM_SECRET") or settings.VIDEO_CALL_ROOM_SECRET or settings.SECRET_KEY).encode("utf-8")
    payload = {
        "room": room_code,
        "sub": str(user_id),
        "role": role,
        "provider": provider,
        "iat": int(_utc_now().timestamp()),
        "exp": int(_utc_now().timestamp()) + 7200,
    }
    raw = base64.urlsafe_b64encode(json.dumps(payload, separators=(",", ":")).encode("utf-8")).decode("ascii").rstrip("=")
    sig = hmac.new(secret, raw.encode("utf-8"), hashlib.sha256).digest()
    sig_b64 = base64.urlsafe_b64encode(sig).decode("ascii").rstrip("=")
    return f"{raw}.{sig_b64}"


def _has_teacher_student_link(db: Session, user_a: User, user_b: User) -> Optional[int]:
    if user_a.role == "teacher" and user_b.role == "student":
        teacher, student = user_a, user_b
    elif user_b.role == "teacher" and user_a.role == "student":
        teacher, student = user_b, user_a
    else:
        return None
    if not is_teacher_approved(teacher):
        return None

    enrollments = (
        db.query(Enrollment)
        .filter(Enrollment.student_id == student.id, Enrollment.course_id.isnot(None), Enrollment.status != "removed")
        .all()
    )
    for e in enrollments:
        if e.course_id and is_teacher_assigned_to_course(db, teacher.id, e.course_id):
            return e.course_id

    # Also allow if teacher owns/co-teaches an active study group where student is an active member
    student_gids = {
        r[0]
        for r in db.query(GroupMember.group_id)
        .filter(GroupMember.user_id == student.id, GroupMember.status == "active")
        .all()
    }
    if student_gids:
        shared_grp = (
            db.query(StudyGroup)
            .filter(
                StudyGroup.id.in_(student_gids),
                StudyGroup.deleted_at.is_(None),
                StudyGroup.status == "active",
            )
            .all()
        )
        for g in shared_grp:
            if g.owner_teacher_id == teacher.id:
                return g.course_id or 0
            co_t = (
                db.query(GroupMember)
                .filter(
                    GroupMember.group_id == g.id,
                    GroupMember.user_id == teacher.id,
                    GroupMember.status == "active",
                    GroupMember.role.in_(["owner", "co_teacher"]),
                )
                .first()
            )
            if co_t:
                return g.course_id or 0
    return None


def _parse_participants(call: CallSession) -> List[Dict[str, Any]]:
    try:
        data = json.loads(call.participants_json or "[]")
        return data if isinstance(data, list) else []
    except Exception:
        return []


def _serialize_call(
    db: Session,
    call: CallSession,
    viewer: User,
    cfg: CallConfigResponse,
    *,
    include_token: bool = True,
) -> CallSessionResponse:
    initiator = call.initiator or db.query(User).filter(User.id == call.initiated_by_id).first()
    return CallSessionResponse(
        id=call.id,
        room_code=call.room_code,
        call_type=call.call_type,
        media_mode=call.media_mode,
        conversation_id=call.conversation_id,
        group_id=call.group_id,
        course_id=call.course_id,
        initiated_by_id=call.initiated_by_id,
        initiator_name=initiator.full_name if initiator else None,
        provider=call.provider,
        status=call.status,
        room_token=_sign_room_token(room_code=call.room_code, user_id=viewer.id, role=viewer.role, provider=call.provider) if include_token else None,
        ice_servers=cfg.ice_servers,
        livekit_url=cfg.livekit_url,
        participants=_parse_participants(call),
        started_at=call.started_at,
        answered_at=call.answered_at,
        ended_at=call.ended_at,
    )


def _require_call_participant(call: CallSession, user: User) -> List[Dict[str, Any]]:
    parts = _parse_participants(call)
    if user.role == "admin":
        return parts
    if call.initiated_by_id == user.id or any(p.get("user_id") == user.id for p in parts):
        return parts
    raise HTTPException(status_code=403, detail="You are not an authorized participant in this call.")


@router.get("/config", response_model=CallConfigResponse)
def get_call_config(current_user: User = Depends(get_current_user)):
    return _call_infra_config()


@router.post("/", response_model=CallSessionResponse, status_code=status.HTTP_201_CREATED)
def initiate_call(
    payload: CallCreateRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    cfg = _call_infra_config()
    if not cfg.configured:
        raise HTTPException(status_code=status.HTTP_503_SERVICE_UNAVAILABLE, detail=cfg.setup_message)

    if current_user.role == "teacher" and not is_teacher_approved(current_user):
        raise HTTPException(status_code=403, detail="Approved teacher verification required to start calls.")

    ctype = payload.call_type.strip().lower()
    mmode = payload.media_mode.strip().lower()
    if ctype not in ("direct", "group"):
        raise HTTPException(status_code=400, detail="call_type must be 'direct' or 'group'.")
    if mmode not in ("video", "audio"):
        raise HTTPException(status_code=400, detail="media_mode must be 'video' or 'audio'.")

    target_ids: List[int] = []
    conv_id = payload.conversation_id
    group_id = payload.group_id
    course_id: Optional[int] = None

    if ctype == "direct":
        target_uid = payload.target_user_id
        if target_uid is None and conv_id is not None:
            other_part = (
                db.query(ConversationParticipant)
                .filter(
                    ConversationParticipant.conversation_id == conv_id,
                    ConversationParticipant.user_id != current_user.id,
                )
                .first()
            )
            if other_part:
                target_uid = other_part.user_id
        if not target_uid or target_uid == current_user.id:
            raise HTTPException(status_code=400, detail="Valid target_user_id is required for direct calls.")

        target = db.query(User).filter(User.id == target_uid, User.is_active == True, User.deleted_at.is_(None)).first()
        if not target:
            raise HTTPException(status_code=404, detail="Target user not found.")

        blocked = (
            db.query(UserBlock)
            .filter(
                ((UserBlock.blocker_id == current_user.id) & (UserBlock.blocked_id == target.id))
                | ((UserBlock.blocker_id == target.id) & (UserBlock.blocked_id == current_user.id))
            )
            .first()
        )
        if blocked:
            raise HTTPException(status_code=403, detail="Cannot call a blocked user.")

        # Block random unsolicited student-to-student calls
        if current_user.role == "student" and target.role == "student":
            raise HTTPException(status_code=403, detail="Direct student-to-student calls are not permitted.")

        if current_user.role != "admin" and target.role != "admin":
            course_id = _has_teacher_student_link(db, current_user, target)
            if course_id is None:
                raise HTTPException(
                    status_code=403,
                    detail="Calls are restricted to teachers and students sharing an authorized course.",
                )
        target_ids = [target.id]
    else:
        if group_id is None and conv_id is not None:
            grp_by_conv = db.query(StudyGroup).filter(StudyGroup.conversation_id == conv_id, StudyGroup.deleted_at.is_(None)).first()
            if grp_by_conv:
                group_id = grp_by_conv.id
        if group_id is None:
            raise HTTPException(status_code=400, detail="group_id is required for group video classes.")
        grp = db.query(StudyGroup).filter(StudyGroup.id == group_id, StudyGroup.deleted_at.is_(None)).first()
        if not grp or grp.status != "active":
            raise HTTPException(status_code=404, detail="Study group not found.")
        caller_mem = (
            db.query(GroupMember)
            .filter(GroupMember.group_id == grp.id, GroupMember.user_id == current_user.id, GroupMember.status == "active")
            .first()
        )
        if current_user.role != "admin" and (not caller_mem or caller_mem.role not in ("owner", "co_teacher")):
            raise HTTPException(status_code=403, detail="Only group teachers can initiate group video classes.")
        conv_id = grp.conversation_id
        course_id = grp.course_id
        target_ids = [m.user_id for m in grp.members if m.status == "active" and m.user_id != current_user.id]

    participants_list = [
        {"user_id": current_user.id, "full_name": current_user.full_name, "state": "joined", "muted": False, "camera_on": mmode == "video"}
    ]
    for tid in target_ids:
        tu = db.query(User).filter(User.id == tid).first()
        if tu:
            participants_list.append(
                {"user_id": tu.id, "full_name": tu.full_name, "state": "ringing", "muted": False, "camera_on": mmode == "video"}
            )

    room_code = f"slcall-{secrets.token_urlsafe(12)}"
    call = CallSession(
        room_code=room_code,
        call_type=ctype,
        media_mode=mmode,
        conversation_id=conv_id,
        group_id=group_id,
        course_id=course_id,
        initiated_by_id=current_user.id,
        provider=cfg.provider,
        status="ringing",
        participants_json=json.dumps(participants_list),
    )
    db.add(call)
    db.flush()

    if payload.scheduled_session_id:
        sched = db.query(ScheduledSession).filter(ScheduledSession.id == payload.scheduled_session_id).first()
        if sched:
            sched.status = "live"
            sched.call_session_id = call.id

    dispatch_notification(
        db,
        user_ids=target_ids,
        kind="incoming_call",
        title=f"Incoming {mmode.title()} Call",
        body=f"{current_user.full_name} is calling you on SmartLearn.",
        conversation_id=conv_id,
        sender_id=current_user.id,
        reference_type="call_session",
        reference_id=call.id,
        metadata={"call_id": call.id, "room_code": room_code, "media_mode": mmode},
        commit=False,
    )
    db.commit()
    db.refresh(call)

    resp = _serialize_call(db, call, current_user, cfg)
    ws_manager.broadcast_sync(
        target_ids,
        {
            "event": "call.incoming",
            "call": {
                "id": call.id,
                "room_code": call.room_code,
                "call_type": call.call_type,
                "media_mode": call.media_mode,
                "conversation_id": call.conversation_id,
                "group_id": call.group_id,
                "course_id": call.course_id,
                "initiated_by_id": current_user.id,
                "initiator_name": current_user.full_name,
                "provider": call.provider,
                "status": call.status,
                "ice_servers": [s.model_dump() for s in cfg.ice_servers],
                "livekit_url": cfg.livekit_url,
                "participants": participants_list,
            },
        },
    )
    return resp


@router.get("/active", response_model=List[CallSessionResponse])
def list_my_active_calls(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    cfg = _call_infra_config()
    now = _utc_now()
    stale_cutoff = now - timedelta(seconds=120)
    rows = (
        db.query(CallSession)
        .filter(CallSession.status.in_(["ringing", "active"]))
        .order_by(CallSession.id.desc())
        .limit(30)
        .all()
    )
    out = []
    dirty = False
    for c in rows:
        started = c.started_at
        if started is not None and started.tzinfo is None:
            started = started.replace(tzinfo=timezone.utc)
        if c.status == "ringing" and started is not None and started < stale_cutoff:
            c.status = "missed"
            c.ended_at = now
            dirty = True
            continue
        parts = _parse_participants(c)
        if c.initiated_by_id == current_user.id or any(p.get("user_id") == current_user.id for p in parts):
            out.append(_serialize_call(db, c, current_user, cfg))
    if dirty:
        db.commit()
    return out


@router.get("/{call_id}", response_model=CallSessionResponse)
def get_call_detail(
    call_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    call = db.query(CallSession).filter(CallSession.id == call_id).first()
    if not call:
        raise HTTPException(status_code=404, detail="Call session not found.")
    _require_call_participant(call, current_user)
    return _serialize_call(db, call, current_user, _call_infra_config())


@router.post("/{call_id}/accept", response_model=CallSessionResponse)
def accept_call(
    call_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    cfg = _call_infra_config()
    if not cfg.configured:
        raise HTTPException(status_code=503, detail=cfg.setup_message)
    call = db.query(CallSession).filter(CallSession.id == call_id).first()
    if not call:
        raise HTTPException(status_code=404, detail="Call session not found.")
    if call.status in ("ended", "declined", "missed"):
        raise HTTPException(status_code=400, detail=f"Call has already {call.status}.")

    parts = _require_call_participant(call, current_user)
    now = _utc_now()
    call.status = "active"
    if not call.answered_at:
        call.answered_at = now
    for p in parts:
        if p.get("user_id") == current_user.id:
            p["state"] = "joined"
    call.participants_json = json.dumps(parts)
    db.commit()
    db.refresh(call)

    peer_ids = [p["user_id"] for p in parts if p.get("user_id") != current_user.id]
    serialized_for_ws = _serialize_call(db, call, current_user, cfg, include_token=False).model_dump(mode="json")
    ws_manager.broadcast_sync(
        peer_ids,
        {
            "event": "call.accepted",
            "call_id": call.id,
            "room_code": call.room_code,
            "user_id": current_user.id,
            "by_user_id": current_user.id,
            "full_name": current_user.full_name,
            "call": serialized_for_ws,
        },
    )
    return _serialize_call(db, call, current_user, cfg)


@router.post("/{call_id}/decline")
def decline_call(
    call_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    call = db.query(CallSession).filter(CallSession.id == call_id).first()
    if not call:
        raise HTTPException(status_code=404, detail="Call session not found.")
    parts = _require_call_participant(call, current_user)
    for p in parts:
        if p.get("user_id") == current_user.id:
            p["state"] = "declined"
    if call.call_type == "direct":
        call.status = "declined"
        call.ended_at = _utc_now()
    call.participants_json = json.dumps(parts)
    db.commit()

    peer_ids = [p["user_id"] for p in parts if p.get("user_id") != current_user.id]
    ws_manager.broadcast_sync(
        peer_ids,
        {
            "event": "call.declined",
            "call_id": call.id,
            "user_id": current_user.id,
            "full_name": current_user.full_name,
        },
    )
    return {"status": call.status, "call_id": call.id}


@router.post("/{call_id}/end")
def end_or_leave_call(
    call_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    call = db.query(CallSession).filter(CallSession.id == call_id).first()
    if not call:
        raise HTTPException(status_code=404, detail="Call session not found.")
    parts = _require_call_participant(call, current_user)
    now = _utc_now()
    for p in parts:
        if p.get("user_id") == current_user.id:
            p["state"] = "left"

    still_joined = [p for p in parts if p.get("state") == "joined"]
    if current_user.id == call.initiated_by_id or call.call_type == "direct" or not still_joined:
        call.status = "ended"
        call.ended_at = now
    call.participants_json = json.dumps(parts)

    db.query(ScheduledSession).filter(ScheduledSession.call_session_id == call.id).update(
        {ScheduledSession.status: "ended"}, synchronize_session=False
    )
    db.commit()

    peer_ids = [p["user_id"] for p in parts if p.get("user_id") != current_user.id]
    ws_manager.broadcast_sync(
        peer_ids,
        {
            "event": "call.ended" if call.status == "ended" else "call.participant_left",
            "call_id": call.id,
            "user_id": current_user.id,
        },
    )
    return {"status": call.status, "call_id": call.id}


@router.post("/{call_id}/signal")
def relay_webrtc_signal(
    call_id: int,
    payload: CallSignalRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    call = db.query(CallSession).filter(CallSession.id == call_id).first()
    if not call or call.status in ("ended", "declined", "missed"):
        raise HTTPException(status_code=400, detail="Call session is not active.")
    parts = _require_call_participant(call, current_user)

    if payload.signal_type == "media_state":
        for p in parts:
            if p.get("user_id") == current_user.id:
                if "muted" in payload.payload:
                    p["muted"] = bool(payload.payload["muted"])
                if "camera_on" in payload.payload:
                    p["camera_on"] = bool(payload.payload["camera_on"])
        call.participants_json = json.dumps(parts)
        db.commit()

    targets = (
        [payload.target_user_id]
        if payload.target_user_id
        else [p["user_id"] for p in parts if p.get("user_id") != current_user.id]
    )
    seq = record_call_signal(
        call.id,
        from_user_id=current_user.id,
        target_user_ids=targets,
        signal_type=payload.signal_type,
        payload=payload.payload,
    )
    ws_manager.broadcast_sync(
        targets,
        {
            "event": "call.signal",
            "seq": seq,
            "call_id": call.id,
            "room_code": call.room_code,
            "from_user_id": current_user.id,
            "signal_type": payload.signal_type,
            "payload": payload.payload,
        },
    )
    return {"relayed": True, "seq": seq}


@router.get("/{call_id}/signals")
def get_buffered_call_signals(
    call_id: int,
    since_seq: int = Query(default=0, ge=0),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    call = db.query(CallSession).filter(CallSession.id == call_id).first()
    if not call:
        raise HTTPException(status_code=404, detail="Call session not found.")
    _require_call_participant(call, current_user)
    with _call_signal_lock:
        items = list(_call_signals_by_call_id.get(call_id, []))
    out = [
        {
            "seq": item["seq"],
            "call_id": item["call_id"],
            "room_code": call.room_code,
            "from_user_id": item["from_user_id"],
            "signal_type": item["signal_type"],
            "payload": item["payload"],
        }
        for item in items
        if item["seq"] > since_seq
        and item["from_user_id"] != current_user.id
        and current_user.id in item["target_user_ids"]
    ]
    return {"signals": out, "latest_seq": items[-1]["seq"] if items else since_seq}
