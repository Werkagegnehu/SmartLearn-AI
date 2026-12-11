import logging
import os
import smtplib
import ssl
from email.message import EmailMessage
from typing import Optional

import httpx
from app.core.config import settings

logger = logging.getLogger(__name__)


class EmailServiceNotConfiguredError(Exception):
    pass


class EmailDeliveryError(Exception):
    pass


class EmailDeliveryService:
    """Delivers real transactional emails via SMTP or Resend without exposing secrets."""

    def _provider(self) -> str:
        mode = (os.getenv("EMAIL_PROVIDER") or settings.EMAIL_PROVIDER or "auto").strip().lower()
        resend_key = os.getenv("RESEND_API_KEY") or settings.RESEND_API_KEY
        smtp_host = os.getenv("SMTP_HOST") or settings.SMTP_HOST
        smtp_from = os.getenv("SMTP_FROM_EMAIL") or settings.SMTP_FROM_EMAIL

        if mode == "resend" and resend_key:
            return "resend"
        if mode == "smtp" and smtp_host and smtp_from:
            return "smtp"
        if mode == "auto":
            if resend_key:
                return "resend"
            if smtp_host and smtp_from:
                return "smtp"
        return "none"

    def is_configured(self) -> bool:
        return self._provider() != "none"

    def send_verification_email(
        self,
        *,
        to_email: str,
        full_name: str,
        code: str,
        expires_minutes: int,
    ) -> None:
        subject = "Verify your SmartLearn AI account"
        plain = (
            f"Hello {full_name},\n\n"
            f"Welcome to SmartLearn AI! Enter the verification code below in the app to verify your email address:\n\n"
            f"Verification Code: {code}\n\n"
            f"This code expires in {expires_minutes} minutes and can only be used once.\n"
            f"If you did not create a SmartLearn AI account, you can safely ignore this message.\n"
        )
        html = (
            "<div style='font-family:Arial,sans-serif;max-width:520px;margin:auto;padding:24px;"
            "background:#08142c;color:#f8fafc;border-radius:16px;'>"
            "<h2 style='color:#00e5ff;margin-top:0;'>Verify your email address</h2>"
            f"<p>Hello {full_name},</p>"
            "<p>Use the one-time code below in SmartLearn AI to activate your account:</p>"
            f"<div style='font-size:28px;font-weight:bold;letter-spacing:6px;padding:14px 20px;"
            "background:#0f2147;color:#ffffff;border-radius:12px;text-align:center;margin:18px 0;'>"
            f"{code}</div>"
            f"<p style='color:#94a3b8;font-size:13px;'>Expires in {expires_minutes} minutes (single use).</p>"
            "</div>"
        )
        self._send(to_email=to_email, subject=subject, plain_text=plain, html_body=html)

    def send_password_reset_email(
        self,
        *,
        to_email: str,
        full_name: str,
        code: str,
        expires_minutes: int,
    ) -> None:
        subject = "Reset your SmartLearn AI password"
        plain = (
            f"Hello {full_name},\n\n"
            f"We received a request to reset your SmartLearn AI password.\n"
            f"Password Reset Code: {code}\n\n"
            f"This code expires in {expires_minutes} minutes and can only be used once.\n"
            f"If you did not request a password reset, no action is required.\n"
        )
        html = (
            "<div style='font-family:Arial,sans-serif;max-width:520px;margin:auto;padding:24px;"
            "background:#08142c;color:#f8fafc;border-radius:16px;'>"
            "<h2 style='color:#818cf8;margin-top:0;'>Password Reset Request</h2>"
            f"<p>Hello {full_name},</p>"
            "<p>Enter this one-time code in SmartLearn AI to choose a new password:</p>"
            f"<div style='font-size:28px;font-weight:bold;letter-spacing:6px;padding:14px 20px;"
            "background:#0f2147;color:#ffffff;border-radius:12px;text-align:center;margin:18px 0;'>"
            f"{code}</div>"
            f"<p style='color:#94a3b8;font-size:13px;'>Expires in {expires_minutes} minutes (single use).</p>"
            "</div>"
        )
        self._send(to_email=to_email, subject=subject, plain_text=plain, html_body=html)

    def _send(self, *, to_email: str, subject: str, plain_text: str, html_body: str) -> None:
        provider = self._provider()
        if provider == "none":
            raise EmailServiceNotConfiguredError(
                "Email delivery service is not configured on the server. "
                "Set SMTP_HOST/SMTP_FROM_EMAIL/SMTP_USERNAME/SMTP_PASSWORD or RESEND_API_KEY in backend/.env."
            )
        if provider == "resend":
            self._send_via_resend(to_email, subject, plain_text, html_body)
            return
        self._send_via_smtp(to_email, subject, plain_text, html_body)

    def _send_via_resend(self, to_email: str, subject: str, plain_text: str, html_body: str) -> None:
        api_key = os.getenv("RESEND_API_KEY") or settings.RESEND_API_KEY
        from_email = os.getenv("SMTP_FROM_EMAIL") or settings.SMTP_FROM_EMAIL or "no-reply@smartlearn.ai"
        from_name = os.getenv("SMTP_FROM_NAME") or settings.SMTP_FROM_NAME or "SmartLearn AI"

        try:
            resp = httpx.post(
                "https://api.resend.com/emails",
                headers={"Authorization": f"Bearer {api_key}"},
                json={
                    "from": f"{from_name} <{from_email}>",
                    "to": [to_email],
                    "subject": subject,
                    "text": plain_text,
                    "html": html_body,
                },
                timeout=12.0,
            )
            if resp.status_code >= 400:
                logger.warning("Resend delivery failed with HTTP %s", resp.status_code)
                raise EmailDeliveryError("Email provider rejected the message.")
            logger.info("Transactional email dispatched via Resend")
        except EmailDeliveryError:
            raise
        except Exception as exc:
            logger.warning("Resend network error: %s", type(exc).__name__)
            raise EmailDeliveryError("Failed to connect to email delivery provider.") from exc

    def _send_via_smtp(self, to_email: str, subject: str, plain_text: str, html_body: str) -> None:
        host = os.getenv("SMTP_HOST") or settings.SMTP_HOST or ""
        port = int(os.getenv("SMTP_PORT") or settings.SMTP_PORT or 587)
        username = os.getenv("SMTP_USERNAME") or settings.SMTP_USERNAME
        password = os.getenv("SMTP_PASSWORD") or settings.SMTP_PASSWORD
        from_email = os.getenv("SMTP_FROM_EMAIL") or settings.SMTP_FROM_EMAIL or username or ""
        from_name = os.getenv("SMTP_FROM_NAME") or settings.SMTP_FROM_NAME or "SmartLearn AI"
        use_tls = (os.getenv("SMTP_USE_TLS") or str(settings.SMTP_USE_TLS)).lower() in ("1", "true", "yes")
        use_ssl = (os.getenv("SMTP_USE_SSL") or str(settings.SMTP_USE_SSL)).lower() in ("1", "true", "yes")

        msg = EmailMessage()
        msg["Subject"] = subject
        msg["From"] = f"{from_name} <{from_email}>"
        msg["To"] = to_email
        msg.set_content(plain_text)
        msg.add_alternative(html_body, subtype="html")

        try:
            context = ssl.create_default_context()
            if use_ssl:
                with smtplib.SMTP_SSL(host, port, timeout=12, context=context) as server:
                    if username and password:
                        server.login(username, password)
                    server.send_message(msg)
            else:
                with smtplib.SMTP(host, port, timeout=12) as server:
                    if use_tls:
                        server.starttls(context=context)
                    if username and password:
                        server.login(username, password)
                    server.send_message(msg)
            logger.info("Transactional email dispatched via SMTP")
        except Exception as exc:
            logger.warning("SMTP delivery failed: %s", type(exc).__name__)
            raise EmailDeliveryError("Failed to send email via configured SMTP server.") from exc


_default_email_service = EmailDeliveryService()


def get_email_service() -> EmailDeliveryService:
    return _default_email_service
