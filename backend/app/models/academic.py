from sqlalchemy import (
    Boolean,
    Column,
    DateTime,
    ForeignKey,
    Index,
    Integer,
    Numeric,
    String,
    Text,
    UniqueConstraint,
)
from sqlalchemy.orm import relationship
from sqlalchemy.sql import func

from app.database.session import Base


class CourseCredit(Base):
    __tablename__ = "academic_course_credits"

    id = Column(Integer, primary_key=True, index=True)
    library_course_id = Column(
        Integer,
        ForeignKey("library_courses.id", ondelete="CASCADE"),
        nullable=True,
        index=True,
    )
    teacher_course_id = Column(
        Integer,
        ForeignKey("courses.id", ondelete="CASCADE"),
        nullable=True,
        index=True,
    )
    institution_id = Column(
        Integer,
        ForeignKey("institutions.id", ondelete="SET NULL"),
        nullable=True,
        index=True,
    )
    department_id = Column(
        Integer,
        ForeignKey("library_departments.id", ondelete="SET NULL"),
        nullable=True,
        index=True,
    )
    credit_hours = Column(Numeric(5, 2), nullable=False, default=3.00)
    ects_credits = Column(Numeric(5, 2), nullable=True)
    is_pass_fail = Column(Boolean, nullable=False, default=False)
    is_required = Column(Boolean, nullable=False, default=True)
    counts_toward_gpa = Column(Boolean, nullable=False, default=True)
    is_published = Column(Boolean, nullable=False, default=True)
    is_archived = Column(Boolean, nullable=False, default=False)
    notes = Column(Text, nullable=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), server_default=func.now(), onupdate=func.now())

    library_course = relationship("LibraryCourse")
    institution = relationship("Institution")
    department = relationship("Department")


class GradingScale(Base):
    __tablename__ = "academic_grading_scales"
    __table_args__ = (
        Index("ix_academic_grading_scale_inst_pub", "institution_id", "is_published", "is_archived"),
    )

    id = Column(Integer, primary_key=True, index=True)
    institution_id = Column(
        Integer,
        ForeignKey("institutions.id", ondelete="SET NULL"),
        nullable=True,
        index=True,
    )
    education_level_scope = Column(String(32), nullable=False, default="university")  # university, high_school, preparatory
    code = Column(String(64), nullable=False, unique=True, index=True)
    name = Column(String(180), nullable=False)
    academic_year_label = Column(String(64), nullable=False, default="*")
    max_grade_point = Column(Numeric(5, 2), nullable=False, default=4.00)
    passing_grade_point = Column(Numeric(5, 2), nullable=True)
    passing_percentage = Column(Numeric(6, 2), nullable=False, default=50.00)
    rounding_decimals = Column(Integer, nullable=False, default=2)
    rounding_mode = Column(String(24), nullable=False, default="HALF_UP")
    repeat_policy = Column(String(32), nullable=False, default="latest_counts")  # latest_counts, highest_counts, average_counts, all_count
    exclude_withdrawn = Column(Boolean, nullable=False, default=True)
    exclude_pass_fail_from_gpa = Column(Boolean, nullable=False, default=True)
    exclude_incomplete = Column(Boolean, nullable=False, default=True)
    standing_rules_json = Column(Text, nullable=True)  # Configured ONLY by institution/Admin; null when none configured
    description = Column(Text, nullable=True)
    effective_from = Column(DateTime(timezone=True), nullable=True)
    is_default = Column(Boolean, nullable=False, default=False)
    is_published = Column(Boolean, nullable=False, default=True)
    is_archived = Column(Boolean, nullable=False, default=False)
    created_by_id = Column(Integer, ForeignKey("users.id", ondelete="SET NULL"), nullable=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), server_default=func.now(), onupdate=func.now())

    institution = relationship("Institution")
    boundaries = relationship(
        "GradeBoundary",
        back_populates="grading_scale",
        cascade="all, delete-orphan",
        order_by="GradeBoundary.display_order",
    )


class GradeBoundary(Base):
    __tablename__ = "academic_grade_boundaries"
    __table_args__ = (
        UniqueConstraint("grading_scale_id", "letter_grade", name="uq_scale_letter_grade"),
    )

    id = Column(Integer, primary_key=True, index=True)
    grading_scale_id = Column(
        Integer,
        ForeignKey("academic_grading_scales.id", ondelete="CASCADE"),
        nullable=False,
        index=True,
    )
    letter_grade = Column(String(16), nullable=False)
    min_percentage = Column(Numeric(6, 2), nullable=True)
    max_percentage = Column(Numeric(6, 2), nullable=True)
    grade_point = Column(Numeric(5, 2), nullable=True)
    is_passing = Column(Boolean, nullable=False, default=True)
    counts_in_gpa = Column(Boolean, nullable=False, default=True)
    counts_earned_credits = Column(Boolean, nullable=False, default=True)
    grade_status = Column(String(32), nullable=False, default="completed")  # completed, pass_fail, withdrawn, incomplete
    description = Column(String(160), nullable=True)
    display_order = Column(Integer, nullable=False, default=1)

    grading_scale = relationship("GradingScale", back_populates="boundaries")


class AssessmentPolicy(Base):
    __tablename__ = "academic_assessment_policies"

    id = Column(Integer, primary_key=True, index=True)
    institution_id = Column(Integer, ForeignKey("institutions.id", ondelete="SET NULL"), nullable=True, index=True)
    education_level_id = Column(Integer, ForeignKey("library_education_levels.id", ondelete="SET NULL"), nullable=True, index=True)
    grade_id = Column(Integer, ForeignKey("library_grades.id", ondelete="SET NULL"), nullable=True, index=True)
    stream_id = Column(Integer, ForeignKey("library_streams.id", ondelete="SET NULL"), nullable=True, index=True)
    curriculum_version_id = Column(Integer, ForeignKey("curriculum_versions.id", ondelete="SET NULL"), nullable=True, index=True)
    code = Column(String(64), nullable=False, unique=True, index=True)
    name = Column(String(180), nullable=False)
    effective_academic_year = Column(String(64), nullable=False, default="*")
    assessment_types_json = Column(Text, nullable=True)
    default_weights_json = Column(Text, nullable=True)
    passing_percentage = Column(Numeric(6, 2), nullable=False, default=50.00)
    require_total_weight_100 = Column(Boolean, nullable=False, default=False)
    allow_extra_credit = Column(Boolean, nullable=False, default=False)
    rounding_decimals = Column(Integer, nullable=False, default=2)
    description = Column(Text, nullable=True)
    is_default = Column(Boolean, nullable=False, default=False)
    is_published = Column(Boolean, nullable=False, default=True)
    is_archived = Column(Boolean, nullable=False, default=False)
    created_by_id = Column(Integer, ForeignKey("users.id", ondelete="SET NULL"), nullable=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), server_default=func.now(), onupdate=func.now())


class StudentAcademicRecord(Base):
    __tablename__ = "academic_student_records"
    __table_args__ = (
        Index("ix_academic_student_records_owner_status", "user_id", "level_type", "status"),
    )

    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    level_type = Column(String(32), nullable=False, index=True)  # high_school, preparatory, university
    education_level_id = Column(Integer, ForeignKey("library_education_levels.id", ondelete="SET NULL"), nullable=True)
    grade_id = Column(Integer, ForeignKey("library_grades.id", ondelete="SET NULL"), nullable=True, index=True)
    stream_id = Column(Integer, ForeignKey("library_streams.id", ondelete="SET NULL"), nullable=True, index=True)
    institution_id = Column(Integer, ForeignKey("institutions.id", ondelete="SET NULL"), nullable=True, index=True)
    faculty_id = Column(Integer, ForeignKey("library_faculties.id", ondelete="SET NULL"), nullable=True)
    department_id = Column(Integer, ForeignKey("library_departments.id", ondelete="SET NULL"), nullable=True)
    academic_year_id = Column(Integer, ForeignKey("library_academic_years.id", ondelete="SET NULL"), nullable=True)
    semester_id = Column(Integer, ForeignKey("library_semesters.id", ondelete="SET NULL"), nullable=True)
    grading_scale_id = Column(Integer, ForeignKey("academic_grading_scales.id", ondelete="SET NULL"), nullable=True)
    assessment_policy_id = Column(Integer, ForeignKey("academic_assessment_policies.id", ondelete="SET NULL"), nullable=True)
    curriculum_version_id = Column(Integer, ForeignKey("curriculum_versions.id", ondelete="SET NULL"), nullable=True)
    title = Column(String(220), nullable=False)
    academic_year_label = Column(String(64), nullable=False, default="2025/2026")
    term_or_semester_label = Column(String(80), nullable=False, default="Semester I")
    status = Column(String(24), nullable=False, default="draft", index=True)  # draft, finalized, archived
    record_source = Column(String(32), nullable=False, default="student_personal")  # student_personal, teacher_official
    is_official = Column(Boolean, nullable=False, default=False)
    entered_by_id = Column(Integer, ForeignKey("users.id", ondelete="SET NULL"), nullable=True)
    notes = Column(Text, nullable=True)
    summary_json = Column(Text, nullable=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), server_default=func.now(), onupdate=func.now())
    archived_at = Column(DateTime(timezone=True), nullable=True)

    user = relationship("User", foreign_keys=[user_id])
    subject_results = relationship(
        "SubjectResult",
        back_populates="record",
        cascade="all, delete-orphan",
    )
    semester_results = relationship(
        "SemesterResult",
        back_populates="record",
        cascade="all, delete-orphan",
    )


class SubjectResult(Base):
    __tablename__ = "academic_subject_results"
    __table_args__ = (
        Index("ix_academic_subject_results_owner", "owner_user_id", "grade_id", "status"),
    )

    id = Column(Integer, primary_key=True, index=True)
    record_id = Column(Integer, ForeignKey("academic_student_records.id", ondelete="CASCADE"), nullable=False, index=True)
    owner_user_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    grade_id = Column(Integer, ForeignKey("library_grades.id", ondelete="SET NULL"), nullable=True, index=True)
    stream_id = Column(Integer, ForeignKey("library_streams.id", ondelete="SET NULL"), nullable=True, index=True)
    curriculum_subject_id = Column(Integer, ForeignKey("curriculum_subjects.id", ondelete="SET NULL"), nullable=True, index=True)
    library_subject_id = Column(Integer, ForeignKey("library_subjects.id", ondelete="SET NULL"), nullable=True)
    teacher_course_id = Column(Integer, ForeignKey("courses.id", ondelete="SET NULL"), nullable=True, index=True)
    assessment_policy_id = Column(Integer, ForeignKey("academic_assessment_policies.id", ondelete="SET NULL"), nullable=True)
    subject_name = Column(String(180), nullable=False)
    grade_level_label = Column(String(32), nullable=False)
    stream_label = Column(String(64), nullable=True)
    academic_year_label = Column(String(64), nullable=False, default="2025/2026")
    term_label = Column(String(80), nullable=False, default="Semester I")
    total_obtained_marks = Column(Numeric(10, 4), nullable=False, default=0)
    total_max_marks = Column(Numeric(10, 4), nullable=False, default=0)
    completed_weight = Column(Numeric(7, 4), nullable=False, default=0)
    remaining_weight = Column(Numeric(7, 4), nullable=False, default=100)
    weighted_percentage = Column(Numeric(7, 4), nullable=False, default=0)
    target_percentage = Column(Numeric(6, 2), nullable=True)
    required_average_remaining = Column(Numeric(8, 4), nullable=True)
    final_percentage = Column(Numeric(6, 2), nullable=True)
    is_final = Column(Boolean, nullable=False, default=False)
    is_passing = Column(Boolean, nullable=True)
    status = Column(String(24), nullable=False, default="draft")  # draft, finalized, archived
    record_source = Column(String(32), nullable=False, default="student_personal")
    notes = Column(Text, nullable=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), server_default=func.now(), onupdate=func.now())

    record = relationship("StudentAcademicRecord", back_populates="subject_results")
    assessments = relationship(
        "Assessment",
        back_populates="subject_result",
        cascade="all, delete-orphan",
        order_by="Assessment.display_order",
    )


class Assessment(Base):
    __tablename__ = "academic_assessments"

    id = Column(Integer, primary_key=True, index=True)
    subject_result_id = Column(Integer, ForeignKey("academic_subject_results.id", ondelete="CASCADE"), nullable=False, index=True)
    teacher_course_id = Column(Integer, ForeignKey("courses.id", ondelete="SET NULL"), nullable=True, index=True)
    curriculum_subject_id = Column(Integer, ForeignKey("curriculum_subjects.id", ondelete="SET NULL"), nullable=True)
    assessment_name = Column(String(180), nullable=False)
    assessment_type = Column(String(48), nullable=False, default="test")  # assignment, quiz, test, practical, midterm, final_exam, custom
    max_marks = Column(Numeric(10, 4), nullable=False, default=100)
    weight = Column(Numeric(7, 4), nullable=False, default=0)
    is_completed = Column(Boolean, nullable=False, default=True)
    is_official = Column(Boolean, nullable=False, default=False)
    due_date = Column(DateTime(timezone=True), nullable=True)
    display_order = Column(Integer, nullable=False, default=1)
    notes = Column(Text, nullable=True)
    created_by_id = Column(Integer, ForeignKey("users.id", ondelete="SET NULL"), nullable=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), server_default=func.now(), onupdate=func.now())

    subject_result = relationship("SubjectResult", back_populates="assessments")
    scores = relationship("AssessmentScore", back_populates="assessment", cascade="all, delete-orphan")


class AssessmentScore(Base):
    __tablename__ = "academic_assessment_scores"

    id = Column(Integer, primary_key=True, index=True)
    assessment_id = Column(Integer, ForeignKey("academic_assessments.id", ondelete="CASCADE"), nullable=False, index=True)
    student_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    obtained_marks = Column(Numeric(10, 4), nullable=True)
    weighted_contribution = Column(Numeric(8, 4), nullable=True)
    graded_by_id = Column(Integer, ForeignKey("users.id", ondelete="SET NULL"), nullable=True)
    score_source = Column(String(32), nullable=False, default="student_personal")  # student_personal, teacher_official
    notes = Column(Text, nullable=True)
    recorded_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), server_default=func.now(), onupdate=func.now())

    assessment = relationship("Assessment", back_populates="scores")


class SemesterResult(Base):
    __tablename__ = "academic_semester_results"
    __table_args__ = (
        Index("ix_academic_semester_results_student", "student_id", "academic_year_label", "status"),
    )

    id = Column(Integer, primary_key=True, index=True)
    record_id = Column(Integer, ForeignKey("academic_student_records.id", ondelete="CASCADE"), nullable=False, index=True)
    student_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    legacy_academic_semester_id = Column(Integer, ForeignKey("academic_semesters.id", ondelete="SET NULL"), nullable=True, index=True)
    institution_id = Column(Integer, ForeignKey("institutions.id", ondelete="SET NULL"), nullable=True, index=True)
    faculty_id = Column(Integer, ForeignKey("library_faculties.id", ondelete="SET NULL"), nullable=True)
    department_id = Column(Integer, ForeignKey("library_departments.id", ondelete="SET NULL"), nullable=True)
    academic_year_id = Column(Integer, ForeignKey("library_academic_years.id", ondelete="SET NULL"), nullable=True)
    semester_id = Column(Integer, ForeignKey("library_semesters.id", ondelete="SET NULL"), nullable=True)
    grading_scale_id = Column(Integer, ForeignKey("academic_grading_scales.id", ondelete="SET NULL"), nullable=True)
    semester_name = Column(String(120), nullable=False)
    academic_year_label = Column(String(64), nullable=False)
    semester_number = Column(Integer, nullable=False, default=1)
    attempted_credits = Column(Numeric(8, 2), nullable=False, default=0)
    gpa_credits = Column(Numeric(8, 2), nullable=False, default=0)
    earned_credits = Column(Numeric(8, 2), nullable=False, default=0)
    total_grade_points = Column(Numeric(10, 4), nullable=False, default=0)
    semester_gpa = Column(Numeric(6, 4), nullable=False, default=0)
    cumulative_gpa_snapshot = Column(Numeric(6, 4), nullable=True)
    previous_gpa_snapshot = Column(Numeric(6, 4), nullable=True)
    academic_standing = Column(String(120), nullable=True)
    status = Column(String(24), nullable=False, default="finalized")  # draft, finalized, archived
    record_source = Column(String(32), nullable=False, default="student_personal")
    notes = Column(Text, nullable=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), server_default=func.now(), onupdate=func.now())

    record = relationship("StudentAcademicRecord", back_populates="semester_results")
    course_results = relationship(
        "CourseResult",
        back_populates="semester_result",
        cascade="all, delete-orphan",
        order_by="CourseResult.id",
    )


class CourseResult(Base):
    __tablename__ = "academic_course_results"

    id = Column(Integer, primary_key=True, index=True)
    semester_result_id = Column(Integer, ForeignKey("academic_semester_results.id", ondelete="CASCADE"), nullable=False, index=True)
    library_course_id = Column(Integer, ForeignKey("library_courses.id", ondelete="SET NULL"), nullable=True, index=True)
    teacher_course_id = Column(Integer, ForeignKey("courses.id", ondelete="SET NULL"), nullable=True, index=True)
    course_code = Column(String(64), nullable=False)
    course_title = Column(String(220), nullable=False)
    credit_hours = Column(Numeric(6, 2), nullable=False)
    numeric_score = Column(Numeric(6, 2), nullable=True)
    letter_grade = Column(String(16), nullable=False)
    grade_point = Column(Numeric(5, 2), nullable=True)
    grade_status = Column(String(32), nullable=False, default="completed")  # completed, repeated, withdrawn, pass_fail_pass, pass_fail_fail, incomplete
    counts_in_gpa = Column(Boolean, nullable=False, default=True)
    counts_earned_credits = Column(Boolean, nullable=False, default=True)
    is_repeat = Column(Boolean, nullable=False, default=False)
    is_planned = Column(Boolean, nullable=False, default=False)
    record_source = Column(String(32), nullable=False, default="student_personal")
    graded_by_id = Column(Integer, ForeignKey("users.id", ondelete="SET NULL"), nullable=True)
    notes = Column(Text, nullable=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), server_default=func.now(), onupdate=func.now())

    semester_result = relationship("SemesterResult", back_populates="course_results")


class AcademicTarget(Base):
    __tablename__ = "academic_targets"
    __table_args__ = (
        Index("ix_academic_targets_user_scope", "user_id", "target_scope", "is_archived"),
    )

    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    target_scope = Column(String(24), nullable=False)  # subject, gpa
    education_level_slug = Column(String(32), nullable=False)  # high_school, preparatory, university
    grade_id = Column(Integer, ForeignKey("library_grades.id", ondelete="SET NULL"), nullable=True)
    stream_id = Column(Integer, ForeignKey("library_streams.id", ondelete="SET NULL"), nullable=True)
    curriculum_subject_id = Column(Integer, ForeignKey("curriculum_subjects.id", ondelete="SET NULL"), nullable=True)
    institution_id = Column(Integer, ForeignKey("institutions.id", ondelete="SET NULL"), nullable=True)
    grading_scale_id = Column(Integer, ForeignKey("academic_grading_scales.id", ondelete="SET NULL"), nullable=True)
    title = Column(String(200), nullable=False)
    academic_year_label = Column(String(64), nullable=False, default="2025/2026")
    term_label = Column(String(80), nullable=False, default="Semester I")
    current_value = Column(Numeric(8, 4), nullable=False)
    target_value = Column(Numeric(8, 4), nullable=False)
    completed_weight_or_credits = Column(Numeric(8, 2), nullable=False)
    remaining_weight_or_credits = Column(Numeric(8, 2), nullable=False)
    required_future_average = Column(Numeric(8, 4), nullable=True)
    max_possible_value = Column(Numeric(8, 4), nullable=False)
    feasibility_status = Column(String(32), nullable=False)  # achieved, achievable, unachievable, invalid
    status_message = Column(Text, nullable=False)
    details_json = Column(Text, nullable=True)
    is_archived = Column(Boolean, nullable=False, default=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), server_default=func.now(), onupdate=func.now())


class CalculationHistory(Base):
    __tablename__ = "academic_calculation_history"
    __table_args__ = (
        Index("ix_academic_calc_history_user_created", "user_id", "created_at"),
    )

    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    calc_type = Column(String(32), nullable=False)  # school_subject, subject_target, university_gpa, gpa_target
    level_slug = Column(String(32), nullable=False)
    reference_type = Column(String(48), nullable=True)
    reference_id = Column(Integer, nullable=True)
    title = Column(String(220), nullable=False)
    summary_text = Column(String(500), nullable=False)
    input_json = Column(Text, nullable=True)
    output_json = Column(Text, nullable=True)
    is_archived = Column(Boolean, nullable=False, default=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())


class AcademicSemester(Base):
    __tablename__ = "academic_semesters"

    id = Column(Integer, primary_key=True, index=True)
    student_id = Column(Integer, ForeignKey("users.id"), nullable=False, index=True)
    semester_name = Column(String, nullable=False)
    academic_year = Column(String, nullable=False)
    gpa = Column(Numeric(6, 4), default=0.0)           # original column name
    total_credits = Column(Numeric(8, 2), default=0.0)
    institution_id = Column(Integer, ForeignKey("institutions.id", ondelete="SET NULL"), nullable=True)
    faculty_id = Column(Integer, ForeignKey("library_faculties.id", ondelete="SET NULL"), nullable=True)
    department_id = Column(Integer, ForeignKey("library_departments.id", ondelete="SET NULL"), nullable=True)
    academic_year_id = Column(Integer, ForeignKey("library_academic_years.id", ondelete="SET NULL"), nullable=True)
    semester_id = Column(Integer, ForeignKey("library_semesters.id", ondelete="SET NULL"), nullable=True)
    grading_scale_id = Column(Integer, ForeignKey("academic_grading_scales.id", ondelete="SET NULL"), nullable=True)
    student_record_id = Column(Integer, ForeignKey("academic_student_records.id", ondelete="SET NULL"), nullable=True)
    status = Column(String(24), nullable=False, default="finalized")
    is_official = Column(Boolean, nullable=False, default=False)
    archived_at = Column(DateTime(timezone=True), nullable=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), server_default=func.now(), onupdate=func.now())

    student = relationship("User", backref="academic_semesters")
    course_grades = relationship("AcademicCourseGrade", back_populates="semester", cascade="all, delete-orphan")


class AcademicCourseGrade(Base):
    __tablename__ = "academic_course_grades"

    id = Column(Integer, primary_key=True, index=True)
    semester_id = Column(Integer, ForeignKey("academic_semesters.id"), nullable=False, index=True)
    library_course_id = Column(Integer, ForeignKey("library_courses.id", ondelete="SET NULL"), nullable=True)
    course_code = Column(String, nullable=False)
    course_name = Column(String, nullable=False)
    credit_hours = Column(Numeric(6, 2), nullable=False)
    numeric_score = Column(Numeric(6, 2), nullable=True)
    letter_grade = Column(String, nullable=False)
    grade_point = Column(Numeric(5, 2), nullable=True)
    grade_status = Column(String(32), nullable=False, default="completed")
    counts_in_gpa = Column(Boolean, nullable=False, default=True)
    is_repeat = Column(Boolean, nullable=False, default=False)

    semester = relationship("AcademicSemester", back_populates="course_grades")
