from pydantic import BaseModel, ConfigDict
from typing import List, Optional
from datetime import datetime

class AiAttachmentResponse(BaseModel):
    id: int
    student_id: int
    conversation_id: Optional[int] = None
    message_id: Optional[int] = None
    original_filename: str
    stored_filename: str
    mime_type: str
    file_size: int
    attachment_type: str  # "image" or "document"
    extraction_status: str  # "pending", "success", "empty", "failed"
    extracted_text: Optional[str] = None
    created_at: Optional[datetime] = None
    model_config = ConfigDict(from_attributes=True)

class AiMessageBase(BaseModel):
    role: str
    content: str

class AiMessageCreate(AiMessageBase):
    conversation_id: int
    tokens_used: int = 0

class AiMessageResponse(AiMessageBase):
    id: int
    created_at: Optional[datetime] = None
    attachments: List[AiAttachmentResponse] = []
    model_config = ConfigDict(from_attributes=True)

class AiConversationBase(BaseModel):
    title: str = "New Conversation"
    provider: str = "openrouter"
    model: str = "openai/gpt-4o"

class AiConversationCreate(AiConversationBase):
    pass

class AiConversationResponse(AiConversationBase):
    id: int
    student_id: int
    created_at: Optional[datetime] = None
    messages: List[AiMessageResponse] = []
    model_config = ConfigDict(from_attributes=True)

class AiChatRequest(BaseModel):
    conversation_id: Optional[int] = None
    message: str
    provider: str = "openrouter"
    model: str = "openai/gpt-4o"
    attachment_ids: Optional[List[int]] = None

class AiChatResponse(BaseModel):
    conversation_id: int
    message: AiMessageResponse
