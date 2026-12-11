from sqlalchemy import Column, Integer, String, Text, DateTime, ForeignKey, Float
from sqlalchemy.orm import relationship
from sqlalchemy.sql import func
from app.database.session import Base

class AiConversation(Base):
    __tablename__ = "ai_conversations"

    id = Column(Integer, primary_key=True, index=True)
    student_id = Column(Integer, ForeignKey("users.id"), nullable=False)
    title = Column(String, default="New Conversation")
    provider = Column(String, default="openai") # openai, gemini, claude
    model = Column(String, default="gpt-4o")
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    student = relationship("User")
    messages = relationship("AiMessage", back_populates="conversation", cascade="all, delete-orphan", order_by="AiMessage.created_at")
    attachments = relationship("AiAttachment", back_populates="conversation", cascade="all, delete-orphan")

class AiMessage(Base):
    __tablename__ = "ai_messages"

    id = Column(Integer, primary_key=True, index=True)
    conversation_id = Column(Integer, ForeignKey("ai_conversations.id"), nullable=False)
    role = Column(String, nullable=False) # user, assistant, system
    content = Column(Text, nullable=False)
    tokens_used = Column(Integer, default=0)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    conversation = relationship("AiConversation", back_populates="messages")
    attachments = relationship("AiAttachment", back_populates="message")

class AiAttachment(Base):
    __tablename__ = "ai_attachments"

    id = Column(Integer, primary_key=True, index=True)
    student_id = Column(Integer, ForeignKey("users.id"), nullable=False)
    conversation_id = Column(Integer, ForeignKey("ai_conversations.id"), nullable=True)
    message_id = Column(Integer, ForeignKey("ai_messages.id"), nullable=True)
    original_filename = Column(String, nullable=False)
    stored_filename = Column(String, nullable=False)
    mime_type = Column(String, nullable=False)
    file_size = Column(Integer, default=0) # in bytes
    storage_location = Column(String, nullable=False) # relative or absolute path
    attachment_type = Column(String, default="document") # "image" or "document"
    extraction_status = Column(String, default="pending") # "pending", "success", "empty", "failed"
    extracted_text = Column(Text, nullable=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    student = relationship("User")
    conversation = relationship("AiConversation", back_populates="attachments")
    message = relationship("AiMessage", back_populates="attachments")
