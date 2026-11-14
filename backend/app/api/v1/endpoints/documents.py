from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session
from typing import List, Optional
from app.database.session import get_db
from app.models.user import User
from app.models.document import Document, DocumentReadingProgress, DocumentBookmark
from app.schemas.document import DocumentResponse, DocumentCreate, ReadingProgressUpdate, BookmarkCreate, BookmarkResponse
from app.api.deps import get_current_user

router = APIRouter()

SAMPLE_LIBRARY = [
    {
        "title": "Artificial Intelligence: A Modern Approach",
        "author": "Stuart Russell & Peter Norvig",
        "category": "Computer Science",
        "description": "The quintessential textbook on AI, covering search algorithms, machine learning, deep learning, logic, and multi-agent systems.",
        "cover_image_url": "https://images.unsplash.com/photo-1620712943543-bcc4688e7485?w=500&auto=format&fit=crop&q=80",
        "file_path": "https://raw.githubusercontent.com/pdf-association/pdf-samples/master/general/sample.pdf",
        "file_size_mb": 14.2,
        "pages_count": 1152,
        "is_book": True,
        "rating": 4.9,
        "download_count": 8920,
        "language": "en"
    },
    {
        "title": "Introduction to Algorithms (CLRS 4th Edition)",
        "author": "Thomas H. Cormen et al.",
        "category": "Computer Science",
        "description": "Comprehensive reference and core syllabus book for algorithms, graphs, dynamic programming, and complexity classes.",
        "cover_image_url": "https://images.unsplash.com/photo-1516116211227-bbc15c544e68?w=500&auto=format&fit=crop&q=80",
        "file_path": "https://raw.githubusercontent.com/pdf-association/pdf-samples/master/general/sample.pdf",
        "file_size_mb": 22.8,
        "pages_count": 1312,
        "is_book": True,
        "rating": 5.0,
        "download_count": 12400,
        "language": "en"
    },
    {
        "title": "Calculus: Early Transcendentals",
        "author": "James Stewart",
        "category": "Mathematics",
        "description": "Master single and multivariable calculus, limits, derivatives, integration, and differential equations.",
        "cover_image_url": "https://images.unsplash.com/photo-1635070041078-e363dbe005cb?w=500&auto=format&fit=crop&q=80",
        "file_path": "https://raw.githubusercontent.com/pdf-association/pdf-samples/master/general/sample.pdf",
        "file_size_mb": 18.5,
        "pages_count": 960,
        "is_book": True,
        "rating": 4.8,
        "download_count": 7650,
        "language": "en"
    },
    {
        "title": "Python for Data Analysis & Scientific Computing",
        "author": "Wes McKinney",
        "category": "Data Science",
        "description": "Data wrangling, NumPy arrays, pandas dataframes, and visualization with Matplotlib and Seaborn.",
        "cover_image_url": "https://images.unsplash.com/photo-1526374965328-7f61d4dc18c5?w=500&auto=format&fit=crop&q=80",
        "file_path": "https://raw.githubusercontent.com/pdf-association/pdf-samples/master/general/sample.pdf",
        "file_size_mb": 9.4,
        "pages_count": 550,
        "is_book": True,
        "rating": 4.7,
        "download_count": 15200,
        "language": "en"
    }
]

@router.get("/", response_model=List[DocumentResponse])
def get_documents(
    search: Optional[str] = None,
    category: Optional[str] = None,
    is_book: Optional[bool] = None,
    db: Session = Depends(get_db),
    current_user: Optional[User] = Depends(get_current_user)
):
    query = db.query(Document)
    if search:
        query = query.filter(Document.title.ilike(f"%{search}%") | Document.author.ilike(f"%{search}%"))
    if category and category != "All":
        query = query.filter(Document.category == category)
    if is_book is not None:
        query = query.filter(Document.is_book == is_book)

    docs = query.all()
    
    # If database has no documents yet, seed sample library
    if not docs:
        for item in SAMPLE_LIBRARY:
            new_doc = Document(
                title=item["title"],
                author=item["author"],
                category=item["category"],
                description=item["description"],
                cover_image_url=item["cover_image_url"],
                file_path=item["file_path"],
                file_size_mb=item["file_size_mb"],
                pages_count=item["pages_count"],
                is_book=item["is_book"],
                rating=item["rating"],
                download_count=item["download_count"],
                language=item["language"]
            )
            db.add(new_doc)
        db.commit()
        docs = db.query(Document).all()

    result = []
    has_valid_user = current_user and hasattr(current_user, 'id')
    for d in docs:
        res = DocumentResponse.model_validate(d)
        if has_valid_user:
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
        author=doc_in.author,
        category=doc_in.category,
        description=doc_in.description,
        cover_image_url=doc_in.cover_image_url,
        file_path=doc_in.file_path,
        file_size_mb=doc_in.file_size_mb,
        pages_count=doc_in.pages_count,
        is_book=doc_in.is_book,
        is_public=doc_in.is_public,
        rating=doc_in.rating,
        language=doc_in.language,
        uploader_id=current_user.id if hasattr(current_user, 'id') else None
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
