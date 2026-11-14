from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session
from typing import List, Optional
from pydantic import BaseModel
import os

from app.database.session import get_db
from app.models.user import User
from app.models.ai import AiConversation, AiMessage
from app.schemas.ai import AiConversationResponse, AiConversationCreate, AiChatRequest, AiChatResponse, AiMessageResponse
from app.api.deps import get_current_user
from app.ai.factory import get_ai_provider

router = APIRouter()

class ConversationUpdate(BaseModel):
    title: str

@router.get("/providers")
def get_available_ai_providers():
    return [
        {
            "id": "openai",
            "name": "OpenAI ChatGPT-4o",
            "is_configured": bool(os.getenv("OPENAI_API_KEY")),
            "default_model": os.getenv("OPENAI_MODEL", "gpt-4o"),
            "models": ["gpt-4o", "gpt-4o-mini", "o1", "o3-mini"]
        },
        {
            "id": "deepseek",
            "name": "DeepSeek R1 / V3",
            "is_configured": True,
            "default_model": "deepseek-r1",
            "models": ["deepseek-r1", "deepseek-v3"]
        },
        {
            "id": "gemini",
            "name": "Google Gemini",
            "is_configured": bool(os.getenv("GEMINI_API_KEY")),
            "default_model": "gemini-2.5-flash",
            "models": ["gemini-2.5-flash", "gemini-2.5-pro"]
        },
        {
            "id": "claude",
            "name": "Anthropic Claude",
            "is_configured": bool(os.getenv("ANTHROPIC_API_KEY")),
            "default_model": "claude-3-5-sonnet",
            "models": ["claude-3-5-sonnet", "claude-3-5-haiku"]
        },
        {
            "id": "photomath",
            "name": "Photomath Math Engine",
            "is_configured": True,
            "default_model": "photomath-step-solver",
            "models": ["photomath-step-solver", "photomath-algebra"]
        },
        {
            "id": "notebooklm",
            "name": "Google NotebookLM",
            "is_configured": True,
            "default_model": "notebooklm-grounded",
            "models": ["notebooklm-grounded"]
        },
        {
            "id": "grok",
            "name": "xAI Grok",
            "is_configured": True,
            "default_model": "grok-2",
            "models": ["grok-2"]
        }
    ]

@router.get("/conversations", response_model=List[AiConversationResponse])
def get_conversations(db: Session = Depends(get_db), current_user: User = Depends(get_current_user)):
    return db.query(AiConversation).filter(
        AiConversation.student_id == current_user.id
    ).order_by(AiConversation.updated_at.desc()).all()

@router.get("/conversations/{id}/messages", response_model=List[AiMessageResponse])
def get_conversation_messages(
    id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    conv = db.query(AiConversation).filter(
        AiConversation.id == id,
        AiConversation.student_id == current_user.id
    ).first()
    if not conv:
        raise HTTPException(status_code=404, detail="Conversation not found")
        
    messages = db.query(AiMessage).filter(
        AiMessage.conversation_id == id
    ).order_by(AiMessage.created_at.asc()).all()
    return messages

@router.put("/conversations/{id}")
def update_conversation(
    id: int,
    update_in: ConversationUpdate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    conv = db.query(AiConversation).filter(
        AiConversation.id == id,
        AiConversation.student_id == current_user.id
    ).first()
    if not conv:
        raise HTTPException(status_code=404, detail="Conversation not found")
    conv.title = update_in.title
    db.commit()
    return {"status": "success", "title": conv.title}

@router.delete("/conversations/{id}")
def delete_conversation(
    id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    conv = db.query(AiConversation).filter(
        AiConversation.id == id,
        AiConversation.student_id == current_user.id
    ).first()
    if not conv:
        raise HTTPException(status_code=404, detail="Conversation not found")
    db.delete(conv)
    db.commit()
    return {"status": "deleted"}

@router.post("/chat", response_model=AiChatResponse)
def chat_with_ai(
    req: AiChatRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    # 1. Get or Create Conversation
    if req.conversation_id:
        conv = db.query(AiConversation).filter(
            AiConversation.id == req.conversation_id,
            AiConversation.student_id == current_user.id
        ).first()
        if not conv:
            raise HTTPException(status_code=404, detail="Conversation not found")
    else:
        title_text = req.message[:35] + "..." if len(req.message) > 35 else req.message
        conv = AiConversation(
            student_id=current_user.id,
            title=title_text,
            provider=req.provider,
            model=req.model
        )
        db.add(conv)
        db.flush()

    # 2. Add User Message
    user_msg = AiMessage(conversation_id=conv.id, role="user", content=req.message)
    db.add(user_msg)
    db.flush()

    # 3. Retrieve Context (last 10 messages)
    history = db.query(AiMessage).filter(
        AiMessage.conversation_id == conv.id
    ).order_by(AiMessage.created_at.asc()).limit(10).all()
    formatted_messages = [{"role": m.role, "content": m.content} for m in history]

    # 4. Generate AI Response
    provider_instance = get_ai_provider(conv.provider)
    ai_reply_text = provider_instance.generate_response(conv.model, formatted_messages)

    # 5. Save AI Message
    ai_msg = AiMessage(
        conversation_id=conv.id,
        role="assistant",
        content=ai_reply_text,
        tokens_used=len(ai_reply_text.split())
    )
    db.add(ai_msg)
    db.commit()
    db.refresh(ai_msg)

    return AiChatResponse(
        conversation_id=conv.id,
        message=AiMessageResponse.model_validate(ai_msg)
    )
