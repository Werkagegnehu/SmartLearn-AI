from datetime import datetime
from typing import Any, Dict, List, Optional
from pydantic import BaseModel, Field


class StudyGroupCreate(BaseModel):
    name: str = Field(..., min_length=2, max_length=140)
    description: Optional[str] = Field(default=None, max_length=1000)
    course_id: Optional[int] = None
    requires_approval: bool = True
    auto_create_invite: bool = True
    member_user_ids: List[int] = Field(default_factory=list)


class StudyGroupUpdate(BaseModel):
    name: Optional[str] = Field(default=None, min_length=2, max_length=140)
    description: Optional[str] = Field(default=None, max_length=1000)
    requires_approval: Optional[bool] = None
    status: Optional[str] = None  # active, archived


class GroupInvitationCreate(BaseModel):
    invited_user_id: Optional[int] = None
    expires_in_hours: int = Field(default=168, ge=1, le=720)
    max_uses: Optional[int] = Field(default=100, ge=1, le=500)


class GroupJoinByCodeRequest(BaseModel):
    invite_code: str = Field(..., min_length=4, max_length=128)


class GroupMemberAddRequest(BaseModel):
    user_id: Optional[int] = None
    user_ids: List[int] = Field(default_factory=list)
    identifier: Optional[str] = Field(default=None, max_length=255)  # email or @username
    role: str = Field(default="student")  # student or co_teacher


class GroupMemberCandidateResponse(BaseModel):
    user_id: int
    full_name: str
    username: Optional[str] = None
    avatar_url: Optional[str] = None
    user_role: str
    is_enrolled: bool = False


class GroupMemberRoleUpdate(BaseModel):
    role: str  # co_teacher, student


class GroupNotificationPrefsUpdate(BaseModel):
    notify_messages: Optional[bool] = None
    notify_announcements: Optional[bool] = None
    notify_calls: Optional[bool] = None


class GroupAnnouncementCreate(BaseModel):
    title: str = Field(..., min_length=2, max_length=160)
    body: str = Field(..., min_length=1, max_length=4000)
    pin: bool = False
    attachment_ids: List[int] = Field(default_factory=list)
    metadata: Optional[Dict[str, Any]] = None


class ScheduledSessionCreate(BaseModel):
    title: str = Field(..., min_length=2, max_length=160)
    description: Optional[str] = Field(default=None, max_length=1000)
    scheduled_start: datetime
    duration_minutes: int = Field(default=45, ge=5, le=480)


class GroupReportRequest(BaseModel):
    reason: str = Field(..., min_length=2, max_length=500)
    details: Optional[str] = Field(default=None, max_length=2000)
    message_id: Optional[int] = None
    reported_user_id: Optional[int] = None


class GroupMemberResponse(BaseModel):
    user_id: int
    full_name: str
    username: Optional[str] = None
    avatar_url: Optional[str] = None
    user_role: str
    group_role: str
    status: str
    joined_at: Optional[datetime] = None


class GroupInvitationResponse(BaseModel):
    id: int
    group_id: int
    invited_user_id: Optional[int] = None
    invite_code: str
    invite_link: str
    status: str
    max_uses: Optional[int] = None
    use_count: int = 0
    expires_at: datetime
    created_at: Optional[datetime] = None


class StudyGroupSummaryResponse(BaseModel):
    id: int
    conversation_id: int
    course_id: Optional[int] = None
    course_title: Optional[str] = None
    owner_teacher_id: int
    owner_name: Optional[str] = None
    name: str
    description: Optional[str] = None
    photo_url: Optional[str] = None
    status: str
    is_private: bool = True
    requires_approval: bool = True
    my_role: str = "student"
    my_status: str = "active"
    members_count: int = 1
    pending_requests_count: int = 0
    unread_count: int = 0
    pinned_message_id: Optional[int] = None
    active_invite_code: Optional[str] = None
    notify_messages: bool = True
    notify_announcements: bool = True
    notify_calls: bool = True
    created_at: Optional[datetime] = None
