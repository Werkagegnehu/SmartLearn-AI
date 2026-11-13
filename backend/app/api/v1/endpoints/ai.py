from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session
from typing import List
from app.database.session import get_db
from app.models.user import User
from app.models.ai import AiConversation, AiMessage
from app.schemas.ai import AiConversationResponse, AiConversationCreate, AiChatRequest, AiChatResponse, AiMessageResponse
from app.api.deps import get_current_user
from app.ai.factory import get_ai_provider

router = APIRouter()

@router.get("/conversations", response_model=List[AiConversationResponse])
def get_conversations(db: Session = Depends(get_db), current_user: User = Depends(get_current_user)):
    return db.query(AiConversation).filter(AiConversation.student_id == current_user.id).all()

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
        conv = AiConversation(
            student_id=current_user.id,
            title=req.message[:30] + "..." if len(req.message) > 30 else req.message,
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
    history = db.query(AiMessage).filter(AiMessage.conversation_id == conv.id).order_by(AiMessage.created_at.asc()).limit(10).all()
    formatted_messages = [{"role": m.role, "content": m.content} for m in history]

    # 4. Generate AI Response
    provider_instance = get_ai_provider(conv.provider)
    ai_reply_text = provider_instance.generate_response(conv.model, formatted_messages)

    # 5. Save AI Message
    ai_msg = AiMessage(conversation_id=conv.id, role="assistant", content=ai_reply_text, tokens_used=len(ai_reply_text.split()))
    db.add(ai_msg)
    db.commit()
    db.refresh(ai_msg)

    return AiChatResponse(
        conversation_id=conv.id,
        message=AiMessageResponse.model_validate(ai_msg)
    )
