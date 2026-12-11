from fastapi import APIRouter, Depends, HTTPException, status, UploadFile, File, Form
from sqlalchemy.orm import Session
from typing import List, Optional
from pydantic import BaseModel
import os
import uuid
import shutil
import base64
from PIL import Image

from app.database.session import get_db
from app.models.user import User
from app.models.ai import AiConversation, AiMessage, AiAttachment
from app.schemas.ai import (
    AiConversationResponse,
    AiConversationCreate,
    AiChatRequest,
    AiChatResponse,
    AiMessageResponse,
    AiAttachmentResponse,
)
from app.api.deps import get_current_user
from app.ai.factory import get_ai_provider
from app.services.document_extractor import extract_document_text

router = APIRouter()

# Secure directory for AI Tutor attachments
BASE_DIR = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
ATTACHMENTS_DIR = os.path.join(BASE_DIR, "uploads", "ai_attachments")
os.makedirs(ATTACHMENTS_DIR, exist_ok=True)

MAX_FILE_SIZE = 20 * 1024 * 1024 # 20 Megabytes

ALLOWED_DOCUMENT_EXTENSIONS = {
    ".pdf", ".doc", ".docx", ".txt", ".rtf", ".ppt", ".pptx", ".xls", ".xlsx", ".csv"
}
ALLOWED_IMAGE_EXTENSIONS = {
    ".jpg", ".jpeg", ".png", ".webp"
}

class ConversationUpdate(BaseModel):
    title: str

@router.get("/providers")
def get_available_ai_providers():
    return [
        {
            "id": "openrouter",
            "name": "OpenRouter (GPT-4o / Claude / DeepSeek)",
            "is_configured": bool(os.getenv("OPENROUTER_API_KEY")),
            "default_model": os.getenv("OPENROUTER_MODEL", "openai/gpt-4o"),
            "models": [
                "openai/gpt-4o",
                "openai/gpt-4o-mini",
                "anthropic/claude-3.5-sonnet",
                "deepseek/deepseek-r1",
                "google/gemini-2.0-flash-exp:free"
            ]
        },
        {
            "id": "openai",
            "name": "OpenAI ChatGPT-4o",
            "is_configured": bool(os.getenv("OPENAI_API_KEY")),
            "default_model": os.getenv("OPENAI_MODEL", "gpt-4o"),
            "models": ["gpt-4o", "gpt-4o-mini", "o1", "o3-mini"]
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
            "id": "deepseek",
            "name": "DeepSeek R1 / V3",
            "is_configured": bool(os.getenv("DEEPSEEK_API_KEY")),
            "default_model": "deepseek-r1",
            "models": ["deepseek-r1", "deepseek-v3"]
        },
        {
            "id": "photomath",
            "name": "Photomath Math Engine",
            "is_configured": False,
            "default_model": "photomath-step-solver",
            "models": ["photomath-step-solver", "photomath-algebra"]
        },
        {
            "id": "notebooklm",
            "name": "Google NotebookLM",
            "is_configured": False,
            "default_model": "notebooklm-grounded",
            "models": ["notebooklm-grounded"]
        },
        {
            "id": "grok",
            "name": "xAI Grok",
            "is_configured": bool(os.getenv("XAI_API_KEY")),
            "default_model": "grok-2",
            "models": ["grok-2"]
        }
    ]

@router.get("/conversations", response_model=List[AiConversationResponse])
def get_conversations(db: Session = Depends(get_db), current_user: User = Depends(get_current_user)):
    return db.query(AiConversation).filter(
        AiConversation.student_id == current_user.id
    ).order_by(AiConversation.created_at.desc()).all()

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


# ==================================================
# ATTACHMENT UPLOAD, LIST & DELETE ENDPOINTS
# ==================================================

@router.post("/attachments/upload", response_model=AiAttachmentResponse)
def upload_attachment(
    file: UploadFile = File(...),
    conversation_id: Optional[int] = Form(None),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    """
    Securely uploads a student study document or problem image,
    validates format and size, runs extraction for documents,
    and returns attachment metadata.
    """
    # 1. Sanitize filename and validate extension
    original_name = os.path.basename(file.filename or "attachment")
    ext = os.path.splitext(original_name)[1].lower()

    if ext in ALLOWED_IMAGE_EXTENSIONS:
        attachment_type = "image"
    elif ext in ALLOWED_DOCUMENT_EXTENSIONS:
        attachment_type = "document"
    else:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Unsupported file format '{ext}'. Supported formats: PDF, DOCX, PPTX, XLSX, CSV, TXT, JPG, PNG, WEBP."
        )

    # 2. Check conversation ownership if provided
    if conversation_id:
        conv = db.query(AiConversation).filter(
            AiConversation.id == conversation_id,
            AiConversation.student_id == current_user.id
        ).first()
        if not conv:
            raise HTTPException(status_code=404, detail="Conversation not found or unauthorized")

    # 3. Read content and validate file size (20 MB limit)
    contents = file.file.read()
    file_size = len(contents)
    if file_size > MAX_FILE_SIZE:
        raise HTTPException(
            status_code=status.HTTP_413_REQUEST_ENTITY_TOO_LARGE,
            detail=f"File exceeds maximum allowed size of 20 MB (got {file_size / (1024*1024):.2f} MB)."
        )
    if file_size == 0:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Uploaded file is empty (0 bytes)."
        )

    # 4. Generate safe unique filename on disk
    unique_prefix = uuid.uuid4().hex
    clean_base = "".join(c for c in os.path.splitext(original_name)[0] if c.isalnum() or c in ("-", "_")).strip()
    if not clean_base:
        clean_base = "file"
    stored_filename = f"{unique_prefix}_{clean_base}{ext}"
    stored_path = os.path.join(ATTACHMENTS_DIR, stored_filename)

    # Save to disk
    with open(stored_path, "wb") as f:
        f.write(contents)

    # 5. Extract text or validate image
    extracted_text = None
    extraction_status = "success"

    if attachment_type == "document":
        extracted_text, extraction_status = extract_document_text(stored_path, file.content_type or "")
    elif attachment_type == "image":
        try:
            with Image.open(stored_path) as img:
                img.verify()
            extraction_status = "success"
        except Exception as e:
            if os.path.exists(stored_path):
                os.remove(stored_path)
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=f"Uploaded image is corrupt or invalid: {str(e)}"
            )

    # 6. Save in PostgreSQL
    attachment = AiAttachment(
        student_id=current_user.id,
        conversation_id=conversation_id,
        original_filename=original_name,
        stored_filename=stored_filename,
        mime_type=file.content_type or ("image/" + ext.replace(".", "") if attachment_type == "image" else "application/octet-stream"),
        file_size=file_size,
        storage_location=stored_path,
        attachment_type=attachment_type,
        extraction_status=extraction_status,
        extracted_text=extracted_text,
    )
    db.add(attachment)
    db.commit()
    db.refresh(attachment)

    return AiAttachmentResponse.model_validate(attachment)


@router.get("/conversations/{id}/attachments", response_model=List[AiAttachmentResponse])
def get_conversation_attachments(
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

    attachments = db.query(AiAttachment).filter(
        AiAttachment.conversation_id == id,
        AiAttachment.student_id == current_user.id
    ).order_by(AiAttachment.created_at.asc()).all()
    return attachments


@router.delete("/attachments/{id}")
def delete_attachment(
    id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    attachment = db.query(AiAttachment).filter(
        AiAttachment.id == id,
        AiAttachment.student_id == current_user.id
    ).first()
    if not attachment:
        raise HTTPException(status_code=404, detail="Attachment not found")

    # Safely delete file from disk
    if attachment.storage_location and os.path.exists(attachment.storage_location):
        try:
            os.remove(attachment.storage_location)
        except Exception:
            pass

    db.delete(attachment)
    db.commit()
    return {"status": "deleted", "id": id}


# ==================================================
# CHAT WITH ATTACHMENT GROUNDING & MULTIMODAL VISION
# ==================================================

@router.post("/chat", response_model=AiChatResponse)
def chat_with_ai(
    req: AiChatRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    # 1. Get or Create Conversation
    effective_provider = (req.provider or os.getenv("AI_PROVIDER", "openrouter")).strip().lower()
    effective_model = (req.model or os.getenv("OPENROUTER_MODEL", "openai/gpt-4o")).strip()

    if req.conversation_id:
        conv = db.query(AiConversation).filter(
            AiConversation.id == req.conversation_id,
            AiConversation.student_id == current_user.id
        ).first()
        if not conv:
            raise HTTPException(status_code=404, detail="Conversation not found")
        if req.provider:
            conv.provider = effective_provider
        if req.model:
            conv.model = effective_model
    else:
        title_text = req.message[:35] + "..." if len(req.message) > 35 else req.message
        conv = AiConversation(
            student_id=current_user.id,
            title=title_text or "New Conversation",
            provider=effective_provider,
            model=effective_model
        )
        db.add(conv)
        db.flush()

    # 2. Add User Message
    user_msg = AiMessage(conversation_id=conv.id, role="user", content=req.message)
    db.add(user_msg)
    db.flush()

    # 3. Associate and Process Attachments
    attached_items = []
    if req.attachment_ids:
        attached_items = db.query(AiAttachment).filter(
            AiAttachment.id.in_(req.attachment_ids),
            AiAttachment.student_id == current_user.id
        ).all()

        for att in attached_items:
            att.conversation_id = conv.id
            att.message_id = user_msg.id

    # 4. Build Grounded Prompt / Multimodal Message
    document_context_parts = []
    image_parts = []

    for att in attached_items:
        if att.attachment_type == "document" and att.extracted_text:
            document_context_parts.append(
                f"=== ATTACHED STUDY MATERIAL: {att.original_filename} ===\n"
                f"{att.extracted_text}\n"
                f"=== END ATTACHED MATERIAL ==="
            )
        elif att.attachment_type == "image" and att.storage_location and os.path.exists(att.storage_location):
            try:
                with open(att.storage_location, "rb") as img_f:
                    img_b64 = base64.b64encode(img_f.read()).decode("utf-8")
                mime = att.mime_type or "image/jpeg"
                image_parts.append({
                    "type": "image_url",
                    "image_url": {"url": f"data:{mime};base64,{img_b64}"}
                })
            except Exception:
                pass

    # Build prompt string incorporating extracted study materials
    prompt_text = req.message
    if document_context_parts:
        grounded_context = "\n\n".join(document_context_parts)
        prompt_text = (
            f"The student has attached the following study material:\n\n"
            f"{grounded_context}\n\n"
            f"Student Question: {req.message}\n"
            f"Please prioritize the attached material and answer the student's question clearly with step-by-step guidance."
        )

    # 5. Build conversation history
    history = db.query(AiMessage).filter(
        AiMessage.conversation_id == conv.id,
        AiMessage.id != user_msg.id
    ).order_by(AiMessage.created_at.asc()).limit(10).all()

    formatted_messages = []
    for m in history:
        formatted_messages.append({"role": m.role, "content": m.content})

    # For the current user turn: multimodal list if images are present, otherwise string
    if image_parts:
        current_content = [{"type": "text", "text": prompt_text}] + image_parts
        formatted_messages.append({"role": "user", "content": current_content})
    else:
        formatted_messages.append({"role": "user", "content": prompt_text})

    # 6. Generate AI Response with real provider (no fake fallback responses)
    try:
        provider_instance = get_ai_provider(conv.provider)
        ai_reply_text = provider_instance.generate_response(conv.model, formatted_messages)
    except Exception as e:
        db.rollback()
        safe_err = str(e)
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail=f"AI generation failed: {safe_err}"
        )

    # 7. Save AI Message ONLY upon successful genuine generation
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
