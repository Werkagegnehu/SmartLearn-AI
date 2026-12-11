import json
import logging
import os
from typing import Optional

import httpx

logger = logging.getLogger(__name__)


class PushNotificationService:
    """
    Dispatches real FCM push notifications ONLY when FCM credentials are configured
    in server environment variables. Never logs device tokens or fakes delivery.
    """

    @staticmethod
    def is_configured() -> bool:
        legacy_key = (os.getenv("FCM_SERVER_KEY") or "").strip()
        project_id = (os.getenv("FCM_PROJECT_ID") or "").strip()
        sa_path = (os.getenv("FIREBASE_SERVICE_ACCOUNT_PATH") or "").strip()
        return bool(legacy_key or (project_id and sa_path and os.path.isfile(sa_path)))

    @classmethod
    def send_chat_notification(
        cls,
        *,
        device_token: Optional[str],
        title: str,
        body: str,
        conversation_id: int,
        kind: str = "chat_message",
    ) -> bool:
        if not device_token or not device_token.strip():
            return False
        if not cls.is_configured():
            return False

        legacy_key = (os.getenv("FCM_SERVER_KEY") or "").strip()
        if legacy_key:
            try:
                payload = {
                    "to": device_token.strip(),
                    "notification": {
                        "title": title,
                        "body": body[:160],
                    },
                    "data": {
                        "type": kind,
                        "conversation_id": str(conversation_id),
                    },
                    "priority": "high",
                }
                resp = httpx.post(
                    "https://fcm.googleapis.com/fcm/send",
                    headers={
                        "Authorization": f"key={legacy_key}",
                        "Content-Type": "application/json",
                    },
                    content=json.dumps(payload),
                    timeout=5.0,
                )
                return 200 <= resp.status_code < 300
            except Exception as exc:
                logger.warning("Push notification dispatch error: %s", type(exc).__name__)
                return False

        # Service account FCM v1 hook requires google-auth oauth token when configured
        project_id = (os.getenv("FCM_PROJECT_ID") or "").strip()
        sa_path = (os.getenv("FIREBASE_SERVICE_ACCOUNT_PATH") or "").strip()
        if project_id and sa_path and os.path.isfile(sa_path):
            try:
                from google.oauth2 import service_account
                from google.auth.transport.requests import Request as GoogleAuthRequest

                creds = service_account.Credentials.from_service_account_file(
                    sa_path,
                    scopes=["https://www.googleapis.com/auth/firebase.messaging"],
                )
                creds.refresh(GoogleAuthRequest())
                v1_payload = {
                    "message": {
                        "token": device_token.strip(),
                        "notification": {
                            "title": title,
                            "body": body[:160],
                        },
                        "data": {
                            "type": kind,
                            "conversation_id": str(conversation_id),
                        },
                    }
                }
                resp = httpx.post(
                    f"https://fcm.googleapis.com/v1/projects/{project_id}/messages:send",
                    headers={
                        "Authorization": f"Bearer {creds.token}",
                        "Content-Type": "application/json",
                    },
                    content=json.dumps(v1_payload),
                    timeout=5.0,
                )
                return 200 <= resp.status_code < 300
            except Exception as exc:
                logger.warning("FCM v1 push dispatch error: %s", type(exc).__name__)
                return False
        return False
