from sqlalchemy import Boolean, Column, DateTime, ForeignKey, Integer, String, Text
from sqlalchemy.orm import relationship
from sqlalchemy.sql import func

from app.database.session import Base


class TeacherProfile(Base):
    __tablename__ = "teacher_profiles"

    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), unique=True, nullable=False, index=True)
    professional_title = Column(String(160), nullable=True)
    bio = Column(Text, nullable=True)
    institution = Column(String(200), nullable=True)
    department = Column(String(200), nullable=True)
    teaching_subjects_json = Column(Text, default="[]", nullable=False)
    experience_years = Column(Integer, default=0, nullable=False)
    qualifications = Column(Text, nullable=True)
    languages_json = Column(Text, default='["English"]', nullable=False)
    public_cv_document_id = Column(Integer, nullable=True)
    is_public_profile_enabled = Column(Boolean, default=True, nullable=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), server_default=func.now(), onupdate=func.now())

    user = relationship("User", foreign_keys=[user_id])


class TeacherVerification(Base):
    __tablename__ = "teacher_verifications"

    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    status = Column(String(24), default="PENDING", nullable=False, index=True)  # PENDING, APPROVED, REJECTED
    submission_count = Column(Integer, default=1, nullable=False)
    submitted_at = Column(DateTime(timezone=True), server_default=func.now(), index=True)
    reviewed_at = Column(DateTime(timezone=True), nullable=True)
    reviewer_id = Column(Integer, ForeignKey("users.id", ondelete="SET NULL"), nullable=True, index=True)
    rejection_reason = Column(Text, nullable=True)
    admin_notes = Column(Text, nullable=True)
    snapshot_json = Column(Text, nullable=True)

    user = relationship("User", foreign_keys=[user_id])
    reviewer = relationship("User", foreign_keys=[reviewer_id])
    documents = relationship("TeacherDocument", back_populates="verification")


class TeacherDocument(Base):
    __tablename__ = "teacher_documents"

    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    verification_id = Column(Integer, ForeignKey("teacher_verifications.id", ondelete="SET NULL"), nullable=True, index=True)
    doc_type = Column(String(32), default="cv", nullable=False, index=True)  # cv, qualification, id_card, public_cv
    original_filename = Column(String(255), nullable=False)
    stored_filename = Column(String(255), nullable=False)
    mime_type = Column(String(128), nullable=False)
    file_size = Column(Integer, default=0, nullable=False)
    storage_location = Column(String(500), nullable=False)
    is_public = Column(Boolean, default=False, nullable=False)
    deleted_at = Column(DateTime(timezone=True), nullable=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    user = relationship("User", foreign_keys=[user_id])
    verification = relationship("TeacherVerification", back_populates="documents")
