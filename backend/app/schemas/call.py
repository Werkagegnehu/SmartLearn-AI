from datetime import datetime
from typing import Any, Dict, List, Optional
from pydantic import BaseModel, Field


class CallIceServer(BaseModel):
    urls: List[str]
    username: Optional[str] = None
    credential: Optional[str] = None


class CallConfigResponse(BaseModel):
    configured: bool
    provider: str
    ice_servers: List[CallIceServer] = Field(default_factory=list)
    livekit_url: Optional[str] = None
    setup_message: str


class CallCreateRequest(BaseModel):
    call_type: str = "direct"  # direct, group
    media_mode: str = "video"  # video, audio
    target_user_id: Optional[int] = None
    conversation_id: Optional[int] = None
    group_id: Optional[int] = None
    scheduled_session_id: Optional[int] = None


class CallSignalRequest(BaseModel):
    target_user_id: Optional[int] = None
    signal_type: str  # offer, answer, ice, media_state
    payload: Dict[str, Any]


class CallSessionResponse(BaseModel):
    id: int
    room_code: str
    call_type: str
    media_mode: str
    conversation_id: Optional[int] = None
    group_id: Optional[int] = None
    course_id: Optional[int] = None
    initiated_by_id: int
    initiator_name: Optional[str] = None
    provider: str
    status: str
    room_token: Optional[str] = None
    ice_servers: List[CallIceServer] = Field(default_factory=list)
    livekit_url: Optional[str] = None
    participants: List[Dict[str, Any]] = Field(default_factory=list)
    started_at: Optional[datetime] = None
    answered_at: Optional[datetime] = None
    ended_at: Optional[datetime] = None
