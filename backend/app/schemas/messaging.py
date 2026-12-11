from datetime import datetime
from typing import List, Optional
from pydantic import BaseModel, Field, field_validator


class ChatUserSummary(BaseModel):
    id: int
    full_name: str
    username: Optional[str] = None
    role: str
    institution: Optional[str] = None
    department: Optional[str] = None
    qualification: Optional[str] = None
    education_level: Optional[str] = None
    avatar_url: Optional[str] = None
    is_online: bool = False
    last_active: Optional[datetime] = None
    has_blocked: bool = False
    blocked_by: bool = False


class MessagingPrivacyUpdate(BaseModel):
    allow_email_discovery: Optional[bool] = None
    allow_phone_discovery: Optional[bool] = None
    allow_message_requests: Optional[bool] = None
    show_online_status: Optional[bool] = None
    notify_messages: Optional[bool] = None


class MessagingPrivacyResponse(BaseModel):
    allow_email_discovery: bool = False
    allow_phone_discovery: bool = False
    allow_message_requests: bool = True
    show_online_status: bool = True
    notify_messages: bool = True
    push_configured: bool = False


class PushTokenRegister(BaseModel):
    fcm_device_token: str = Field(..., min_length=10, max_length=512)


class UsernameClaimRequest(BaseModel):
    username: str

    @field_validator("username")
    @classmethod
    def validate_username(cls, v: str) -> str:
        cleaned = v.strip().lstrip("@").lower()
        import re
        if not re.match(r"^[a-z0-9._]{3,30}$", cleaned):
            raise ValueError(
                "Username must be 3-30 characters using lowercase letters, numbers, dots, or underscores."
            )
        return cleaned


class FindInviteResponse(BaseModel):
    user: ChatUserSummary
    invite_link: str


class DirectConversationCreate(BaseModel):
    target_user_id: Optional[int] = None
    username: Optional[str] = None


class GroupConversationCreate(BaseModel):
    title: str = Field(..., min_length=2, max_length=120)
    description: Optional[str] = Field(default=None, max_length=500)
    course_id: Optional[int] = None
    member_user_ids: List[int] = Field(default_factory=list)


class RequestResponseAction(BaseModel):
    action: str  # accept, decline

    @field_validator("action")
    @classmethod
    def validate_action(cls, v: str) -> str:
        cleaned = v.strip().lower()
        if cleaned not in {"accept", "decline"}:
            raise ValueError("Action must be 'accept' or 'decline'")
        return cleaned


class ConversationActionUpdate(BaseModel):
    is_pinned: Optional[bool] = None
    is_muted: Optional[bool] = None
    is_archived: Optional[bool] = None


class ChatAttachmentResponse(BaseModel):
    id: int
    original_filename: str
    mime_type: str
    file_size: int
    attachment_type: str
    download_url: str
    created_at: Optional[datetime] = None


class ChatReplySnippet(BaseModel):
    id: int
    sender_id: int
    sender_name: str
    body: str
    is_deleted: bool = False


class ChatMessageResponse(BaseModel):
    id: int
    conversation_id: int
    sender_id: int
    sender_name: str
    sender_role: str
    sender_avatar_url: Optional[str] = None
    client_msg_id: str
    message_type: str
    body: str
    reply_to: Optional[ChatReplySnippet] = None
    forwarded_from_name: Optional[str] = None
    is_edited: bool = False
    edited_at: Optional[datetime] = None
    is_deleted: bool = False
    is_pinned: bool = False
    is_announcement: bool = False
    delivery_status: str = "sent"
    attachments: List[ChatAttachmentResponse] = Field(default_factory=list)
    created_at: datetime


class MessageSendRequest(BaseModel):
    client_msg_id: str = Field(..., min_length=4, max_length=100)
    message_type: str = "text"
    body: str = ""
    attachment_ids: List[int] = Field(default_factory=list)
    reply_to_message_id: Optional[int] = None

    @field_validator("message_type")
    @classmethod
    def validate_type(cls, v: str) -> str:
        cleaned = v.strip().lower()
        if cleaned not in {"text", "image", "file"}:
            raise ValueError("Unsupported message_type")
        return cleaned


class MessageEditRequest(BaseModel):
    body: str = Field(..., min_length=1, max_length=4000)


class MessageForwardRequest(BaseModel):
    target_conversation_ids: List[int] = Field(..., min_length=1, max_length=20)


class ConversationReadRequest(BaseModel):
    last_read_message_id: Optional[int] = None


class ConversationParticipantResponse(BaseModel):
    user: ChatUserSummary
    role_in_conv: str
    request_status: str


class ConversationSummaryResponse(BaseModel):
    id: int
    kind: str
    title: Optional[str] = None
    description: Optional[str] = None
    course_id: Optional[int] = None
    peer: Optional[ChatUserSummary] = None
    participants_count: int = 2
    request_status: str = "accepted"
    peer_request_status: str = "accepted"
    is_pinned: bool = False
    is_muted: bool = False
    is_archived: bool = False
    unread_count: int = 0
    last_message_id: Optional[int] = None
    last_message_preview: Optional[str] = None
    last_message_sender_id: Optional[int] = None
    last_message_delivery_status: Optional[str] = None
    last_message_at: Optional[datetime] = None
    updated_at: Optional[datetime] = None


class AbuseReportCreate(BaseModel):
    reported_user_id: int
    conversation_id: Optional[int] = None
    message_id: Optional[int] = None
    reason: str = Field(..., min_length=2, max_length=80)
    details: Optional[str] = Field(default=None, max_length=1000)


class InAppNotificationResponse(BaseModel):
    id: int
    kind: str
    title: str
    body: str
    conversation_id: Optional[int] = None
    sender_id: Optional[int] = None
    is_read: bool = False
    created_at: datetime


class MessagingSummaryResponse(BaseModel):
    total_unread_messages: int = 0
    pending_requests_count: int = 0
    unread_notifications_count: int = 0
    push_configured: bool = False
