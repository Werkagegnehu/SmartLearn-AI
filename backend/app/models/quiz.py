from sqlalchemy import Boolean, Column, DateTime, Float, ForeignKey, Integer, String, Text
from sqlalchemy.orm import relationship
from sqlalchemy.sql import func

from app.database.session import Base


class Quiz(Base):
    __tablename__ = "quizzes"

    id = Column(Integer, primary_key=True, index=True)
    course_id = Column(Integer, ForeignKey("courses.id"), nullable=True, index=True)
    curriculum_subject_id = Column(Integer, ForeignKey("curriculum_subjects.id", ondelete="SET NULL", use_alter=True, name="fk_qz_curr_subj"), nullable=True, index=True)
    curriculum_unit_id = Column(Integer, ForeignKey("curriculum_units.id", ondelete="SET NULL", use_alter=True, name="fk_qz_curr_unit"), nullable=True, index=True)
    curriculum_lesson_id = Column(Integer, ForeignKey("curriculum_lessons.id", ondelete="SET NULL", use_alter=True, name="fk_qz_curr_lesson"), nullable=True, index=True)
    created_by_teacher_id = Column(Integer, ForeignKey("users.id", ondelete="SET NULL"), nullable=True, index=True)
    title = Column(String, nullable=False)
    instructions = Column(Text, nullable=True)
    topic = Column(String(200), nullable=True)
    grade_level = Column(String(64), nullable=True)
    difficulty = Column(String(24), default="medium", nullable=False)
    language = Column(String(16), default="en", nullable=False)
    source_reference = Column(Text, nullable=True)
    source_resource_id = Column(Integer, nullable=True)
    status = Column(String(24), default="draft", nullable=False, index=True)  # draft, approved, published, archived
    is_ai_generated = Column(Boolean, default=False, nullable=False)
    version_number = Column(Integer, default=1, nullable=False)
    time_limit_minutes = Column(Integer, default=15)
    pass_percentage = Column(Float, default=70.0)
    max_attempts = Column(Integer, default=1, nullable=False)
    scheduled_start_at = Column(DateTime(timezone=True), nullable=True)
    due_at = Column(DateTime(timezone=True), nullable=True)
    show_answers_after_submit = Column(Boolean, default=True, nullable=False)
    is_published = Column(Boolean, default=False)
    approved_at = Column(DateTime(timezone=True), nullable=True)
    approved_by_id = Column(Integer, ForeignKey("users.id", ondelete="SET NULL"), nullable=True)
    deleted_at = Column(DateTime(timezone=True), nullable=True, index=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), server_default=func.now(), onupdate=func.now())

    course = relationship("Course", foreign_keys=[course_id])
    creator = relationship("User", foreign_keys=[created_by_teacher_id])
    questions = relationship("QuizQuestion", back_populates="quiz", cascade="all, delete-orphan", order_by="QuizQuestion.order")
    assignments = relationship("QuizAssignment", back_populates="quiz", cascade="all, delete-orphan")
    versions = relationship("QuizVersion", back_populates="quiz", cascade="all, delete-orphan", order_by="QuizVersion.version_number.desc()")
    attempts = relationship("QuizAttempt", back_populates="quiz", cascade="all, delete-orphan")


class QuizQuestion(Base):
    __tablename__ = "quiz_questions"

    id = Column(Integer, primary_key=True, index=True)
    quiz_id = Column(Integer, ForeignKey("quizzes.id"), nullable=False, index=True)
    question_text = Column(Text, nullable=False)
    question_type = Column(String, default="single_choice")  # single_choice, multiple_choice, true_false, short_answer
    marks = Column(Float, default=1.0)
    explanation = Column(Text, nullable=True)
    correct_answer_text = Column(Text, nullable=True)
    source_reference = Column(String(255), nullable=True)
    is_ai_generated = Column(Boolean, default=False, nullable=False)
    order = Column(Integer, default=1)

    quiz = relationship("Quiz", back_populates="questions")
    options = relationship("QuizOption", back_populates="question", cascade="all, delete-orphan")


class QuizOption(Base):
    __tablename__ = "quiz_options"

    id = Column(Integer, primary_key=True, index=True)
    question_id = Column(Integer, ForeignKey("quiz_questions.id"), nullable=False, index=True)
    option_text = Column(Text, nullable=False)
    is_correct = Column(Boolean, default=False)

    question = relationship("QuizQuestion", back_populates="options")


class QuizAssignment(Base):
    __tablename__ = "quiz_assignments"

    id = Column(Integer, primary_key=True, index=True)
    quiz_id = Column(Integer, ForeignKey("quizzes.id", ondelete="CASCADE"), nullable=False, index=True)
    course_id = Column(Integer, ForeignKey("courses.id", ondelete="SET NULL"), nullable=True, index=True)
    group_id = Column(Integer, ForeignKey("study_groups.id", ondelete="SET NULL"), nullable=True, index=True)
    assigned_by_id = Column(Integer, ForeignKey("users.id"), nullable=False)
    scheduled_at = Column(DateTime(timezone=True), nullable=True)
    due_at = Column(DateTime(timezone=True), nullable=True)
    max_attempts = Column(Integer, default=1, nullable=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    quiz = relationship("Quiz", back_populates="assignments")
    course = relationship("Course", foreign_keys=[course_id])
    group = relationship("StudyGroup", foreign_keys=[group_id])
    assigned_by = relationship("User", foreign_keys=[assigned_by_id])


class QuizVersion(Base):
    __tablename__ = "quiz_versions"

    id = Column(Integer, primary_key=True, index=True)
    quiz_id = Column(Integer, ForeignKey("quizzes.id", ondelete="CASCADE"), nullable=False, index=True)
    version_number = Column(Integer, nullable=False)
    edited_by_id = Column(Integer, ForeignKey("users.id", ondelete="SET NULL"), nullable=True)
    change_summary = Column(String(255), nullable=True)
    snapshot_json = Column(Text, nullable=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    quiz = relationship("Quiz", back_populates="versions")
    editor = relationship("User", foreign_keys=[edited_by_id])


class QuizAttempt(Base):
    __tablename__ = "quiz_attempts"

    id = Column(Integer, primary_key=True, index=True)
    student_id = Column(Integer, ForeignKey("users.id"), nullable=False, index=True)
    quiz_id = Column(Integer, ForeignKey("quizzes.id"), nullable=False, index=True)
    status = Column(String(24), default="submitted", nullable=False, index=True)  # in_progress, submitted, needs_review, graded
    started_at = Column(DateTime(timezone=True), server_default=func.now())
    submitted_at = Column(DateTime(timezone=True), nullable=True)
    score = Column(Float, default=0.0)
    max_score = Column(Float, default=0.0)
    percentage = Column(Float, default=0.0)
    is_passed = Column(Boolean, default=False)
    graded_by_id = Column(Integer, ForeignKey("users.id", ondelete="SET NULL"), nullable=True)
    graded_at = Column(DateTime(timezone=True), nullable=True)
    teacher_feedback = Column(Text, nullable=True)

    quiz = relationship("Quiz", back_populates="attempts")
    student = relationship("User", foreign_keys=[student_id])
    answers = relationship("QuizAnswer", back_populates="attempt", cascade="all, delete-orphan")


class QuizAnswer(Base):
    __tablename__ = "quiz_answers"

    id = Column(Integer, primary_key=True, index=True)
    attempt_id = Column(Integer, ForeignKey("quiz_attempts.id"), nullable=False, index=True)
    question_id = Column(Integer, ForeignKey("quiz_questions.id"), nullable=False, index=True)
    selected_option_id = Column(Integer, ForeignKey("quiz_options.id"), nullable=True)
    text_answer = Column(Text, nullable=True)
    marks_obtained = Column(Float, default=0.0)
    is_correct = Column(Boolean, nullable=True)
    needs_manual_review = Column(Boolean, default=False, nullable=False)
    teacher_comment = Column(Text, nullable=True)

    attempt = relationship("QuizAttempt", back_populates="answers")
    question = relationship("QuizQuestion", foreign_keys=[question_id])
