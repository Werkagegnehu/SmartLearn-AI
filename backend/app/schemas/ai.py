from pydantic import BaseModel, ConfigDict
from typing import List, Optional
from datetime import datetime

class AiMessageBase(BaseModel):
    role: str
    content: str

class AiMessageCreate(AiMessageBase):
    conversation_id: int
    tokens_used: int = 0

class AiMessageResponse(AiMessageBase):
    id: int
    created_at: Optional[datetime] = None
    model_config = ConfigDict(from_attributes=True)

class AiConversationBase(BaseModel):
    title: str = "New Conversation"
    provider: str = "openai"
    model: str = "gpt-4o"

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
    provider: str = "openai"
    model: str = "gpt-4o"

class AiChatResponse(BaseModel):
    conversation_id: int
    message: AiMessageResponse
