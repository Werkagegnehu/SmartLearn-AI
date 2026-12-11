import os
from dataclasses import dataclass
from typing import List, Optional

from google.auth.transport import requests as google_requests
from google.oauth2 import id_token
from app.core.config import settings


class GoogleAuthNotConfiguredError(Exception):
    pass


class GoogleTokenInvalidError(Exception):
    pass


@dataclass
class VerifiedGoogleClaims:
    sub: str
    email: str
    email_verified: bool
    full_name: str
    picture: Optional[str] = None


class GoogleOAuthVerifier:
    """Verifies official Google Sign-In ID tokens against configured OAuth client IDs."""

    VALID_ISSUERS = {"accounts.google.com", "https://accounts.google.com"}

    def get_allowed_client_ids(self) -> List[str]:
        ids: List[str] = []
        for candidate in (
            os.getenv("GOOGLE_WEB_CLIENT_ID") or settings.GOOGLE_WEB_CLIENT_ID,
            os.getenv("GOOGLE_ANDROID_CLIENT_ID") or settings.GOOGLE_ANDROID_CLIENT_ID,
        ):
            if candidate and candidate.strip():
                ids.append(candidate.strip())
        return ids

    def get_server_client_id(self) -> Optional[str]:
        web_id = os.getenv("GOOGLE_WEB_CLIENT_ID") or settings.GOOGLE_WEB_CLIENT_ID
        if web_id and web_id.strip():
            return web_id.strip()
        return None

    def is_configured(self) -> bool:
        return bool(self.get_allowed_client_ids())

    def verify_id_token(self, raw_id_token: str) -> VerifiedGoogleClaims:
        allowed_ids = self.get_allowed_client_ids()
        if not allowed_ids:
            raise GoogleAuthNotConfiguredError(
                "Google Sign-In is not configured on the backend. "
                "Set GOOGLE_WEB_CLIENT_ID (and optionally GOOGLE_ANDROID_CLIENT_ID) in backend/.env."
            )

        if not raw_id_token or not raw_id_token.strip():
            raise GoogleTokenInvalidError("Google ID token is required.")

        try:
            payload = id_token.verify_oauth2_token(
                raw_id_token.strip(),
                google_requests.Request(),
                audience=None,
            )
        except Exception as exc:
            raise GoogleTokenInvalidError("Invalid or expired Google credential.") from exc

        issuer = payload.get("iss")
        if issuer not in self.VALID_ISSUERS:
            raise GoogleTokenInvalidError("Untrusted Google token issuer.")

        aud = payload.get("aud")
        azp = payload.get("azp")
        if aud not in allowed_ids and azp not in allowed_ids:
            raise GoogleTokenInvalidError("Google credential audience does not match this application.")

        email = (payload.get("email") or "").lower().strip()
        sub = (payload.get("sub") or "").strip()
        email_verified = payload.get("email_verified") is True

        if not sub or not email:
            raise GoogleTokenInvalidError("Google credential is missing account identity.")
        if not email_verified:
            raise GoogleTokenInvalidError("Google account email address is not verified.")

        full_name = (payload.get("name") or email.split("@")[0]).strip()
        picture = payload.get("picture")

        return VerifiedGoogleClaims(
            sub=sub,
            email=email,
            email_verified=email_verified,
            full_name=full_name,
            picture=picture,
        )


_default_google_verifier = GoogleOAuthVerifier()


def get_google_verifier() -> GoogleOAuthVerifier:
    return _default_google_verifier
