import io
from PIL import Image
from fastapi import UploadFile, HTTPException
import pytest

from app.database.session import SessionLocal
from app.models.user import User
from app.models.ai import AiAttachment
from app.api.v1.endpoints.ai import (
    upload_attachment,
    delete_attachment,
    get_conversation_attachments,
)

@pytest.fixture
def db_session():
    db = SessionLocal()
    yield db
    db.close()

@pytest.fixture
def current_student(db_session):
    user = db_session.query(User).filter(User.role == "student").first()
    if not user:
        user = User(
            email="test_student@smartlearn.ai",
            hashed_password="hash",
            full_name="Ethiopian Test Student",
            role="student",
            is_active=True,
            is_verified=True,
        )
        db_session.add(user)
        db_session.commit()
        db_session.refresh(user)
    return user

def test_upload_text_document(db_session, current_student):
    doc_content = b"Grade 9 Mathematics Unit 1: Sets and Functions.\nA set is a well-defined collection of distinct objects."
    upload_f = UploadFile(
        filename="math_unit1.txt",
        file=io.BytesIO(doc_content),
        headers={"content-type": "text/plain"}
    )
    result = upload_attachment(
        file=upload_f,
        conversation_id=None,
        db=db_session,
        current_user=current_student
    )
    assert result.original_filename == "math_unit1.txt"
    assert result.attachment_type == "document"
    assert result.extraction_status == "success"
    assert "Sets and Functions" in (result.extracted_text or "")

def test_upload_image_attachment(db_session, current_student):
    img = Image.new("RGB", (64, 64), color="blue")
    buf = io.BytesIO()
    img.save(buf, format="PNG")
    buf.seek(0)

    upload_f = UploadFile(
        filename="geometry_diagram.png",
        file=buf,
        headers={"content-type": "image/png"}
    )
    result = upload_attachment(
        file=upload_f,
        conversation_id=None,
        db=db_session,
        current_user=current_student
    )
    assert result.original_filename == "geometry_diagram.png"
    assert result.attachment_type == "image"
    assert result.extraction_status == "success"

def test_upload_unsupported_file_fails(db_session, current_student):
    upload_f = UploadFile(
        filename="danger.exe",
        file=io.BytesIO(b"binary"),
        headers={"content-type": "application/octet-stream"}
    )
    with pytest.raises(HTTPException) as exc_info:
        upload_attachment(
            file=upload_f,
            conversation_id=None,
            db=db_session,
            current_user=current_student
        )
    assert exc_info.value.status_code == 400
    assert "Unsupported file format" in exc_info.value.detail

def test_upload_empty_file_fails(db_session, current_student):
    upload_f = UploadFile(
        filename="empty.pdf",
        file=io.BytesIO(b""),
        headers={"content-type": "application/pdf"}
    )
    with pytest.raises(HTTPException) as exc_info:
        upload_attachment(
            file=upload_f,
            conversation_id=None,
            db=db_session,
            current_user=current_student
        )
    assert exc_info.value.status_code == 400
    assert "empty" in exc_info.value.detail.lower()

def test_delete_attachment(db_session, current_student):
    upload_f = UploadFile(
        filename="temp_note.txt",
        file=io.BytesIO(b"temporary content"),
        headers={"content-type": "text/plain"}
    )
    result = upload_attachment(
        file=upload_f,
        conversation_id=None,
        db=db_session,
        current_user=current_student
    )
    att_id = result.id

    del_res = delete_attachment(id=att_id, db=db_session, current_user=current_student)
    assert del_res["status"] == "deleted"
    assert del_res["id"] == att_id

    # Verify gone
    found = db_session.query(AiAttachment).filter(AiAttachment.id == att_id).first()
    assert found is None
