from sqlalchemy import Column, Integer, String, Text, Boolean, DateTime, ForeignKey, Float
from sqlalchemy.orm import relationship
from sqlalchemy.sql import func
from app.database.session import Base

class Document(Base):
    __tablename__ = "documents"

    id = Column(Integer, primary_key=True, index=True)
    title = Column(String, nullable=False)
    category = Column(String, default="General")
    file_path = Column(String, nullable=False)
    file_size_mb = Column(Float, default=1.0)
    pages_count = Column(Integer, default=1)
    uploader_id = Column(Integer, ForeignKey("users.id"), nullable=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    reading_records = relationship("DocumentReadingProgress", back_populates="document", cascade="all, delete-orphan")
    bookmarks = relationship("DocumentBookmark", back_populates="document", cascade="all, delete-orphan")

class DocumentReadingProgress(Base):
    __tablename__ = "document_reading_progress"

    id = Column(Integer, primary_key=True, index=True)
    student_id = Column(Integer, ForeignKey("users.id"), nullable=False)
    document_id = Column(Integer, ForeignKey("documents.id"), nullable=False)
    current_page = Column(Integer, default=1)
    total_pages = Column(Integer, default=1)
    is_completed = Column(Boolean, default=False)
    last_read_at = Column(DateTime(timezone=True), server_default=func.now(), onupdate=func.now())

    document = relationship("Document", back_populates="reading_records")

class DocumentBookmark(Base):
    __tablename__ = "document_bookmarks"

    id = Column(Integer, primary_key=True, index=True)
    student_id = Column(Integer, ForeignKey("users.id"), nullable=False)
    document_id = Column(Integer, ForeignKey("documents.id"), nullable=False)
    page_number = Column(Integer, nullable=False)
    note = Column(Text, nullable=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    document = relationship("Document", back_populates="bookmarks")
