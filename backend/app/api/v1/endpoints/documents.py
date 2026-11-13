from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session
from typing import List, Optional
from app.database.session import get_db
from app.models.user import User
from app.models.document import Document, DocumentReadingProgress, DocumentBookmark
from app.schemas.document import DocumentResponse, DocumentCreate, ReadingProgressUpdate, BookmarkCreate, BookmarkResponse
from app.api.deps import get_current_user

router = APIRouter()

@router.get("/", response_model=List[DocumentResponse])
def get_documents(
    search: Optional[str] = None,
    category: Optional[str] = None,
    db: Session = Depends(get_db),
    current_user: Optional[User] = Depends(get_current_user)
):
    query = db.query(Document)
    if search:
        query = query.filter(Document.title.ilike(f"%{search}%"))
    if category:
        query = query.filter(Document.category == category)

    docs = query.all()
    result = []
    for d in docs:
        res = DocumentResponse.model_validate(d)
        if current_user:
            prog = db.query(DocumentReadingProgress).filter(
                DocumentReadingProgress.document_id == d.id,
                DocumentReadingProgress.student_id == current_user.id
            ).first()
            if prog:
                res.current_page = prog.current_page
                res.is_completed = prog.is_completed
                res.progress_percentage = round((prog.current_page / max(prog.total_pages, 1)) * 100, 1)
        result.append(res)
    return result

@router.post("/", response_model=DocumentResponse, status_code=status.HTTP_201_CREATED)
def create_document(
    doc_in: DocumentCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    doc = Document(
        title=doc_in.title,
        category=doc_in.category,
        file_path=doc_in.file_path,
        file_size_mb=doc_in.file_size_mb,
        pages_count=doc_in.pages_count,
        uploader_id=current_user.id
    )
    db.add(doc)
    db.commit()
    db.refresh(doc)
    return DocumentResponse.model_validate(doc)

@router.post("/{document_id}/progress")
def update_reading_progress(
    document_id: int,
    progress_in: ReadingProgressUpdate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    doc = db.query(Document).filter(Document.id == document_id).first()
    if not doc:
        raise HTTPException(status_code=404, detail="Document not found")

    prog = db.query(DocumentReadingProgress).filter(
        DocumentReadingProgress.document_id == document_id,
        DocumentReadingProgress.student_id == current_user.id
    ).first()

    if not prog:
        prog = DocumentReadingProgress(
            student_id=current_user.id,
            document_id=document_id,
            current_page=progress_in.current_page,
            total_pages=progress_in.total_pages,
            is_completed=progress_in.is_completed
        )
        db.add(prog)
    else:
        prog.current_page = progress_in.current_page
        prog.total_pages = progress_in.total_pages
        prog.is_completed = progress_in.is_completed

    db.commit()
    return {"status": "success", "current_page": prog.current_page}

@router.post("/{document_id}/bookmarks", response_model=BookmarkResponse)
def add_bookmark(
    document_id: int,
    bookmark_in: BookmarkCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    bookmark = DocumentBookmark(
        student_id=current_user.id,
        document_id=document_id,
        page_number=bookmark_in.page_number,
        note=bookmark_in.note
    )
    db.add(bookmark)
    db.commit()
    db.refresh(bookmark)
    return bookmark
