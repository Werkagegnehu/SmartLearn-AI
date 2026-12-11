import json
from typing import Any, Dict, Iterable, Optional

from sqlalchemy.orm import Session

from app.models.governance import AuditLog
from app.models.messaging import InAppNotification
from app.models.user import User
from app.services.messaging_ws import ws_manager
from app.services.push_service import PushNotificationService


def record_audit_log(
    db: Session,
    *,
    actor: Optional[User],
    action: str,
    target_type: str,
    target_id: Optional[int] = None,
    decision: Optional[str] = None,
    reason: Optional[str] = None,
    details: Optional[Dict[str, Any]] = None,
    ip_address: Optional[str] = None,
) -> AuditLog:
    entry = AuditLog(
        actor_id=actor.id if actor else None,
        actor_email=actor.email if actor else None,
        action=action,
        target_type=target_type,
        target_id=target_id,
        decision=decision,
        reason=reason,
        details_json=json.dumps(details, default=str) if details else None,
        ip_address=ip_address,
    )
    db.add(entry)
    db.flush()
    return entry


def dispatch_notification(
    db: Session,
    *,
    user_ids: Iterable[int],
    kind: str,
    title: str,
    body: str,
    sender_id: Optional[int] = None,
    conversation_id: Optional[int] = None,
    reference_type: Optional[str] = None,
    reference_id: Optional[int] = None,
    metadata: Optional[Dict[str, Any]] = None,
    commit: bool = True,
) -> list[InAppNotification]:
    unique_ids = list({uid for uid in user_ids if uid})
    if not unique_ids:
        return []

    users = db.query(User).filter(User.id.in_(unique_ids), User.is_active == True, User.deleted_at.is_(None)).all()
    meta_str = json.dumps(metadata, default=str) if metadata else None
    created: list[InAppNotification] = []
    push_targets: list[tuple[User, InAppNotification]] = []

    for u in users:
        notif = InAppNotification(
            user_id=u.id,
            kind=kind,
            title=title[:160],
            body=body,
            conversation_id=conversation_id,
            sender_id=sender_id,
            reference_type=reference_type,
            reference_id=reference_id,
            metadata_json=meta_str,
            is_read=False,
        )
        db.add(notif)
        created.append(notif)
        push_targets.append((u, notif))

    db.flush()
    if commit:
        db.commit()

    for u, notif in push_targets:
        ws_manager.broadcast_sync(
            [u.id],
            {
                "event": "notification.new",
                "notification": {
                    "id": notif.id,
                    "kind": notif.kind,
                    "title": notif.title,
                    "body": notif.body,
                    "conversation_id": notif.conversation_id,
                    "sender_id": notif.sender_id,
                    "reference_type": notif.reference_type,
                    "reference_id": notif.reference_id,
                    "is_read": False,
                    "created_at": notif.created_at.isoformat() if notif.created_at else None,
                },
            },
        )
        if u.fcm_device_token and (kind != "message" or u.notify_messages):
            PushNotificationService.send_chat_notification(
                device_token=u.fcm_device_token,
                title=notif.title,
                body=notif.body,
                conversation_id=conversation_id or 0,
                kind=kind,
            )

    return created
