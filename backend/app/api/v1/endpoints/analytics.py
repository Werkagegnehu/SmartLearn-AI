from datetime import datetime, timedelta, timezone
from typing import Optional

from fastapi import APIRouter, Depends
from pydantic import BaseModel
from sqlalchemy.orm import Session

from app.api.deps import get_current_user
from app.database.session import get_db
from app.models.academic import AcademicCourseGrade, AcademicSemester
from app.models.analytics import Achievement, StudySession, TopicPerformance
from app.models.course import Course, Enrollment, LessonProgress
from app.models.messaging import ConversationParticipant, InAppNotification
from app.models.quiz import Quiz, QuizAssignment, QuizAttempt
from app.models.study_group import GroupMember, ScheduledSession, StudyGroup
from app.models.user import User
from app.models.video import VideoProgress

router = APIRouter()


class StudySessionCreate(BaseModel):
    duration_minutes: int = 25
    session_type: str = "pomodoro"
    subject: str = "General"
    notes: Optional[str] = None


def _compute_real_gpa(db: Session, user_id: int) -> Optional[float]:
    semesters = db.query(AcademicSemester).filter(AcademicSemester.student_id == user_id).all()
    if not semesters:
        return None
    grades = (
        db.query(AcademicCourseGrade)
        .join(AcademicSemester, AcademicCourseGrade.semester_id == AcademicSemester.id)
        .filter(AcademicSemester.student_id == user_id)
        .all()
    )
    if grades:
        total_cr = sum(float(g.credit_hours or 0.0) for g in grades)
        if total_cr > 0:
            pts = sum(float(g.grade_point or 0.0) * float(g.credit_hours or 0.0) for g in grades)
            return round(pts / total_cr, 2)
    return round(sum(float(s.gpa or 0.0) for s in semesters) / len(semesters), 2)


@router.get("/overview")
def get_analytics_overview(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    enrolled_count = (
        db.query(Enrollment)
        .filter(Enrollment.student_id == current_user.id, Enrollment.status != "removed")
        .count()
    )
    completed_lessons = (
        db.query(LessonProgress)
        .filter(LessonProgress.student_id == current_user.id, LessonProgress.is_completed == True)
        .count()
        + db.query(VideoProgress)
        .filter(VideoProgress.student_id == current_user.id, VideoProgress.is_completed == True)
        .count()
    )

    attempts = db.query(QuizAttempt).filter(QuizAttempt.student_id == current_user.id).all()
    avg_score = round(sum(float(a.percentage or 0.0) for a in attempts) / len(attempts), 1) if attempts else 0.0

    sessions = db.query(StudySession).filter(StudySession.user_id == current_user.id).all()
    total_hours = round(
        max(float(current_user.total_study_hours or 0.0), sum(int(s.duration_minutes or 0) for s in sessions) / 60.0),
        1,
    )
    week_ago = datetime.now(timezone.utc) - timedelta(days=7)
    weekly_hours = round(
        sum(
            int(s.duration_minutes or 0)
            for s in sessions
            if s.completed_at and (s.completed_at.replace(tzinfo=timezone.utc) if s.completed_at.tzinfo is None else s.completed_at) >= week_ago
        )
        / 60.0,
        1,
    )

    xp_points = int(current_user.xp_points or 0)
    level = max(1, xp_points // 500 + 1)
    next_level_xp = level * 500

    return {
        "user_id": current_user.id,
        "full_name": current_user.full_name,
        "gpa": _compute_real_gpa(db, current_user.id),
        "xp_points": xp_points,
        "level": level,
        "next_level_xp": next_level_xp,
        "study_streak_days": int(current_user.study_streak or 0),
        "total_study_hours": total_hours,
        "enrolled_courses": enrolled_count,
        "completed_lessons": completed_lessons,
        "average_quiz_score": avg_score,
        "weekly_goal_hours": 15.0,
        "weekly_progress_hours": weekly_hours,
    }


@router.get("/student-dashboard")
def get_student_dashboard(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    overview = get_analytics_overview(db=db, current_user=current_user)

    # Enrolled active published courses
    enroll_rows = (
        db.query(Enrollment, Course)
        .join(Course, Course.id == Enrollment.course_id)
        .filter(
            Enrollment.student_id == current_user.id,
            Enrollment.status != "removed",
            Course.deleted_at.is_(None),
            Course.is_published == True,
        )
        .order_by(Enrollment.enrolled_at.desc())
        .all()
    )
    enrolled_courses = [
        {
            "id": c.id,
            "title": c.title,
            "level": c.level,
            "grade_level": c.grade_level,
            "teacher_name": c.teacher.full_name if c.teacher else None,
            "progress_percentage": round(float(e.progress_percentage or 0.0), 1),
            "is_completed": bool(e.is_completed),
        }
        for e, c in enroll_rows
    ]
    enrolled_course_ids = [c.id for _, c in enroll_rows]

    # Active study groups student belongs to
    group_rows = (
        db.query(GroupMember, StudyGroup)
        .join(StudyGroup, StudyGroup.id == GroupMember.group_id)
        .filter(
            GroupMember.user_id == current_user.id,
            GroupMember.status == "active",
            StudyGroup.deleted_at.is_(None),
            StudyGroup.status == "active",
        )
        .all()
    )
    study_groups = [
        {
            "id": g.id,
            "conversation_id": g.conversation_id,
            "name": g.name,
            "description": g.description,
            "course_id": g.course_id,
        }
        for _, g in group_rows
    ]
    group_ids = [g.id for _, g in group_rows]

    # Upcoming live/scheduled classes for student's courses or groups
    upcoming_q = db.query(ScheduledSession).filter(ScheduledSession.status.in_(["scheduled", "live"]))
    if enrolled_course_ids or group_ids:
        filters = []
        if enrolled_course_ids:
            filters.append(ScheduledSession.course_id.in_(enrolled_course_ids))
        if group_ids:
            filters.append(ScheduledSession.group_id.in_(group_ids))
        from sqlalchemy import or_
        upcoming_sessions = upcoming_q.filter(or_(*filters)).order_by(ScheduledSession.scheduled_start.asc()).limit(10).all()
    else:
        upcoming_sessions = []

    # Pending quizzes assigned to student's courses or groups
    pending_quizzes = []
    if enrolled_course_ids or group_ids:
        from sqlalchemy import or_
        assign_filters = []
        if enrolled_course_ids:
            assign_filters.append(QuizAssignment.course_id.in_(enrolled_course_ids))
        if group_ids:
            assign_filters.append(QuizAssignment.group_id.in_(group_ids))
        assignments = (
            db.query(QuizAssignment, Quiz)
            .join(Quiz, Quiz.id == QuizAssignment.quiz_id)
            .filter(
                or_(*assign_filters),
                Quiz.is_published == True,
                Quiz.deleted_at.is_(None),
            )
            .order_by(QuizAssignment.id.desc())
            .all()
        )
        seen_qids = set()
        for qa, qz in assignments:
            if qz.id in seen_qids:
                continue
            seen_qids.add(qz.id)
            attempts_cnt = db.query(QuizAttempt).filter(
                QuizAttempt.quiz_id == qz.id,
                QuizAttempt.student_id == current_user.id,
            ).count()
            if attempts_cnt < (qa.max_attempts or qz.max_attempts or 1):
                pending_quizzes.append(
                    {
                        "quiz_id": qz.id,
                        "title": qz.title,
                        "course_id": qz.course_id,
                        "due_at": qa.due_at or qz.due_at,
                        "time_limit_minutes": qz.time_limit_minutes,
                        "attempts_used": attempts_cnt,
                        "max_attempts": qa.max_attempts or qz.max_attempts or 1,
                    }
                )

    # Recent messages & unread counts
    my_parts = (
        db.query(ConversationParticipant)
        .filter(
            ConversationParticipant.user_id == current_user.id,
            ConversationParticipant.is_deleted_for_user == False,
            ConversationParticipant.request_status == "accepted",
        )
        .order_by(ConversationParticipant.id.desc())
        .limit(5)
        .all()
    )
    recent_messages = [
        {
            "conversation_id": p.conversation_id,
            "title": p.conversation.title if p.conversation else None,
            "preview": p.conversation.last_message_preview if p.conversation else None,
            "unread_count": p.unread_count or 0,
            "last_message_at": p.conversation.last_message_at if p.conversation else None,
        }
        for p in my_parts
        if p.conversation and p.conversation.last_message_preview
    ]

    unread_notifications = (
        db.query(InAppNotification)
        .filter(InAppNotification.user_id == current_user.id, InAppNotification.is_read == False)
        .count()
    )

    # Grounded AI recommendations from real user state (no fake data)
    recommendations = []
    if pending_quizzes:
        recommendations.append(
            {
                "type": "quiz",
                "title": f"Complete pending quiz: {pending_quizzes[0]['title']}",
                "reason": "Assigned by your teacher with upcoming deadline",
                "target_id": pending_quizzes[0]["quiz_id"],
            }
        )
    weak_topics = (
        db.query(TopicPerformance)
        .filter(TopicPerformance.user_id == current_user.id, TopicPerformance.is_weak_topic == True)
        .limit(2)
        .all()
    )
    for wt in weak_topics:
        recommendations.append(
            {
                "type": "ai_tutor",
                "title": f"Review {wt.topic_name} ({wt.subject})",
                "reason": f"Current mastery is {round(wt.mastery_percentage, 0)}% — practice with AI Tutor",
            }
        )
    if enrolled_courses:
        in_prog = next((c for c in enrolled_courses if not c["is_completed"]), enrolled_courses[0])
        recommendations.append(
            {
                "type": "course",
                "title": f"Continue {in_prog['title']}",
                "reason": f"{in_prog['progress_percentage']}% completed",
                "target_id": in_prog["id"],
            }
        )
    else:
        recommendations.append(
            {
                "type": "curriculum",
                "title": f"Explore {current_user.grade_or_year or 'Ethiopian'} Curriculum",
                "reason": "Enroll in published courses and verified textbooks to start tracking progress",
            }
        )

    return {
        "overview": overview,
        "unread_notifications_count": unread_notifications,
        "unread_messages_count": sum(p.unread_count or 0 for p in my_parts),
        "enrolled_courses": enrolled_courses,
        "study_groups": study_groups,
        "upcoming_classes": [
            {
                "id": s.id,
                "title": s.title,
                "course_id": s.course_id,
                "group_id": s.group_id,
                "scheduled_start": s.scheduled_start,
                "duration_minutes": s.duration_minutes,
                "status": s.status,
            }
            for s in upcoming_sessions
        ],
        "pending_quizzes": pending_quizzes,
        "recent_messages": recent_messages,
        "recommendations": recommendations,
    }


@router.get("/weekly-hours")
def get_weekly_study_hours(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    today = datetime.now(timezone.utc).date()
    sessions = db.query(StudySession).filter(StudySession.user_id == current_user.id).all()
    buckets = {}
    for s in sessions:
        if s.completed_at:
            d = s.completed_at.date()
            buckets[d] = buckets.get(d, 0.0) + (int(s.duration_minutes or 0) / 60.0)

    out = []
    for offset in range(6, -1, -1):
        d = today - timedelta(days=offset)
        out.append({"day": d.strftime("%a"), "hours": round(buckets.get(d, 0.0), 2), "day_index": 6 - offset})
    return out


@router.get("/topic-performance")
def get_topic_performance(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    topics = db.query(TopicPerformance).filter(TopicPerformance.user_id == current_user.id).all()
    return [
        {
            "topic": t.topic_name,
            "subject": t.subject,
            "mastery": t.mastery_percentage,
            "is_weak": t.is_weak_topic,
        }
        for t in topics
    ]


@router.post("/study-session")
def record_study_session(
    session_in: StudySessionCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    session = StudySession(
        user_id=current_user.id,
        duration_minutes=session_in.duration_minutes,
        session_type=session_in.session_type,
        subject=session_in.subject,
        notes=session_in.notes,
    )
    db.add(session)
    earned_xp = session_in.duration_minutes * 2 + 25
    current_user.xp_points = (current_user.xp_points or 0) + earned_xp
    current_user.total_study_hours = (current_user.total_study_hours or 0.0) + round(session_in.duration_minutes / 60.0, 2)
    current_user.last_active = datetime.now(timezone.utc)
    db.commit()
    db.refresh(session)
    return {
        "status": "success",
        "session_id": session.id,
        "xp_earned": earned_xp,
        "total_xp": current_user.xp_points,
    }


@router.get("/achievements")
def get_achievements(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    rows = db.query(Achievement).filter(Achievement.user_id == current_user.id).all()
    return [
        {
            "id": a.id,
            "badge_key": a.badge_key,
            "title": a.title,
            "description": a.description,
            "icon_name": a.icon_name,
            "is_unlocked": True,
            "xp_reward": 100,
        }
        for a in rows
    ]
