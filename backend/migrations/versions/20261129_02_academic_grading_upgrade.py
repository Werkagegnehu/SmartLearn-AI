"""Ethiopian Curriculum Grading, Assessment Policies, Academic Records & University GPA Upgrade.

Revision ID: 20261129_02
Revises: 20261129_01
Create Date: 2026-11-29 11:15:00
"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa
from sqlalchemy import inspect, text

revision: str = "20261129_02"
down_revision: Union[str, Sequence[str], None] = "20261129_01"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def _ensure_column(table: str, col: sa.Column) -> None:
    bind = op.get_bind()
    insp = inspect(bind)
    if table not in insp.get_table_names():
        return
    cols = {c["name"] for c in insp.get_columns(table)}
    if col.name not in cols:
        op.add_column(table, col)


def _ensure_index(table: str, index_name: str, columns: list[str], unique: bool = False) -> None:
    bind = op.get_bind()
    insp = inspect(bind)
    if table not in insp.get_table_names():
        return
    idxs = {i["name"] for i in insp.get_indexes(table)}
    if index_name not in idxs:
        op.create_index(index_name, table, columns, unique=unique)


def upgrade() -> None:
    bind = op.get_bind()
    insp = inspect(bind)
    tables = set(insp.get_table_names())
    dialect = bind.dialect.name
    now_default = sa.text("CURRENT_TIMESTAMP")
    true_default = sa.text("true") if dialect != "sqlite" else sa.text("1")
    false_default = sa.text("false") if dialect != "sqlite" else sa.text("0")

    if "academic_grading_scales" not in tables:
        op.create_table(
            "academic_grading_scales",
            sa.Column("id", sa.Integer(), primary_key=True),
            sa.Column("institution_id", sa.Integer(), sa.ForeignKey("institutions.id", ondelete="SET NULL"), nullable=True),
            sa.Column("education_level_scope", sa.String(32), nullable=False, server_default="university"),
            sa.Column("code", sa.String(64), nullable=False, unique=True),
            sa.Column("name", sa.String(180), nullable=False),
            sa.Column("academic_year_label", sa.String(64), nullable=False, server_default="*"),
            sa.Column("max_grade_point", sa.Numeric(5, 2), nullable=False, server_default="4.00"),
            sa.Column("passing_grade_point", sa.Numeric(5, 2), nullable=True),
            sa.Column("passing_percentage", sa.Numeric(6, 2), nullable=False, server_default="50.00"),
            sa.Column("rounding_decimals", sa.Integer(), nullable=False, server_default="2"),
            sa.Column("rounding_mode", sa.String(24), nullable=False, server_default="HALF_UP"),
            sa.Column("repeat_policy", sa.String(32), nullable=False, server_default="latest_counts"),
            sa.Column("exclude_withdrawn", sa.Boolean(), nullable=False, server_default=true_default),
            sa.Column("exclude_pass_fail_from_gpa", sa.Boolean(), nullable=False, server_default=true_default),
            sa.Column("exclude_incomplete", sa.Boolean(), nullable=False, server_default=true_default),
            sa.Column("standing_rules_json", sa.Text(), nullable=True),
            sa.Column("description", sa.Text(), nullable=True),
            sa.Column("effective_from", sa.DateTime(timezone=True), nullable=True),
            sa.Column("is_default", sa.Boolean(), nullable=False, server_default=false_default),
            sa.Column("is_published", sa.Boolean(), nullable=False, server_default=true_default),
            sa.Column("is_archived", sa.Boolean(), nullable=False, server_default=false_default),
            sa.Column("created_by_id", sa.Integer(), sa.ForeignKey("users.id", ondelete="SET NULL"), nullable=True),
            sa.Column("created_at", sa.DateTime(timezone=True), server_default=now_default),
            sa.Column("updated_at", sa.DateTime(timezone=True), server_default=now_default),
        )
        _ensure_index("academic_grading_scales", "ix_academic_grading_scale_inst_pub", ["institution_id", "is_published", "is_archived"])

    if "academic_grade_boundaries" not in tables:
        op.create_table(
            "academic_grade_boundaries",
            sa.Column("id", sa.Integer(), primary_key=True),
            sa.Column("grading_scale_id", sa.Integer(), sa.ForeignKey("academic_grading_scales.id", ondelete="CASCADE"), nullable=False),
            sa.Column("letter_grade", sa.String(16), nullable=False),
            sa.Column("min_percentage", sa.Numeric(6, 2), nullable=True),
            sa.Column("max_percentage", sa.Numeric(6, 2), nullable=True),
            sa.Column("grade_point", sa.Numeric(5, 2), nullable=True),
            sa.Column("is_passing", sa.Boolean(), nullable=False, server_default=true_default),
            sa.Column("counts_in_gpa", sa.Boolean(), nullable=False, server_default=true_default),
            sa.Column("counts_earned_credits", sa.Boolean(), nullable=False, server_default=true_default),
            sa.Column("grade_status", sa.String(32), nullable=False, server_default="completed"),
            sa.Column("description", sa.String(160), nullable=True),
            sa.Column("display_order", sa.Integer(), nullable=False, server_default="1"),
            sa.UniqueConstraint("grading_scale_id", "letter_grade", name="uq_scale_letter_grade"),
        )
        _ensure_index("academic_grade_boundaries", "ix_academic_grade_boundaries_scale", ["grading_scale_id"])

    if "academic_assessment_policies" not in tables:
        op.create_table(
            "academic_assessment_policies",
            sa.Column("id", sa.Integer(), primary_key=True),
            sa.Column("institution_id", sa.Integer(), sa.ForeignKey("institutions.id", ondelete="SET NULL"), nullable=True),
            sa.Column("education_level_id", sa.Integer(), sa.ForeignKey("library_education_levels.id", ondelete="SET NULL"), nullable=True),
            sa.Column("grade_id", sa.Integer(), sa.ForeignKey("library_grades.id", ondelete="SET NULL"), nullable=True),
            sa.Column("stream_id", sa.Integer(), sa.ForeignKey("library_streams.id", ondelete="SET NULL"), nullable=True),
            sa.Column("curriculum_version_id", sa.Integer(), sa.ForeignKey("curriculum_versions.id", ondelete="SET NULL"), nullable=True),
            sa.Column("code", sa.String(64), nullable=False, unique=True),
            sa.Column("name", sa.String(180), nullable=False),
            sa.Column("effective_academic_year", sa.String(64), nullable=False, server_default="*"),
            sa.Column("assessment_types_json", sa.Text(), nullable=True),
            sa.Column("default_weights_json", sa.Text(), nullable=True),
            sa.Column("passing_percentage", sa.Numeric(6, 2), nullable=False, server_default="50.00"),
            sa.Column("require_total_weight_100", sa.Boolean(), nullable=False, server_default=false_default),
            sa.Column("allow_extra_credit", sa.Boolean(), nullable=False, server_default=false_default),
            sa.Column("rounding_decimals", sa.Integer(), nullable=False, server_default="2"),
            sa.Column("description", sa.Text(), nullable=True),
            sa.Column("is_default", sa.Boolean(), nullable=False, server_default=false_default),
            sa.Column("is_published", sa.Boolean(), nullable=False, server_default=true_default),
            sa.Column("is_archived", sa.Boolean(), nullable=False, server_default=false_default),
            sa.Column("created_by_id", sa.Integer(), sa.ForeignKey("users.id", ondelete="SET NULL"), nullable=True),
            sa.Column("created_at", sa.DateTime(timezone=True), server_default=now_default),
            sa.Column("updated_at", sa.DateTime(timezone=True), server_default=now_default),
        )

    if "academic_course_credits" not in tables:
        op.create_table(
            "academic_course_credits",
            sa.Column("id", sa.Integer(), primary_key=True),
            sa.Column("library_course_id", sa.Integer(), sa.ForeignKey("library_courses.id", ondelete="CASCADE"), nullable=True),
            sa.Column("teacher_course_id", sa.Integer(), sa.ForeignKey("courses.id", ondelete="CASCADE"), nullable=True),
            sa.Column("institution_id", sa.Integer(), sa.ForeignKey("institutions.id", ondelete="SET NULL"), nullable=True),
            sa.Column("department_id", sa.Integer(), sa.ForeignKey("library_departments.id", ondelete="SET NULL"), nullable=True),
            sa.Column("credit_hours", sa.Numeric(5, 2), nullable=False, server_default="3.00"),
            sa.Column("ects_credits", sa.Numeric(5, 2), nullable=True),
            sa.Column("is_pass_fail", sa.Boolean(), nullable=False, server_default=false_default),
            sa.Column("is_required", sa.Boolean(), nullable=False, server_default=true_default),
            sa.Column("counts_toward_gpa", sa.Boolean(), nullable=False, server_default=true_default),
            sa.Column("is_published", sa.Boolean(), nullable=False, server_default=true_default),
            sa.Column("is_archived", sa.Boolean(), nullable=False, server_default=false_default),
            sa.Column("notes", sa.Text(), nullable=True),
            sa.Column("created_at", sa.DateTime(timezone=True), server_default=now_default),
            sa.Column("updated_at", sa.DateTime(timezone=True), server_default=now_default),
        )

    if "academic_student_records" not in tables:
        op.create_table(
            "academic_student_records",
            sa.Column("id", sa.Integer(), primary_key=True),
            sa.Column("user_id", sa.Integer(), sa.ForeignKey("users.id", ondelete="CASCADE"), nullable=False),
            sa.Column("level_type", sa.String(32), nullable=False),
            sa.Column("education_level_id", sa.Integer(), sa.ForeignKey("library_education_levels.id", ondelete="SET NULL"), nullable=True),
            sa.Column("grade_id", sa.Integer(), sa.ForeignKey("library_grades.id", ondelete="SET NULL"), nullable=True),
            sa.Column("stream_id", sa.Integer(), sa.ForeignKey("library_streams.id", ondelete="SET NULL"), nullable=True),
            sa.Column("institution_id", sa.Integer(), sa.ForeignKey("institutions.id", ondelete="SET NULL"), nullable=True),
            sa.Column("faculty_id", sa.Integer(), sa.ForeignKey("library_faculties.id", ondelete="SET NULL"), nullable=True),
            sa.Column("department_id", sa.Integer(), sa.ForeignKey("library_departments.id", ondelete="SET NULL"), nullable=True),
            sa.Column("academic_year_id", sa.Integer(), sa.ForeignKey("library_academic_years.id", ondelete="SET NULL"), nullable=True),
            sa.Column("semester_id", sa.Integer(), sa.ForeignKey("library_semesters.id", ondelete="SET NULL"), nullable=True),
            sa.Column("grading_scale_id", sa.Integer(), sa.ForeignKey("academic_grading_scales.id", ondelete="SET NULL"), nullable=True),
            sa.Column("assessment_policy_id", sa.Integer(), sa.ForeignKey("academic_assessment_policies.id", ondelete="SET NULL"), nullable=True),
            sa.Column("curriculum_version_id", sa.Integer(), sa.ForeignKey("curriculum_versions.id", ondelete="SET NULL"), nullable=True),
            sa.Column("title", sa.String(220), nullable=False),
            sa.Column("academic_year_label", sa.String(64), nullable=False, server_default="2025/2026"),
            sa.Column("term_or_semester_label", sa.String(80), nullable=False, server_default="Semester I"),
            sa.Column("status", sa.String(24), nullable=False, server_default="draft"),
            sa.Column("record_source", sa.String(32), nullable=False, server_default="student_personal"),
            sa.Column("is_official", sa.Boolean(), nullable=False, server_default=false_default),
            sa.Column("entered_by_id", sa.Integer(), sa.ForeignKey("users.id", ondelete="SET NULL"), nullable=True),
            sa.Column("notes", sa.Text(), nullable=True),
            sa.Column("summary_json", sa.Text(), nullable=True),
            sa.Column("created_at", sa.DateTime(timezone=True), server_default=now_default),
            sa.Column("updated_at", sa.DateTime(timezone=True), server_default=now_default),
            sa.Column("archived_at", sa.DateTime(timezone=True), nullable=True),
        )
        _ensure_index("academic_student_records", "ix_academic_student_records_owner_status", ["user_id", "level_type", "status"])

    if "academic_subject_results" not in tables:
        op.create_table(
            "academic_subject_results",
            sa.Column("id", sa.Integer(), primary_key=True),
            sa.Column("record_id", sa.Integer(), sa.ForeignKey("academic_student_records.id", ondelete="CASCADE"), nullable=False),
            sa.Column("owner_user_id", sa.Integer(), sa.ForeignKey("users.id", ondelete="CASCADE"), nullable=False),
            sa.Column("grade_id", sa.Integer(), sa.ForeignKey("library_grades.id", ondelete="SET NULL"), nullable=True),
            sa.Column("stream_id", sa.Integer(), sa.ForeignKey("library_streams.id", ondelete="SET NULL"), nullable=True),
            sa.Column("curriculum_subject_id", sa.Integer(), sa.ForeignKey("curriculum_subjects.id", ondelete="SET NULL"), nullable=True),
            sa.Column("library_subject_id", sa.Integer(), sa.ForeignKey("library_subjects.id", ondelete="SET NULL"), nullable=True),
            sa.Column("teacher_course_id", sa.Integer(), sa.ForeignKey("courses.id", ondelete="SET NULL"), nullable=True),
            sa.Column("assessment_policy_id", sa.Integer(), sa.ForeignKey("academic_assessment_policies.id", ondelete="SET NULL"), nullable=True),
            sa.Column("subject_name", sa.String(180), nullable=False),
            sa.Column("grade_level_label", sa.String(32), nullable=False),
            sa.Column("stream_label", sa.String(64), nullable=True),
            sa.Column("academic_year_label", sa.String(64), nullable=False, server_default="2025/2026"),
            sa.Column("term_label", sa.String(80), nullable=False, server_default="Semester I"),
            sa.Column("total_obtained_marks", sa.Numeric(10, 4), nullable=False, server_default="0"),
            sa.Column("total_max_marks", sa.Numeric(10, 4), nullable=False, server_default="0"),
            sa.Column("completed_weight", sa.Numeric(7, 4), nullable=False, server_default="0"),
            sa.Column("remaining_weight", sa.Numeric(7, 4), nullable=False, server_default="100"),
            sa.Column("weighted_percentage", sa.Numeric(7, 4), nullable=False, server_default="0"),
            sa.Column("target_percentage", sa.Numeric(6, 2), nullable=True),
            sa.Column("required_average_remaining", sa.Numeric(8, 4), nullable=True),
            sa.Column("final_percentage", sa.Numeric(6, 2), nullable=True),
            sa.Column("is_final", sa.Boolean(), nullable=False, server_default=false_default),
            sa.Column("is_passing", sa.Boolean(), nullable=True),
            sa.Column("status", sa.String(24), nullable=False, server_default="draft"),
            sa.Column("record_source", sa.String(32), nullable=False, server_default="student_personal"),
            sa.Column("notes", sa.Text(), nullable=True),
            sa.Column("created_at", sa.DateTime(timezone=True), server_default=now_default),
            sa.Column("updated_at", sa.DateTime(timezone=True), server_default=now_default),
        )
        _ensure_index("academic_subject_results", "ix_academic_subject_results_owner", ["owner_user_id", "grade_id", "status"])

    if "academic_assessments" not in tables:
        op.create_table(
            "academic_assessments",
            sa.Column("id", sa.Integer(), primary_key=True),
            sa.Column("subject_result_id", sa.Integer(), sa.ForeignKey("academic_subject_results.id", ondelete="CASCADE"), nullable=False),
            sa.Column("teacher_course_id", sa.Integer(), sa.ForeignKey("courses.id", ondelete="SET NULL"), nullable=True),
            sa.Column("curriculum_subject_id", sa.Integer(), sa.ForeignKey("curriculum_subjects.id", ondelete="SET NULL"), nullable=True),
            sa.Column("assessment_name", sa.String(180), nullable=False),
            sa.Column("assessment_type", sa.String(48), nullable=False, server_default="test"),
            sa.Column("max_marks", sa.Numeric(10, 4), nullable=False, server_default="100"),
            sa.Column("weight", sa.Numeric(7, 4), nullable=False, server_default="0"),
            sa.Column("is_completed", sa.Boolean(), nullable=False, server_default=true_default),
            sa.Column("is_official", sa.Boolean(), nullable=False, server_default=false_default),
            sa.Column("due_date", sa.DateTime(timezone=True), nullable=True),
            sa.Column("display_order", sa.Integer(), nullable=False, server_default="1"),
            sa.Column("notes", sa.Text(), nullable=True),
            sa.Column("created_by_id", sa.Integer(), sa.ForeignKey("users.id", ondelete="SET NULL"), nullable=True),
            sa.Column("created_at", sa.DateTime(timezone=True), server_default=now_default),
            sa.Column("updated_at", sa.DateTime(timezone=True), server_default=now_default),
        )
        _ensure_index("academic_assessments", "ix_academic_assessments_sr", ["subject_result_id"])

    if "academic_assessment_scores" not in tables:
        op.create_table(
            "academic_assessment_scores",
            sa.Column("id", sa.Integer(), primary_key=True),
            sa.Column("assessment_id", sa.Integer(), sa.ForeignKey("academic_assessments.id", ondelete="CASCADE"), nullable=False),
            sa.Column("student_id", sa.Integer(), sa.ForeignKey("users.id", ondelete="CASCADE"), nullable=False),
            sa.Column("obtained_marks", sa.Numeric(10, 4), nullable=True),
            sa.Column("weighted_contribution", sa.Numeric(8, 4), nullable=True),
            sa.Column("graded_by_id", sa.Integer(), sa.ForeignKey("users.id", ondelete="SET NULL"), nullable=True),
            sa.Column("score_source", sa.String(32), nullable=False, server_default="student_personal"),
            sa.Column("notes", sa.Text(), nullable=True),
            sa.Column("recorded_at", sa.DateTime(timezone=True), server_default=now_default),
            sa.Column("updated_at", sa.DateTime(timezone=True), server_default=now_default),
        )
        _ensure_index("academic_assessment_scores", "ix_academic_scores_assess_student", ["assessment_id", "student_id"])

    if "academic_semester_results" not in tables:
        op.create_table(
            "academic_semester_results",
            sa.Column("id", sa.Integer(), primary_key=True),
            sa.Column("record_id", sa.Integer(), sa.ForeignKey("academic_student_records.id", ondelete="CASCADE"), nullable=False),
            sa.Column("student_id", sa.Integer(), sa.ForeignKey("users.id", ondelete="CASCADE"), nullable=False),
            sa.Column("legacy_academic_semester_id", sa.Integer(), sa.ForeignKey("academic_semesters.id", ondelete="SET NULL"), nullable=True),
            sa.Column("institution_id", sa.Integer(), sa.ForeignKey("institutions.id", ondelete="SET NULL"), nullable=True),
            sa.Column("faculty_id", sa.Integer(), sa.ForeignKey("library_faculties.id", ondelete="SET NULL"), nullable=True),
            sa.Column("department_id", sa.Integer(), sa.ForeignKey("library_departments.id", ondelete="SET NULL"), nullable=True),
            sa.Column("academic_year_id", sa.Integer(), sa.ForeignKey("library_academic_years.id", ondelete="SET NULL"), nullable=True),
            sa.Column("semester_id", sa.Integer(), sa.ForeignKey("library_semesters.id", ondelete="SET NULL"), nullable=True),
            sa.Column("grading_scale_id", sa.Integer(), sa.ForeignKey("academic_grading_scales.id", ondelete="SET NULL"), nullable=True),
            sa.Column("semester_name", sa.String(120), nullable=False),
            sa.Column("academic_year_label", sa.String(64), nullable=False),
            sa.Column("semester_number", sa.Integer(), nullable=False, server_default="1"),
            sa.Column("attempted_credits", sa.Numeric(8, 2), nullable=False, server_default="0"),
            sa.Column("gpa_credits", sa.Numeric(8, 2), nullable=False, server_default="0"),
            sa.Column("earned_credits", sa.Numeric(8, 2), nullable=False, server_default="0"),
            sa.Column("total_grade_points", sa.Numeric(10, 4), nullable=False, server_default="0"),
            sa.Column("semester_gpa", sa.Numeric(6, 4), nullable=False, server_default="0"),
            sa.Column("cumulative_gpa_snapshot", sa.Numeric(6, 4), nullable=True),
            sa.Column("previous_gpa_snapshot", sa.Numeric(6, 4), nullable=True),
            sa.Column("academic_standing", sa.String(120), nullable=True),
            sa.Column("status", sa.String(24), nullable=False, server_default="finalized"),
            sa.Column("record_source", sa.String(32), nullable=False, server_default="student_personal"),
            sa.Column("notes", sa.Text(), nullable=True),
            sa.Column("created_at", sa.DateTime(timezone=True), server_default=now_default),
            sa.Column("updated_at", sa.DateTime(timezone=True), server_default=now_default),
        )
        _ensure_index("academic_semester_results", "ix_academic_semester_results_student", ["student_id", "academic_year_label", "status"])

    if "academic_course_results" not in tables:
        op.create_table(
            "academic_course_results",
            sa.Column("id", sa.Integer(), primary_key=True),
            sa.Column("semester_result_id", sa.Integer(), sa.ForeignKey("academic_semester_results.id", ondelete="CASCADE"), nullable=False),
            sa.Column("library_course_id", sa.Integer(), sa.ForeignKey("library_courses.id", ondelete="SET NULL"), nullable=True),
            sa.Column("teacher_course_id", sa.Integer(), sa.ForeignKey("courses.id", ondelete="SET NULL"), nullable=True),
            sa.Column("course_code", sa.String(64), nullable=False),
            sa.Column("course_title", sa.String(220), nullable=False),
            sa.Column("credit_hours", sa.Numeric(6, 2), nullable=False),
            sa.Column("numeric_score", sa.Numeric(6, 2), nullable=True),
            sa.Column("letter_grade", sa.String(16), nullable=False),
            sa.Column("grade_point", sa.Numeric(5, 2), nullable=True),
            sa.Column("grade_status", sa.String(32), nullable=False, server_default="completed"),
            sa.Column("counts_in_gpa", sa.Boolean(), nullable=False, server_default=true_default),
            sa.Column("counts_earned_credits", sa.Boolean(), nullable=False, server_default=true_default),
            sa.Column("is_repeat", sa.Boolean(), nullable=False, server_default=false_default),
            sa.Column("is_planned", sa.Boolean(), nullable=False, server_default=false_default),
            sa.Column("record_source", sa.String(32), nullable=False, server_default="student_personal"),
            sa.Column("graded_by_id", sa.Integer(), sa.ForeignKey("users.id", ondelete="SET NULL"), nullable=True),
            sa.Column("notes", sa.Text(), nullable=True),
            sa.Column("created_at", sa.DateTime(timezone=True), server_default=now_default),
            sa.Column("updated_at", sa.DateTime(timezone=True), server_default=now_default),
        )
        _ensure_index("academic_course_results", "ix_academic_course_results_sem", ["semester_result_id"])

    if "academic_targets" not in tables:
        op.create_table(
            "academic_targets",
            sa.Column("id", sa.Integer(), primary_key=True),
            sa.Column("user_id", sa.Integer(), sa.ForeignKey("users.id", ondelete="CASCADE"), nullable=False),
            sa.Column("target_scope", sa.String(24), nullable=False),
            sa.Column("education_level_slug", sa.String(32), nullable=False),
            sa.Column("grade_id", sa.Integer(), sa.ForeignKey("library_grades.id", ondelete="SET NULL"), nullable=True),
            sa.Column("stream_id", sa.Integer(), sa.ForeignKey("library_streams.id", ondelete="SET NULL"), nullable=True),
            sa.Column("curriculum_subject_id", sa.Integer(), sa.ForeignKey("curriculum_subjects.id", ondelete="SET NULL"), nullable=True),
            sa.Column("institution_id", sa.Integer(), sa.ForeignKey("institutions.id", ondelete="SET NULL"), nullable=True),
            sa.Column("grading_scale_id", sa.Integer(), sa.ForeignKey("academic_grading_scales.id", ondelete="SET NULL"), nullable=True),
            sa.Column("title", sa.String(200), nullable=False),
            sa.Column("academic_year_label", sa.String(64), nullable=False, server_default="2025/2026"),
            sa.Column("term_label", sa.String(80), nullable=False, server_default="Semester I"),
            sa.Column("current_value", sa.Numeric(8, 4), nullable=False),
            sa.Column("target_value", sa.Numeric(8, 4), nullable=False),
            sa.Column("completed_weight_or_credits", sa.Numeric(8, 2), nullable=False),
            sa.Column("remaining_weight_or_credits", sa.Numeric(8, 2), nullable=False),
            sa.Column("required_future_average", sa.Numeric(8, 4), nullable=True),
            sa.Column("max_possible_value", sa.Numeric(8, 4), nullable=False),
            sa.Column("feasibility_status", sa.String(32), nullable=False),
            sa.Column("status_message", sa.Text(), nullable=False),
            sa.Column("details_json", sa.Text(), nullable=True),
            sa.Column("is_archived", sa.Boolean(), nullable=False, server_default=false_default),
            sa.Column("created_at", sa.DateTime(timezone=True), server_default=now_default),
            sa.Column("updated_at", sa.DateTime(timezone=True), server_default=now_default),
        )
        _ensure_index("academic_targets", "ix_academic_targets_user_scope", ["user_id", "target_scope", "is_archived"])

    if "academic_calculation_history" not in tables:
        op.create_table(
            "academic_calculation_history",
            sa.Column("id", sa.Integer(), primary_key=True),
            sa.Column("user_id", sa.Integer(), sa.ForeignKey("users.id", ondelete="CASCADE"), nullable=False),
            sa.Column("calc_type", sa.String(32), nullable=False),
            sa.Column("level_slug", sa.String(32), nullable=False),
            sa.Column("reference_type", sa.String(48), nullable=True),
            sa.Column("reference_id", sa.Integer(), nullable=True),
            sa.Column("title", sa.String(220), nullable=False),
            sa.Column("summary_text", sa.String(500), nullable=False),
            sa.Column("input_json", sa.Text(), nullable=True),
            sa.Column("output_json", sa.Text(), nullable=True),
            sa.Column("is_archived", sa.Boolean(), nullable=False, server_default=false_default),
            sa.Column("created_at", sa.DateTime(timezone=True), server_default=now_default),
        )
        _ensure_index("academic_calculation_history", "ix_academic_calc_history_user_created", ["user_id", "created_at"])

    # Backward-compatible additions on existing legacy semester tables
    _ensure_column("academic_semesters", sa.Column("institution_id", sa.Integer(), nullable=True))
    _ensure_column("academic_semesters", sa.Column("faculty_id", sa.Integer(), nullable=True))
    _ensure_column("academic_semesters", sa.Column("department_id", sa.Integer(), nullable=True))
    _ensure_column("academic_semesters", sa.Column("academic_year_id", sa.Integer(), nullable=True))
    _ensure_column("academic_semesters", sa.Column("semester_id", sa.Integer(), nullable=True))
    _ensure_column("academic_semesters", sa.Column("grading_scale_id", sa.Integer(), nullable=True))
    _ensure_column("academic_semesters", sa.Column("student_record_id", sa.Integer(), nullable=True))
    _ensure_column("academic_semesters", sa.Column("status", sa.String(24), nullable=False, server_default="finalized"))
    _ensure_column("academic_semesters", sa.Column("is_official", sa.Boolean(), nullable=False, server_default=false_default))
    _ensure_column("academic_semesters", sa.Column("archived_at", sa.DateTime(timezone=True), nullable=True))
    _ensure_column("academic_semesters", sa.Column("updated_at", sa.DateTime(timezone=True), nullable=True))
    # Add semester_gpa alias column if it doesn't exist (original is `gpa`)
    _ensure_column("academic_semesters", sa.Column("semester_gpa", sa.Numeric(6, 4), nullable=True))

    _ensure_column("academic_course_grades", sa.Column("library_course_id", sa.Integer(), nullable=True))
    _ensure_column("academic_course_grades", sa.Column("numeric_score", sa.Numeric(6, 2), nullable=True))
    _ensure_column("academic_course_grades", sa.Column("grade_status", sa.String(32), nullable=False, server_default="completed"))
    _ensure_column("academic_course_grades", sa.Column("counts_in_gpa", sa.Boolean(), nullable=False, server_default=true_default))
    _ensure_column("academic_course_grades", sa.Column("is_repeat", sa.Boolean(), nullable=False, server_default=false_default))

    # Safely backfill any existing academic_semesters rows into academic_student_records + academic_semester_results + academic_course_results
    if "academic_semesters" in tables:
        legacy_semesters = bind.execute(
            text(
                """
                SELECT s.id, s.student_id, s.semester_name, s.academic_year, s.gpa, s.total_credits
                FROM academic_semesters s
                WHERE NOT EXISTS (
                    SELECT 1 FROM academic_semester_results sr WHERE sr.legacy_academic_semester_id = s.id
                )
                """
            )
        ).fetchall()

        for row in legacy_semesters:
            leg_id, student_id, sem_name, ac_year, sem_gpa, total_cr = row
            title = f"{sem_name} ({ac_year})"
            rec_res = bind.execute(
                text(
                    """
                    INSERT INTO academic_student_records
                    (user_id, level_type, title, academic_year_label, term_or_semester_label, status, record_source, is_official, notes)
                    VALUES (:uid, 'university', :title, :ay, :term, 'finalized', 'student_personal', :off, :notes)
                    """
                ),
                {
                    "uid": student_id,
                    "title": title,
                    "ay": ac_year or "2025/2026",
                    "term": sem_name or "Semester I",
                    "off": False,
                    "notes": "Migrated from legacy AcademicSemester record",
                },
            )
            record_id = rec_res.lastrowid
            if not record_id:
                record_id = bind.execute(text("SELECT MAX(id) FROM academic_student_records WHERE user_id = :uid"), {"uid": student_id}).scalar()

            courses = bind.execute(
                text(
                    "SELECT id, course_code, course_name, credit_hours, letter_grade, grade_point "
                    "FROM academic_course_grades WHERE semester_id = :sid"
                ),
                {"sid": leg_id},
            ).fetchall()
            total_pts = sum(float(c[3] or 0) * float(c[5] or 0) for c in courses)
            earned_cr = sum(float(c[3] or 0) for c in courses if (c[4] or "").upper() != "F")

            sr_res = bind.execute(
                text(
                    """
                    INSERT INTO academic_semester_results
                    (record_id, student_id, legacy_academic_semester_id, semester_name, academic_year_label,
                     semester_number, attempted_credits, gpa_credits, earned_credits, total_grade_points,
                     semester_gpa, status, record_source)
                    VALUES (:rid, :uid, :lid, :sname, :ay, 1, :acr, :gcr, :ecr, :pts, :gpa, 'finalized', 'student_personal')
                    """
                ),
                {
                    "rid": record_id,
                    "uid": student_id,
                    "lid": leg_id,
                    "sname": sem_name or "Semester I",
                    "ay": ac_year or "2025/2026",
                    "acr": round(float(total_cr or 0), 2),
                    "gcr": round(float(total_cr or 0), 2),
                    "ecr": round(earned_cr, 2),
                    "pts": round(total_pts, 4),
                    "gpa": round(float(sem_gpa or 0), 4),
                },
            )
            sr_id = sr_res.lastrowid
            if not sr_id:
                sr_id = bind.execute(
                    text("SELECT id FROM academic_semester_results WHERE legacy_academic_semester_id = :lid"),
                    {"lid": leg_id},
                ).scalar()

            bind.execute(
                text("UPDATE academic_semesters SET student_record_id = :rid WHERE id = :lid AND student_record_id IS NULL"),
                {"rid": record_id, "lid": leg_id},
            )

            for _, code, cname, cr, lgrade, gpt in courses:
                is_pass = (lgrade or "").upper() not in ("F", "NG", "I", "W")
                bind.execute(
                    text(
                        """
                        INSERT INTO academic_course_results
                        (semester_result_id, course_code, course_title, credit_hours, letter_grade, grade_point,
                         grade_status, counts_in_gpa, counts_earned_credits, is_repeat, is_planned, record_source)
                        VALUES (:srid, :code, :title, :cr, :lg, :gp, 'completed', :cgpa, :cearn, :rep, :plan, 'student_personal')
                        """
                    ),
                    {
                        "srid": sr_id,
                        "code": code,
                        "title": cname,
                        "cr": cr,
                        "lg": lgrade,
                        "gp": gpt,
                        "cgpa": True,
                        "cearn": is_pass,
                        "rep": False,
                        "plan": False,
                    },
                )


def downgrade() -> None:
    for table_name in (
        "academic_calculation_history",
        "academic_targets",
        "academic_course_results",
        "academic_semester_results",
        "academic_assessment_scores",
        "academic_assessments",
        "academic_subject_results",
        "academic_student_records",
        "academic_course_credits",
        "academic_assessment_policies",
        "academic_grade_boundaries",
        "academic_grading_scales",
    ):
        op.drop_table(table_name)
