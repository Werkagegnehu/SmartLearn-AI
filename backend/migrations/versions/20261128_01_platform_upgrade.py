"""Platform upgrade: teacher verification, governance, private study groups, video calls, and AI quiz workflow.

Revision ID: 20261128_01_platform_upgrade
Revises: 20261127_03_video_library
Create Date: 2026-11-28 22:08:00
"""

from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


revision: str = "20261128_01_platform_upgrade"
down_revision: Union[str, Sequence[str], None] = "20261127_03_video_library"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def _tables() -> set[str]:
    return set(sa.inspect(op.get_bind()).get_table_names())


def _cols(table: str) -> set[str]:
    return {c["name"] for c in sa.inspect(op.get_bind()).get_columns(table)}


def _indexes(table: str) -> set[str]:
    return {i["name"] for i in sa.inspect(op.get_bind()).get_indexes(table)}


def _ensure_col(table: str, col_name: str, col: sa.Column) -> None:
    if col_name not in _cols(table):
        op.add_column(table, col)


def _ensure_idx(table: str, idx_name: str, cols: list[str]) -> None:
    if idx_name not in _indexes(table):
        op.create_index(idx_name, table, cols)


def upgrade() -> None:
    bind = op.get_bind()
    tables = _tables()

    # 1. Users extensions
    _ensure_col("users", "is_suspended", sa.Column("is_suspended", sa.Boolean(), nullable=False, server_default=sa.false()))
    _ensure_col("users", "suspension_reason", sa.Column("suspension_reason", sa.Text(), nullable=True))
    _ensure_col("users", "deleted_at", sa.Column("deleted_at", sa.DateTime(timezone=True), nullable=True))
    _ensure_col("users", "verification_status", sa.Column("verification_status", sa.String(length=24), nullable=False, server_default="APPROVED"))
    _ensure_idx("users", "ix_users_deleted_at", ["deleted_at"])
    _ensure_idx("users", "ix_users_verification_status", ["verification_status"])

    # 2. Teacher profile, verifications, private documents
    if "teacher_profiles" not in tables:
        op.create_table(
            "teacher_profiles",
            sa.Column("id", sa.Integer(), primary_key=True),
            sa.Column("user_id", sa.Integer(), sa.ForeignKey("users.id", ondelete="CASCADE"), nullable=False, unique=True),
            sa.Column("professional_title", sa.String(length=160), nullable=True),
            sa.Column("bio", sa.Text(), nullable=True),
            sa.Column("institution", sa.String(length=200), nullable=True),
            sa.Column("department", sa.String(length=200), nullable=True),
            sa.Column("teaching_subjects_json", sa.Text(), nullable=False, server_default="[]"),
            sa.Column("experience_years", sa.Integer(), nullable=False, server_default="0"),
            sa.Column("qualifications", sa.Text(), nullable=True),
            sa.Column("languages_json", sa.Text(), nullable=False, server_default='["English"]'),
            sa.Column("public_cv_document_id", sa.Integer(), nullable=True),
            sa.Column("is_public_profile_enabled", sa.Boolean(), nullable=False, server_default=sa.true()),
            sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now()),
            sa.Column("updated_at", sa.DateTime(timezone=True), server_default=sa.func.now()),
        )
        op.create_index("ix_teacher_profiles_id", "teacher_profiles", ["id"])
        op.create_index("ix_teacher_profiles_user_id", "teacher_profiles", ["user_id"])

    if "teacher_verifications" not in tables:
        op.create_table(
            "teacher_verifications",
            sa.Column("id", sa.Integer(), primary_key=True),
            sa.Column("user_id", sa.Integer(), sa.ForeignKey("users.id", ondelete="CASCADE"), nullable=False),
            sa.Column("status", sa.String(length=24), nullable=False, server_default="PENDING"),
            sa.Column("submission_count", sa.Integer(), nullable=False, server_default="1"),
            sa.Column("submitted_at", sa.DateTime(timezone=True), server_default=sa.func.now()),
            sa.Column("reviewed_at", sa.DateTime(timezone=True), nullable=True),
            sa.Column("reviewer_id", sa.Integer(), sa.ForeignKey("users.id", ondelete="SET NULL"), nullable=True),
            sa.Column("rejection_reason", sa.Text(), nullable=True),
            sa.Column("admin_notes", sa.Text(), nullable=True),
            sa.Column("snapshot_json", sa.Text(), nullable=True),
        )
        op.create_index("ix_teacher_verifications_id", "teacher_verifications", ["id"])
        op.create_index("ix_teacher_verifications_user_id", "teacher_verifications", ["user_id"])
        op.create_index("ix_teacher_verifications_status", "teacher_verifications", ["status"])
        op.create_index("ix_teacher_verifications_submitted_at", "teacher_verifications", ["submitted_at"])

    if "teacher_documents" not in tables:
        op.create_table(
            "teacher_documents",
            sa.Column("id", sa.Integer(), primary_key=True),
            sa.Column("user_id", sa.Integer(), sa.ForeignKey("users.id", ondelete="CASCADE"), nullable=False),
            sa.Column("verification_id", sa.Integer(), sa.ForeignKey("teacher_verifications.id", ondelete="SET NULL"), nullable=True),
            sa.Column("doc_type", sa.String(length=32), nullable=False, server_default="cv"),
            sa.Column("original_filename", sa.String(length=255), nullable=False),
            sa.Column("stored_filename", sa.String(length=255), nullable=False),
            sa.Column("mime_type", sa.String(length=128), nullable=False),
            sa.Column("file_size", sa.Integer(), nullable=False, server_default="0"),
            sa.Column("storage_location", sa.String(length=500), nullable=False),
            sa.Column("is_public", sa.Boolean(), nullable=False, server_default=sa.false()),
            sa.Column("deleted_at", sa.DateTime(timezone=True), nullable=True),
            sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now()),
        )
        op.create_index("ix_teacher_documents_id", "teacher_documents", ["id"])
        op.create_index("ix_teacher_documents_user_id", "teacher_documents", ["user_id"])
        op.create_index("ix_teacher_documents_verification_id", "teacher_documents", ["verification_id"])
        op.create_index("ix_teacher_documents_doc_type", "teacher_documents", ["doc_type"])

    # 3. Courses, CourseAssignments, Enrollments, Videos soft-deletes
    _ensure_col("courses", "curriculum_subject_id", sa.Column("curriculum_subject_id", sa.Integer(), nullable=True))
    _ensure_col("courses", "grade_level", sa.Column("grade_level", sa.String(length=64), nullable=True))
    _ensure_col("courses", "stream", sa.Column("stream", sa.String(length=64), nullable=True))
    _ensure_col("courses", "deleted_at", sa.Column("deleted_at", sa.DateTime(timezone=True), nullable=True))
    _ensure_col("courses", "updated_at", sa.Column("updated_at", sa.DateTime(timezone=True), server_default=sa.func.now()))
    _ensure_idx("courses", "ix_courses_deleted_at", ["deleted_at"])

    _ensure_col("enrollments", "status", sa.Column("status", sa.String(length=24), nullable=False, server_default="active"))
    _ensure_col("enrollments", "assigned_by_admin_id", sa.Column("assigned_by_admin_id", sa.Integer(), nullable=True))
    _ensure_col("enrollments", "removed_at", sa.Column("removed_at", sa.DateTime(timezone=True), nullable=True))

    _ensure_col("videos", "deleted_at", sa.Column("deleted_at", sa.DateTime(timezone=True), nullable=True))
    _ensure_idx("videos", "ix_videos_deleted_at", ["deleted_at"])

    if "course_assignments" not in tables:
        op.create_table(
            "course_assignments",
            sa.Column("id", sa.Integer(), primary_key=True),
            sa.Column("course_id", sa.Integer(), sa.ForeignKey("courses.id", ondelete="CASCADE"), nullable=False),
            sa.Column("teacher_id", sa.Integer(), sa.ForeignKey("users.id", ondelete="CASCADE"), nullable=False),
            sa.Column("role_in_course", sa.String(length=24), nullable=False, server_default="primary"),
            sa.Column("assigned_by_id", sa.Integer(), sa.ForeignKey("users.id", ondelete="SET NULL"), nullable=True),
            sa.Column("is_active", sa.Boolean(), nullable=False, server_default=sa.true()),
            sa.Column("assigned_at", sa.DateTime(timezone=True), server_default=sa.func.now()),
            sa.Column("revoked_at", sa.DateTime(timezone=True), nullable=True),
            sa.UniqueConstraint("course_id", "teacher_id", name="uq_course_teacher_assignment"),
        )
        op.create_index("ix_course_assignments_id", "course_assignments", ["id"])
        op.create_index("ix_course_assignments_course_id", "course_assignments", ["course_id"])
        op.create_index("ix_course_assignments_teacher_id", "course_assignments", ["teacher_id"])

        # Backfill existing Course.teacher_id records safely into CourseAssignment
        bind.execute(
            sa.text(
                """
                INSERT INTO course_assignments (course_id, teacher_id, role_in_course, is_active)
                SELECT id, teacher_id, 'primary', true
                FROM courses
                WHERE teacher_id IS NOT NULL
                ON CONFLICT DO NOTHING
                """
                if bind.dialect.name != "sqlite"
                else """
                INSERT OR IGNORE INTO course_assignments (course_id, teacher_id, role_in_course, is_active)
                SELECT id, teacher_id, 'primary', 1
                FROM courses
                WHERE teacher_id IS NOT NULL
                """
            )
        )

    # 4. Messaging, Study Groups, Invitations, Call Sessions, Scheduled Sessions
    _ensure_col("chat_messages", "is_pinned", sa.Column("is_pinned", sa.Boolean(), nullable=False, server_default=sa.false()))
    _ensure_col("chat_messages", "is_announcement", sa.Column("is_announcement", sa.Boolean(), nullable=False, server_default=sa.false()))
    _ensure_col("chat_messages", "deleted_for_user_ids_json", sa.Column("deleted_for_user_ids_json", sa.Text(), nullable=True))
    _ensure_col("chat_messages", "metadata_json", sa.Column("metadata_json", sa.Text(), nullable=True))

    _ensure_col("in_app_notifications", "reference_type", sa.Column("reference_type", sa.String(length=48), nullable=True))
    _ensure_col("in_app_notifications", "reference_id", sa.Column("reference_id", sa.Integer(), nullable=True))
    _ensure_col("in_app_notifications", "metadata_json", sa.Column("metadata_json", sa.Text(), nullable=True))

    if "study_groups" not in tables:
        op.create_table(
            "study_groups",
            sa.Column("id", sa.Integer(), primary_key=True),
            sa.Column("conversation_id", sa.Integer(), sa.ForeignKey("conversations.id", ondelete="CASCADE"), nullable=False, unique=True),
            sa.Column("course_id", sa.Integer(), sa.ForeignKey("courses.id", ondelete="SET NULL"), nullable=True),
            sa.Column("owner_teacher_id", sa.Integer(), sa.ForeignKey("users.id"), nullable=False),
            sa.Column("name", sa.String(length=140), nullable=False),
            sa.Column("description", sa.Text(), nullable=True),
            sa.Column("photo_url", sa.String(length=500), nullable=True),
            sa.Column("status", sa.String(length=24), nullable=False, server_default="active"),
            sa.Column("is_private", sa.Boolean(), nullable=False, server_default=sa.true()),
            sa.Column("requires_approval", sa.Boolean(), nullable=False, server_default=sa.true()),
            sa.Column("pinned_message_id", sa.Integer(), sa.ForeignKey("chat_messages.id", ondelete="SET NULL"), nullable=True),
            sa.Column("deleted_at", sa.DateTime(timezone=True), nullable=True),
            sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now()),
            sa.Column("updated_at", sa.DateTime(timezone=True), server_default=sa.func.now()),
        )
        op.create_index("ix_study_groups_id", "study_groups", ["id"])
        op.create_index("ix_study_groups_conversation_id", "study_groups", ["conversation_id"])
        op.create_index("ix_study_groups_course_id", "study_groups", ["course_id"])
        op.create_index("ix_study_groups_owner_teacher_id", "study_groups", ["owner_teacher_id"])
        op.create_index("ix_study_groups_status", "study_groups", ["status"])

    if "group_members" not in tables:
        op.create_table(
            "group_members",
            sa.Column("id", sa.Integer(), primary_key=True),
            sa.Column("group_id", sa.Integer(), sa.ForeignKey("study_groups.id", ondelete="CASCADE"), nullable=False),
            sa.Column("user_id", sa.Integer(), sa.ForeignKey("users.id", ondelete="CASCADE"), nullable=False),
            sa.Column("role", sa.String(length=24), nullable=False, server_default="student"),
            sa.Column("status", sa.String(length=24), nullable=False, server_default="active"),
            sa.Column("notify_messages", sa.Boolean(), nullable=False, server_default=sa.true()),
            sa.Column("notify_announcements", sa.Boolean(), nullable=False, server_default=sa.true()),
            sa.Column("notify_calls", sa.Boolean(), nullable=False, server_default=sa.true()),
            sa.Column("joined_at", sa.DateTime(timezone=True), server_default=sa.func.now()),
            sa.Column("updated_at", sa.DateTime(timezone=True), server_default=sa.func.now()),
            sa.UniqueConstraint("group_id", "user_id", name="uq_group_member"),
        )
        op.create_index("ix_group_members_group_id", "group_members", ["group_id"])
        op.create_index("ix_group_members_user_id", "group_members", ["user_id"])
        op.create_index("ix_group_member_user_status", "group_members", ["user_id", "status"])

    if "group_invitations" not in tables:
        op.create_table(
            "group_invitations",
            sa.Column("id", sa.Integer(), primary_key=True),
            sa.Column("group_id", sa.Integer(), sa.ForeignKey("study_groups.id", ondelete="CASCADE"), nullable=False),
            sa.Column("invited_by_id", sa.Integer(), sa.ForeignKey("users.id"), nullable=False),
            sa.Column("invited_user_id", sa.Integer(), sa.ForeignKey("users.id", ondelete="CASCADE"), nullable=True),
            sa.Column("invite_code", sa.String(length=64), nullable=False, unique=True),
            sa.Column("status", sa.String(length=24), nullable=False, server_default="active"),
            sa.Column("max_uses", sa.Integer(), nullable=True),
            sa.Column("use_count", sa.Integer(), nullable=False, server_default="0"),
            sa.Column("expires_at", sa.DateTime(timezone=True), nullable=False),
            sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now()),
        )
        op.create_index("ix_group_invitations_group_id", "group_invitations", ["group_id"])
        op.create_index("ix_group_invitations_invite_code", "group_invitations", ["invite_code"])
        op.create_index("ix_group_invitations_status", "group_invitations", ["status"])

    if "call_sessions" not in tables:
        op.create_table(
            "call_sessions",
            sa.Column("id", sa.Integer(), primary_key=True),
            sa.Column("room_code", sa.String(length=64), nullable=False, unique=True),
            sa.Column("call_type", sa.String(length=16), nullable=False, server_default="direct"),
            sa.Column("media_mode", sa.String(length=16), nullable=False, server_default="video"),
            sa.Column("conversation_id", sa.Integer(), sa.ForeignKey("conversations.id", ondelete="SET NULL"), nullable=True),
            sa.Column("group_id", sa.Integer(), sa.ForeignKey("study_groups.id", ondelete="SET NULL"), nullable=True),
            sa.Column("course_id", sa.Integer(), sa.ForeignKey("courses.id", ondelete="SET NULL"), nullable=True),
            sa.Column("initiated_by_id", sa.Integer(), sa.ForeignKey("users.id"), nullable=False),
            sa.Column("provider", sa.String(length=32), nullable=False, server_default="webrtc"),
            sa.Column("status", sa.String(length=24), nullable=False, server_default="ringing"),
            sa.Column("participants_json", sa.Text(), nullable=False, server_default="[]"),
            sa.Column("started_at", sa.DateTime(timezone=True), server_default=sa.func.now()),
            sa.Column("answered_at", sa.DateTime(timezone=True), nullable=True),
            sa.Column("ended_at", sa.DateTime(timezone=True), nullable=True),
            sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now()),
        )
        op.create_index("ix_call_sessions_room_code", "call_sessions", ["room_code"])
        op.create_index("ix_call_sessions_status", "call_sessions", ["status"])
        op.create_index("ix_call_sessions_initiated_by_id", "call_sessions", ["initiated_by_id"])

    if "scheduled_sessions" not in tables:
        op.create_table(
            "scheduled_sessions",
            sa.Column("id", sa.Integer(), primary_key=True),
            sa.Column("course_id", sa.Integer(), sa.ForeignKey("courses.id", ondelete="SET NULL"), nullable=True),
            sa.Column("group_id", sa.Integer(), sa.ForeignKey("study_groups.id", ondelete="SET NULL"), nullable=True),
            sa.Column("teacher_id", sa.Integer(), sa.ForeignKey("users.id"), nullable=False),
            sa.Column("title", sa.String(length=160), nullable=False),
            sa.Column("description", sa.Text(), nullable=True),
            sa.Column("scheduled_start", sa.DateTime(timezone=True), nullable=False),
            sa.Column("duration_minutes", sa.Integer(), nullable=False, server_default="45"),
            sa.Column("status", sa.String(length=24), nullable=False, server_default="scheduled"),
            sa.Column("call_session_id", sa.Integer(), sa.ForeignKey("call_sessions.id", ondelete="SET NULL"), nullable=True),
            sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now()),
        )
        op.create_index("ix_scheduled_sessions_teacher_id", "scheduled_sessions", ["teacher_id"])
        op.create_index("ix_scheduled_sessions_scheduled_start", "scheduled_sessions", ["scheduled_start"])

    # 5. AI Quiz Workflow Extensions
    _ensure_col("quizzes", "created_by_teacher_id", sa.Column("created_by_teacher_id", sa.Integer(), nullable=True))
    _ensure_col("quizzes", "topic", sa.Column("topic", sa.String(length=200), nullable=True))
    _ensure_col("quizzes", "grade_level", sa.Column("grade_level", sa.String(length=64), nullable=True))
    _ensure_col("quizzes", "difficulty", sa.Column("difficulty", sa.String(length=24), nullable=False, server_default="medium"))
    _ensure_col("quizzes", "language", sa.Column("language", sa.String(length=16), nullable=False, server_default="en"))
    _ensure_col("quizzes", "source_reference", sa.Column("source_reference", sa.Text(), nullable=True))
    _ensure_col("quizzes", "source_resource_id", sa.Column("source_resource_id", sa.Integer(), nullable=True))
    _ensure_col("quizzes", "status", sa.Column("status", sa.String(length=24), nullable=False, server_default="published"))
    _ensure_col("quizzes", "is_ai_generated", sa.Column("is_ai_generated", sa.Boolean(), nullable=False, server_default=sa.false()))
    _ensure_col("quizzes", "version_number", sa.Column("version_number", sa.Integer(), nullable=False, server_default="1"))
    _ensure_col("quizzes", "max_attempts", sa.Column("max_attempts", sa.Integer(), nullable=False, server_default="1"))
    _ensure_col("quizzes", "scheduled_start_at", sa.Column("scheduled_start_at", sa.DateTime(timezone=True), nullable=True))
    _ensure_col("quizzes", "due_at", sa.Column("due_at", sa.DateTime(timezone=True), nullable=True))
    _ensure_col("quizzes", "show_answers_after_submit", sa.Column("show_answers_after_submit", sa.Boolean(), nullable=False, server_default=sa.true()))
    _ensure_col("quizzes", "approved_at", sa.Column("approved_at", sa.DateTime(timezone=True), nullable=True))
    _ensure_col("quizzes", "approved_by_id", sa.Column("approved_by_id", sa.Integer(), nullable=True))
    _ensure_col("quizzes", "deleted_at", sa.Column("deleted_at", sa.DateTime(timezone=True), nullable=True))
    _ensure_col("quizzes", "updated_at", sa.Column("updated_at", sa.DateTime(timezone=True), server_default=sa.func.now()))

    _ensure_col("quiz_questions", "correct_answer_text", sa.Column("correct_answer_text", sa.Text(), nullable=True))
    _ensure_col("quiz_questions", "source_reference", sa.Column("source_reference", sa.String(length=255), nullable=True))
    _ensure_col("quiz_questions", "is_ai_generated", sa.Column("is_ai_generated", sa.Boolean(), nullable=False, server_default=sa.false()))

    _ensure_col("quiz_attempts", "status", sa.Column("status", sa.String(length=24), nullable=False, server_default="submitted"))
    _ensure_col("quiz_attempts", "graded_by_id", sa.Column("graded_by_id", sa.Integer(), nullable=True))
    _ensure_col("quiz_attempts", "graded_at", sa.Column("graded_at", sa.DateTime(timezone=True), nullable=True))
    _ensure_col("quiz_attempts", "teacher_feedback", sa.Column("teacher_feedback", sa.Text(), nullable=True))

    _ensure_col("quiz_answers", "is_correct", sa.Column("is_correct", sa.Boolean(), nullable=True))
    _ensure_col("quiz_answers", "needs_manual_review", sa.Column("needs_manual_review", sa.Boolean(), nullable=False, server_default=sa.false()))
    _ensure_col("quiz_answers", "teacher_comment", sa.Column("teacher_comment", sa.Text(), nullable=True))

    if "quiz_assignments" not in tables:
        op.create_table(
            "quiz_assignments",
            sa.Column("id", sa.Integer(), primary_key=True),
            sa.Column("quiz_id", sa.Integer(), sa.ForeignKey("quizzes.id", ondelete="CASCADE"), nullable=False),
            sa.Column("course_id", sa.Integer(), sa.ForeignKey("courses.id", ondelete="SET NULL"), nullable=True),
            sa.Column("group_id", sa.Integer(), sa.ForeignKey("study_groups.id", ondelete="SET NULL"), nullable=True),
            sa.Column("assigned_by_id", sa.Integer(), sa.ForeignKey("users.id"), nullable=False),
            sa.Column("scheduled_at", sa.DateTime(timezone=True), nullable=True),
            sa.Column("due_at", sa.DateTime(timezone=True), nullable=True),
            sa.Column("max_attempts", sa.Integer(), nullable=False, server_default="1"),
            sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now()),
        )
        op.create_index("ix_quiz_assignments_quiz_id", "quiz_assignments", ["quiz_id"])
        op.create_index("ix_quiz_assignments_course_id", "quiz_assignments", ["course_id"])
        op.create_index("ix_quiz_assignments_group_id", "quiz_assignments", ["group_id"])

    if "quiz_versions" not in tables:
        op.create_table(
            "quiz_versions",
            sa.Column("id", sa.Integer(), primary_key=True),
            sa.Column("quiz_id", sa.Integer(), sa.ForeignKey("quizzes.id", ondelete="CASCADE"), nullable=False),
            sa.Column("version_number", sa.Integer(), nullable=False),
            sa.Column("edited_by_id", sa.Integer(), sa.ForeignKey("users.id", ondelete="SET NULL"), nullable=True),
            sa.Column("change_summary", sa.String(length=255), nullable=True),
            sa.Column("snapshot_json", sa.Text(), nullable=False),
            sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now()),
        )
        op.create_index("ix_quiz_versions_quiz_id", "quiz_versions", ["quiz_id"])

    # 6. Governance: AuditLogs, Reports, CourseAssignmentRequests
    if "audit_logs" not in tables:
        op.create_table(
            "audit_logs",
            sa.Column("id", sa.Integer(), primary_key=True),
            sa.Column("actor_id", sa.Integer(), sa.ForeignKey("users.id", ondelete="SET NULL"), nullable=True),
            sa.Column("actor_email", sa.String(length=255), nullable=True),
            sa.Column("action", sa.String(length=80), nullable=False),
            sa.Column("target_type", sa.String(length=48), nullable=False),
            sa.Column("target_id", sa.Integer(), nullable=True),
            sa.Column("decision", sa.String(length=32), nullable=True),
            sa.Column("reason", sa.Text(), nullable=True),
            sa.Column("details_json", sa.Text(), nullable=True),
            sa.Column("ip_address", sa.String(length=64), nullable=True),
            sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now()),
        )
        op.create_index("ix_audit_logs_actor_id", "audit_logs", ["actor_id"])
        op.create_index("ix_audit_logs_action", "audit_logs", ["action"])
        op.create_index("ix_audit_logs_target_type", "audit_logs", ["target_type"])
        op.create_index("ix_audit_logs_created_at", "audit_logs", ["created_at"])

    if "reports" not in tables:
        op.create_table(
            "reports",
            sa.Column("id", sa.Integer(), primary_key=True),
            sa.Column("reporter_id", sa.Integer(), sa.ForeignKey("users.id"), nullable=False),
            sa.Column("report_type", sa.String(length=32), nullable=False, server_default="abuse"),
            sa.Column("reported_user_id", sa.Integer(), sa.ForeignKey("users.id", ondelete="SET NULL"), nullable=True),
            sa.Column("course_id", sa.Integer(), sa.ForeignKey("courses.id", ondelete="SET NULL"), nullable=True),
            sa.Column("video_id", sa.Integer(), sa.ForeignKey("videos.id", ondelete="SET NULL"), nullable=True),
            sa.Column("group_id", sa.Integer(), sa.ForeignKey("study_groups.id", ondelete="SET NULL"), nullable=True),
            sa.Column("conversation_id", sa.Integer(), sa.ForeignKey("conversations.id", ondelete="SET NULL"), nullable=True),
            sa.Column("message_id", sa.Integer(), sa.ForeignKey("chat_messages.id", ondelete="SET NULL"), nullable=True),
            sa.Column("reason", sa.String(length=120), nullable=False),
            sa.Column("details", sa.Text(), nullable=True),
            sa.Column("status", sa.String(length=24), nullable=False, server_default="open"),
            sa.Column("resolved_by_id", sa.Integer(), sa.ForeignKey("users.id", ondelete="SET NULL"), nullable=True),
            sa.Column("resolution_note", sa.Text(), nullable=True),
            sa.Column("resolved_at", sa.DateTime(timezone=True), nullable=True),
            sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now()),
        )
        op.create_index("ix_reports_reporter_id", "reports", ["reporter_id"])
        op.create_index("ix_reports_report_type", "reports", ["report_type"])
        op.create_index("ix_reports_status", "reports", ["status"])

    if "course_assignment_requests" not in tables:
        op.create_table(
            "course_assignment_requests",
            sa.Column("id", sa.Integer(), primary_key=True),
            sa.Column("teacher_id", sa.Integer(), sa.ForeignKey("users.id", ondelete="CASCADE"), nullable=False),
            sa.Column("course_id", sa.Integer(), sa.ForeignKey("courses.id", ondelete="CASCADE"), nullable=False),
            sa.Column("reason", sa.Text(), nullable=True),
            sa.Column("status", sa.String(length=24), nullable=False, server_default="pending"),
            sa.Column("reviewed_by_id", sa.Integer(), sa.ForeignKey("users.id", ondelete="SET NULL"), nullable=True),
            sa.Column("review_note", sa.Text(), nullable=True),
            sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now()),
            sa.Column("reviewed_at", sa.DateTime(timezone=True), nullable=True),
        )
        op.create_index("ix_course_assignment_requests_teacher_id", "course_assignment_requests", ["teacher_id"])
        op.create_index("ix_course_assignment_requests_status", "course_assignment_requests", ["status"])


def downgrade() -> None:
    # Drop only new tables added in this revision while preserving pre-existing educational records.
    for tbl in (
        "course_assignment_requests",
        "reports",
        "audit_logs",
        "quiz_versions",
        "quiz_assignments",
        "scheduled_sessions",
        "call_sessions",
        "group_invitations",
        "group_members",
        "study_groups",
        "course_assignments",
        "teacher_documents",
        "teacher_verifications",
        "teacher_profiles",
    ):
        if tbl in _tables():
            op.drop_table(tbl)
