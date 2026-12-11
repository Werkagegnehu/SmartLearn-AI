import json
import re
from datetime import datetime, timezone
from typing import Any, Dict, List, Optional

from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import or_
from sqlalchemy.orm import Session

from app.ai.factory import get_ai_provider
from app.api.deps import (
    get_current_approved_teacher_or_admin,
    get_current_user,
    get_teacher_assigned_course_ids,
    is_student_enrolled_in_course,
    is_teacher_approved,
    is_teacher_assigned_to_course,
    require_course_teacher_or_admin,
)
from app.database.session import get_db
from app.models.course import Course, Enrollment
from app.models.library import Resource
from app.models.quiz import (
    Quiz,
    QuizAnswer,
    QuizAssignment,
    QuizAttempt,
    QuizOption,
    QuizQuestion,
    QuizVersion,
)
from app.models.study_group import GroupMember, StudyGroup
from app.models.user import User
from app.schemas.quiz import (
    AiQuizGenerateRequest,
    QuizAssignRequest,
    QuizAttemptAnswerDetail,
    QuizAttemptGradeRequest,
    QuizAttemptResponse,
    QuizCreateRequest,
    QuizQuestionCreate,
    QuizResponse,
    QuizSubmission,
    QuizUpdateRequest,
    TeacherQuizResponse,
)
from app.services.audit_service import dispatch_notification, record_audit_log
from app.services.document_extractor import extract_document_text
from app.services.library_storage import resolve_storage_path

router = APIRouter()


def _utc_now() -> datetime:
    return datetime.now(timezone.utc)


def _ensure_aware(dt: Optional[datetime]) -> Optional[datetime]:
    if dt is None:
        return None
    return dt if dt.tzinfo is not None else dt.replace(tzinfo=timezone.utc)


def _quiz_snapshot(quiz: Quiz) -> str:
    data = {
        "title": quiz.title,
        "instructions": quiz.instructions,
        "topic": quiz.topic,
        "difficulty": quiz.difficulty,
        "language": quiz.language,
        "status": quiz.status,
        "time_limit_minutes": quiz.time_limit_minutes,
        "pass_percentage": quiz.pass_percentage,
        "questions": [
            {
                "question_text": q.question_text,
                "question_type": q.question_type,
                "marks": q.marks,
                "explanation": q.explanation,
                "correct_answer_text": q.correct_answer_text,
                "source_reference": q.source_reference,
                "options": [{"option_text": o.option_text, "is_correct": o.is_correct} for o in q.options],
            }
            for q in quiz.questions
        ],
    }
    return json.dumps(data)


def _require_quiz_teacher_or_admin(db: Session, quiz: Quiz, user: User) -> None:
    if user.role == "admin":
        return
    if user.role != "teacher" or not is_teacher_approved(user):
        raise HTTPException(status_code=403, detail="Approved teacher privileges required.")
    if quiz.created_by_teacher_id == user.id:
        return
    if quiz.course_id and is_teacher_assigned_to_course(db, user.id, quiz.course_id):
        return
    raise HTTPException(status_code=403, detail="You are not authorized to manage this quiz.")


def _can_student_access_quiz(db: Session, quiz: Quiz, student: User) -> bool:
    if not quiz.is_published or quiz.deleted_at is not None:
        return False
    assignments = db.query(QuizAssignment).filter(QuizAssignment.quiz_id == quiz.id).all()
    if assignments:
        for a in assignments:
            if a.course_id and is_student_enrolled_in_course(db, student.id, a.course_id):
                return True
            if a.group_id:
                gm = (
                    db.query(GroupMember)
                    .filter(
                        GroupMember.group_id == a.group_id,
                        GroupMember.user_id == student.id,
                        GroupMember.status == "active",
                    )
                    .first()
                )
                if gm:
                    return True
        return False
    if quiz.course_id is not None:
        return is_student_enrolled_in_course(db, student.id, quiz.course_id)
    return True


def _effective_student_assignment(db: Session, quiz: Quiz, user: User) -> tuple[Optional[datetime], int]:
    """Resolves effective due_at and max_attempts across matching course/group assignments."""
    eff_due = _ensure_aware(quiz.due_at)
    eff_max = int(quiz.max_attempts or 1)
    assignments = db.query(QuizAssignment).filter(QuizAssignment.quiz_id == quiz.id).all()
    matching = []
    for a in assignments:
        if user.role in ("admin", "teacher"):
            matching.append(a)
            continue
        if a.course_id and is_student_enrolled_in_course(db, user.id, a.course_id):
            matching.append(a)
            continue
        if a.group_id:
            gm = (
                db.query(GroupMember)
                .filter(
                    GroupMember.group_id == a.group_id,
                    GroupMember.user_id == user.id,
                    GroupMember.status == "active",
                )
                .first()
            )
            if gm:
                matching.append(a)
    if matching:
        eff_max = max(int(a.max_attempts or quiz.max_attempts or 1) for a in matching)
        assign_dues = [_ensure_aware(a.due_at) for a in matching if a.due_at is not None]
        if assign_dues:
            eff_due = max(assign_dues)
    return eff_due, max(1, eff_max)


def _serialize_student_quiz(db: Session, quiz: Quiz, viewer: User) -> QuizResponse:
    base = QuizResponse.model_validate(quiz)
    course = quiz.course or (db.query(Course).filter(Course.id == quiz.course_id).first() if quiz.course_id else None)
    creator = quiz.creator or (
        db.query(User).filter(User.id == quiz.created_by_teacher_id).first() if quiz.created_by_teacher_id else None
    )
    eff_due, eff_max = _effective_student_assignment(db, quiz, viewer)
    my_attempts = (
        db.query(QuizAttempt)
        .filter(QuizAttempt.quiz_id == quiz.id, QuizAttempt.student_id == viewer.id)
        .order_by(QuizAttempt.id.desc())
        .all()
    )
    latest = my_attempts[0] if my_attempts else None
    is_past_due = bool(eff_due and _utc_now() > eff_due)
    attempts_used = len(my_attempts)
    can_attempt = (
        len(quiz.questions) > 0
        and not is_past_due
        and (viewer.role != "student" or attempts_used < eff_max)
    )
    return base.model_copy(
        update={
            "course_title": course.title if course else None,
            "teacher_name": creator.full_name if creator else None,
            "due_at": eff_due,
            "max_attempts": eff_max,
            "attempts_used": attempts_used,
            "effective_max_attempts": eff_max,
            "effective_due_at": eff_due,
            "last_attempt_id": latest.id if latest else None,
            "last_attempt_status": latest.status if latest else None,
            "last_attempt_percentage": latest.percentage if latest else None,
            "can_attempt": can_attempt,
        }
    )


def _serialize_teacher_quiz(db: Session, quiz: Quiz) -> TeacherQuizResponse:
    base = TeacherQuizResponse.model_validate(quiz)
    course = quiz.course or (db.query(Course).filter(Course.id == quiz.course_id).first() if quiz.course_id else None)
    attempts = db.query(QuizAttempt).filter(QuizAttempt.quiz_id == quiz.id).all()
    pending_reviews = sum(1 for a in attempts if a.status == "needs_review")
    assignments = db.query(QuizAssignment).filter(QuizAssignment.quiz_id == quiz.id).all()
    targets: List[str] = []
    for a in assignments:
        parts = []
        if a.course_id:
            c = a.course or db.query(Course).filter(Course.id == a.course_id).first()
            parts.append(c.title if c else f"Course #{a.course_id}")
        if a.group_id:
            g = a.group or db.query(StudyGroup).filter(StudyGroup.id == a.group_id).first()
            parts.append(f"Group: {g.name}" if g else f"Group #{a.group_id}")
        if parts:
            label = " • ".join(parts)
            if label not in targets:
                targets.append(label)
    return base.model_copy(
        update={
            "course_title": course.title if course else None,
            "submissions_count": len(attempts),
            "pending_reviews_count": pending_reviews,
            "assigned_targets_summary": targets,
        }
    )


def _serialize_attempt(db: Session, attempt: QuizAttempt, *, include_answers: bool) -> QuizAttemptResponse:
    stu = attempt.student or db.query(User).filter(User.id == attempt.student_id).first()
    quiz = attempt.quiz or db.query(Quiz).filter(Quiz.id == attempt.quiz_id).first()
    course = (quiz.course or db.query(Course).filter(Course.id == quiz.course_id).first()) if (quiz and quiz.course_id) else None
    show_answers = bool(quiz.show_answers_after_submit) if quiz else True

    ans_details: List[QuizAttemptAnswerDetail] = []
    if include_answers:
        for ans in attempt.answers:
            q = ans.question or db.query(QuizQuestion).filter(QuizQuestion.id == ans.question_id).first()
            corr_text = q.correct_answer_text if (q and show_answers) else None
            if q and show_answers and not corr_text and q.options:
                corr_opts = [o.option_text for o in q.options if o.is_correct]
                corr_text = ", ".join(corr_opts) if corr_opts else None
            ans_details.append(
                QuizAttemptAnswerDetail(
                    id=ans.id,
                    question_id=ans.question_id,
                    question_text=q.question_text if q else None,
                    question_type=q.question_type if q else None,
                    selected_option_id=ans.selected_option_id,
                    text_answer=ans.text_answer,
                    marks_obtained=ans.marks_obtained,
                    max_marks=q.marks if q else 1.0,
                    is_correct=ans.is_correct,
                    needs_manual_review=bool(ans.needs_manual_review),
                    teacher_comment=ans.teacher_comment,
                    explanation=q.explanation if (q and show_answers) else None,
                    correct_answer_text=corr_text,
                )
            )

    return QuizAttemptResponse(
        id=attempt.id,
        quiz_id=attempt.quiz_id,
        quiz_title=quiz.title if quiz else None,
        course_title=course.title if course else None,
        student_id=attempt.student_id,
        student_name=stu.full_name if stu else None,
        status=attempt.status,
        started_at=attempt.started_at,
        submitted_at=attempt.submitted_at,
        score=attempt.score,
        max_score=attempt.max_score,
        percentage=attempt.percentage,
        is_passed=attempt.is_passed,
        teacher_feedback=attempt.teacher_feedback,
        answers=ans_details,
    )


def _add_questions_to_quiz(db: Session, quiz: Quiz, questions_in: List[QuizQuestionCreate], *, is_ai: bool = False) -> None:
    for idx, q_in in enumerate(questions_in, start=1):
        qtype = (q_in.question_type or "single_choice").strip().lower()
        if qtype not in ("single_choice", "multiple_choice", "true_false", "short_answer"):
            qtype = "single_choice"
        q_row = QuizQuestion(
            quiz_id=quiz.id,
            question_text=q_in.question_text.strip(),
            question_type=qtype,
            marks=q_in.marks,
            explanation=q_in.explanation,
            correct_answer_text=q_in.correct_answer_text,
            source_reference=q_in.source_reference,
            is_ai_generated=is_ai,
            order=q_in.order or idx,
        )
        db.add(q_row)
        db.flush()

        if qtype == "true_false" and not q_in.options:
            corr = (q_in.correct_answer_text or "True").strip().lower() == "true"
            db.add(QuizOption(question_id=q_row.id, option_text="True", is_correct=corr))
            db.add(QuizOption(question_id=q_row.id, option_text="False", is_correct=not corr))
        else:
            for opt in q_in.options:
                db.add(
                    QuizOption(
                        question_id=q_row.id,
                        option_text=opt.option_text.strip(),
                        is_correct=bool(opt.is_correct),
                    )
                )


def _extract_json_payload(raw_text: str) -> Dict[str, Any]:
    cleaned = raw_text.strip()
    fence = re.search(r"```(?:json)?\s*([\s\S]*?)```", cleaned, re.IGNORECASE)
    if fence:
        cleaned = fence.group(1).strip()
    start = cleaned.find("{")
    end = cleaned.rfind("}")
    if start != -1 and end != -1 and end > start:
        cleaned = cleaned[start : end + 1]
    parsed = json.loads(cleaned)
    if not isinstance(parsed, dict) or not isinstance(parsed.get("questions"), list):
        raise ValueError("AI output did not contain a valid 'questions' JSON list.")
    return parsed


@router.get("/", response_model=List[QuizResponse])
def get_quizzes(
    course_id: Optional[int] = None,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    query = db.query(Quiz).filter(Quiz.is_published == True, Quiz.deleted_at.is_(None))
    if course_id is not None:
        query = query.filter(Quiz.course_id == course_id)
    quizzes = query.order_by(Quiz.id.desc()).all()
    if current_user.role == "admin":
        visible = quizzes
    elif current_user.role == "teacher" and is_teacher_approved(current_user):
        assigned = set(get_teacher_assigned_course_ids(db, current_user.id))
        visible = [
            q for q in quizzes
            if q.created_by_teacher_id == current_user.id or q.course_id is None or q.course_id in assigned
        ]
    else:
        visible = [q for q in quizzes if _can_student_access_quiz(db, q, current_user)]
    return [_serialize_student_quiz(db, q, current_user) for q in visible]


@router.get("/teacher/mine", response_model=List[TeacherQuizResponse])
def get_teacher_quizzes(
    course_id: Optional[int] = None,
    status_filter: Optional[str] = None,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_approved_teacher_or_admin),
):
    query = db.query(Quiz).filter(Quiz.deleted_at.is_(None))
    if current_user.role != "admin":
        assigned = get_teacher_assigned_course_ids(db, current_user.id)
        if assigned:
            query = query.filter(or_(Quiz.created_by_teacher_id == current_user.id, Quiz.course_id.in_(assigned)))
        else:
            query = query.filter(Quiz.created_by_teacher_id == current_user.id)
    if course_id is not None:
        query = query.filter(Quiz.course_id == course_id)
    if status_filter and status_filter != "all":
        query = query.filter(Quiz.status == status_filter)
    rows = query.order_by(Quiz.id.desc()).all()
    return [_serialize_teacher_quiz(db, q) for q in rows]


@router.get("/teacher/grading-queue", response_model=List[QuizAttemptResponse])
def get_teacher_grading_queue(
    status_filter: Optional[str] = None,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_approved_teacher_or_admin),
):
    quiz_q = db.query(Quiz.id).filter(Quiz.deleted_at.is_(None))
    if current_user.role != "admin":
        assigned = get_teacher_assigned_course_ids(db, current_user.id)
        if assigned:
            quiz_q = quiz_q.filter(or_(Quiz.created_by_teacher_id == current_user.id, Quiz.course_id.in_(assigned)))
        else:
            quiz_q = quiz_q.filter(Quiz.created_by_teacher_id == current_user.id)
    quiz_ids = [r[0] for r in quiz_q.all()]
    if not quiz_ids:
        return []
    att_q = db.query(QuizAttempt).filter(QuizAttempt.quiz_id.in_(quiz_ids))
    if status_filter and status_filter != "all":
        att_q = att_q.filter(QuizAttempt.status == status_filter)
    rows = att_q.order_by(QuizAttempt.id.desc()).limit(100).all()
    rows.sort(key=lambda a: (0 if a.status == "needs_review" else 1, -(a.id or 0)))
    return [_serialize_attempt(db, a, include_answers=True) for a in rows]


@router.get("/my-attempts", response_model=List[QuizAttemptResponse])
def get_my_quiz_attempts(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    attempts = (
        db.query(QuizAttempt)
        .filter(QuizAttempt.student_id == current_user.id)
        .order_by(QuizAttempt.id.desc())
        .all()
    )
    return [_serialize_attempt(db, a, include_answers=True) for a in attempts]


@router.post("/", response_model=TeacherQuizResponse, status_code=status.HTTP_201_CREATED)
def create_manual_quiz_draft(
    payload: QuizCreateRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_approved_teacher_or_admin),
):
    if payload.course_id is not None:
        require_course_teacher_or_admin(db, payload.course_id, current_user)
    if any(x is not None for x in (payload.curriculum_subject_id, payload.curriculum_unit_id, payload.curriculum_lesson_id)):
        if current_user.role != "admin":
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Only administrators can attach quizzes directly to official curriculum subjects/units.",
            )

    quiz = Quiz(
        course_id=payload.course_id,
        curriculum_subject_id=payload.curriculum_subject_id,
        curriculum_unit_id=payload.curriculum_unit_id,
        curriculum_lesson_id=payload.curriculum_lesson_id,
        created_by_teacher_id=current_user.id,
        title=payload.title.strip(),
        instructions=payload.instructions,
        topic=payload.topic,
        grade_level=payload.grade_level,
        difficulty=payload.difficulty,
        language=payload.language,
        source_reference=payload.source_reference,
        status="draft",
        is_published=False,
        is_ai_generated=False,
        version_number=1,
        time_limit_minutes=payload.time_limit_minutes,
        pass_percentage=payload.pass_percentage,
        max_attempts=payload.max_attempts,
        due_at=payload.due_at,
        show_answers_after_submit=payload.show_answers_after_submit,
    )
    db.add(quiz)
    db.flush()
    _add_questions_to_quiz(db, quiz, payload.questions, is_ai=False)
    db.flush()
    db.add(
        QuizVersion(
            quiz_id=quiz.id,
            version_number=1,
            edited_by_id=current_user.id,
            change_summary="Initial manual draft",
            snapshot_json=_quiz_snapshot(quiz),
        )
    )
    db.commit()
    db.refresh(quiz)
    return _serialize_teacher_quiz(db, quiz)


@router.post("/ai-generate", response_model=TeacherQuizResponse, status_code=status.HTTP_201_CREATED)
def generate_ai_quiz_draft(
    payload: AiQuizGenerateRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_approved_teacher_or_admin),
):
    """
    Generates an UNPUBLISHED quiz draft for teacher review & editing.
    Never automatically publishes AI-generated questions.
    """
    course = require_course_teacher_or_admin(db, payload.course_id, current_user)

    source_snippets: List[str] = []
    source_ref_label = f"Course: {course.title}"
    if payload.source_material and payload.source_material.strip():
        source_snippets.append(payload.source_material.strip()[:3500])
    if payload.source_resource_id:
        res = db.query(Resource).filter(Resource.id == payload.source_resource_id).first()
        if res:
            source_ref_label = f"Library Resource: {res.title}"
            fpath = resolve_storage_path(res.stored_file_path) if res.stored_file_path else None
            if fpath:
                try:
                    extracted_text, ext_status = extract_document_text(fpath, res.mime_type or "")
                    if ext_status == "success" and extracted_text.strip():
                        source_snippets.append(extracted_text[:2500])
                except Exception:
                    pass

    allowed_types = ["single_choice"]
    if payload.include_true_false:
        allowed_types.append("true_false")
    if payload.include_short_answer:
        allowed_types.append("short_answer")

    system_prompt = (
        "You are an expert Ethiopian curriculum assessment author for SmartLearn AI. "
        "Output ONLY valid JSON matching this schema:\n"
        '{"title": "...", "instructions": "...", "questions": ['
        '{"question_text": "...", "question_type": "single_choice|true_false|short_answer", '
        '"marks": 2.0, "explanation": "...", "correct_answer_text": "...", "source_reference": "...", '
        '"options": [{"option_text": "...", "is_correct": true}]}]}\n'
        "Rules: For single_choice provide 4 options with exactly 1 is_correct=true. "
        "For true_false provide True and False options. For short_answer options may be empty [] and provide correct_answer_text."
    )
    user_prompt = (
        f"Course: {course.title}\n"
        f"Topic: {payload.topic}\n"
        f"Grade Level: {payload.grade_level or course.grade_level or course.level}\n"
        f"Difficulty: {payload.difficulty}\n"
        f"Language: {payload.language}\n"
        f"Question Count: {payload.question_count}\n"
        f"Allowed Types: {', '.join(allowed_types)}\n"
        f"Source Material:\n{chr(10).join(source_snippets) if source_snippets else course.description}"
    )

    try:
        provider = get_ai_provider(payload.provider)
        raw_out = provider.generate_response(
            payload.model or "openai/gpt-4o",
            [
                {"role": "system", "content": system_prompt},
                {"role": "user", "content": user_prompt},
            ],
        )
        parsed = _extract_json_payload(raw_out)
    except Exception as exc:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail=f"AI quiz generator is unavailable ({exc}). Teachers can create and edit quizzes manually.",
        )

    questions_to_create: List[QuizQuestionCreate] = []
    for idx, item in enumerate(parsed.get("questions", [])[: payload.question_count], start=1):
        if not isinstance(item, dict) or not item.get("question_text"):
            continue
        opts = []
        for o in item.get("options", []) or []:
            if isinstance(o, dict) and o.get("option_text"):
                opts.append({"option_text": str(o["option_text"]), "is_correct": bool(o.get("is_correct", False))})
        questions_to_create.append(
            QuizQuestionCreate(
                question_text=str(item["question_text"]),
                question_type=str(item.get("question_type") or "single_choice"),
                marks=float(item.get("marks") or 2.0),
                explanation=item.get("explanation"),
                correct_answer_text=item.get("correct_answer_text"),
                source_reference=item.get("source_reference") or source_ref_label,
                order=idx,
                options=opts,
            )
        )

    if not questions_to_create:
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail="AI response did not yield valid questions. Please try again or create manually.",
        )

    quiz = Quiz(
        course_id=course.id,
        created_by_teacher_id=current_user.id,
        title=str(parsed.get("title") or f"{payload.topic} Quiz").strip()[:200],
        instructions=str(parsed.get("instructions") or "Review all questions carefully before submitting."),
        topic=payload.topic.strip(),
        grade_level=payload.grade_level or course.grade_level or course.level,
        difficulty=payload.difficulty,
        language=payload.language,
        source_reference=source_ref_label,
        source_resource_id=payload.source_resource_id,
        status="draft",
        is_published=False,
        is_ai_generated=True,
        version_number=1,
        time_limit_minutes=max(10, payload.question_count * 2),
        pass_percentage=70.0,
        max_attempts=1,
        show_answers_after_submit=True,
    )
    db.add(quiz)
    db.flush()
    _add_questions_to_quiz(db, quiz, questions_to_create, is_ai=True)
    db.flush()
    db.add(
        QuizVersion(
            quiz_id=quiz.id,
            version_number=1,
            edited_by_id=current_user.id,
            change_summary="AI-generated draft (awaiting teacher review)",
            snapshot_json=_quiz_snapshot(quiz),
        )
    )
    record_audit_log(
        db,
        actor=current_user,
        action="quiz.ai_generate",
        target_type="quiz",
        target_id=quiz.id,
        decision="draft",
    )
    db.commit()
    db.refresh(quiz)
    return _serialize_teacher_quiz(db, quiz)


@router.get("/{quiz_id}/teacher-preview", response_model=TeacherQuizResponse)
def get_quiz_teacher_preview(
    quiz_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_approved_teacher_or_admin),
):
    quiz = db.query(Quiz).filter(Quiz.id == quiz_id, Quiz.deleted_at.is_(None)).first()
    if not quiz:
        raise HTTPException(status_code=404, detail="Quiz not found.")
    _require_quiz_teacher_or_admin(db, quiz, current_user)
    return _serialize_teacher_quiz(db, quiz)


@router.put("/{quiz_id}", response_model=TeacherQuizResponse)
def update_quiz_draft_or_questions(
    quiz_id: int,
    payload: QuizUpdateRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_approved_teacher_or_admin),
):
    quiz = db.query(Quiz).filter(Quiz.id == quiz_id, Quiz.deleted_at.is_(None)).first()
    if not quiz:
        raise HTTPException(status_code=404, detail="Quiz not found.")
    _require_quiz_teacher_or_admin(db, quiz, current_user)

    if payload.course_id is not None and payload.course_id != quiz.course_id:
        require_course_teacher_or_admin(db, payload.course_id, current_user)
        quiz.course_id = payload.course_id
    if any(x is not None for x in (payload.curriculum_subject_id, payload.curriculum_unit_id, payload.curriculum_lesson_id)):
        if current_user.role != "admin":
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Only administrators can attach quizzes directly to official curriculum subjects/units.",
            )
        if payload.curriculum_subject_id is not None:
            quiz.curriculum_subject_id = payload.curriculum_subject_id
        if payload.curriculum_unit_id is not None:
            quiz.curriculum_unit_id = payload.curriculum_unit_id
        if payload.curriculum_lesson_id is not None:
            quiz.curriculum_lesson_id = payload.curriculum_lesson_id

    for field in (
        "title",
        "instructions",
        "topic",
        "grade_level",
        "difficulty",
        "language",
        "source_reference",
        "time_limit_minutes",
        "pass_percentage",
        "max_attempts",
        "scheduled_start_at",
        "due_at",
        "show_answers_after_submit",
    ):
        val = getattr(payload, field)
        if val is not None:
            setattr(quiz, field, val)

    if payload.questions is not None:
        has_attempts = db.query(QuizAttempt.id).filter(QuizAttempt.quiz_id == quiz.id).first() is not None
        if has_attempts:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Cannot replace questions after students have submitted attempts. Create a new quiz for revised questions, or update title/deadline settings.",
            )
        for existing_q in list(quiz.questions):
            db.delete(existing_q)
        db.flush()
        _add_questions_to_quiz(db, quiz, payload.questions, is_ai=quiz.is_ai_generated)

    quiz.version_number = (quiz.version_number or 1) + 1
    quiz.updated_at = _utc_now()
    db.flush()
    db.add(
        QuizVersion(
            quiz_id=quiz.id,
            version_number=quiz.version_number,
            edited_by_id=current_user.id,
            change_summary=payload.change_summary or "Teacher edited quiz",
            snapshot_json=_quiz_snapshot(quiz),
        )
    )
    db.commit()
    db.refresh(quiz)
    return _serialize_teacher_quiz(db, quiz)


@router.post("/{quiz_id}/approve", response_model=TeacherQuizResponse)
def approve_and_publish_quiz(
    quiz_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_approved_teacher_or_admin),
):
    quiz = db.query(Quiz).filter(Quiz.id == quiz_id, Quiz.deleted_at.is_(None)).first()
    if not quiz:
        raise HTTPException(status_code=404, detail="Quiz not found.")
    _require_quiz_teacher_or_admin(db, quiz, current_user)
    if not quiz.questions:
        raise HTTPException(status_code=400, detail="Cannot approve a quiz with zero questions.")

    now = _utc_now()
    quiz.status = "published"
    quiz.is_published = True
    quiz.approved_at = now
    quiz.approved_by_id = current_user.id
    quiz.updated_at = now

    record_audit_log(
        db,
        actor=current_user,
        action="quiz.approve_publish",
        target_type="quiz",
        target_id=quiz.id,
        decision="published",
    )
    db.commit()
    db.refresh(quiz)
    return _serialize_teacher_quiz(db, quiz)


@router.post("/{quiz_id}/unpublish", response_model=TeacherQuizResponse)
def unpublish_quiz(
    quiz_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_approved_teacher_or_admin),
):
    quiz = db.query(Quiz).filter(Quiz.id == quiz_id, Quiz.deleted_at.is_(None)).first()
    if not quiz:
        raise HTTPException(status_code=404, detail="Quiz not found.")
    _require_quiz_teacher_or_admin(db, quiz, current_user)
    quiz.is_published = False
    quiz.status = "draft"
    quiz.updated_at = _utc_now()
    record_audit_log(
        db,
        actor=current_user,
        action="quiz.unpublish",
        target_type="quiz",
        target_id=quiz.id,
        decision="draft",
    )
    db.commit()
    db.refresh(quiz)
    return _serialize_teacher_quiz(db, quiz)


@router.delete("/{quiz_id}")
def soft_delete_quiz(
    quiz_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_approved_teacher_or_admin),
):
    quiz = db.query(Quiz).filter(Quiz.id == quiz_id, Quiz.deleted_at.is_(None)).first()
    if not quiz:
        raise HTTPException(status_code=404, detail="Quiz not found.")
    _require_quiz_teacher_or_admin(db, quiz, current_user)
    quiz.is_published = False
    quiz.status = "archived"
    quiz.deleted_at = _utc_now()
    record_audit_log(
        db,
        actor=current_user,
        action="quiz.soft_delete",
        target_type="quiz",
        target_id=quiz.id,
        decision="deleted",
    )
    db.commit()
    return {"deleted": True, "quiz_id": quiz.id}


@router.post("/{quiz_id}/assign", status_code=status.HTTP_201_CREATED)
def assign_quiz_to_course_or_group(
    quiz_id: int,
    payload: QuizAssignRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_approved_teacher_or_admin),
):
    quiz = db.query(Quiz).filter(Quiz.id == quiz_id, Quiz.deleted_at.is_(None)).first()
    if not quiz:
        raise HTTPException(status_code=404, detail="Quiz not found.")
    _require_quiz_teacher_or_admin(db, quiz, current_user)
    if not quiz.is_published:
        raise HTTPException(status_code=400, detail="Quiz must be reviewed and approved before assigning to students.")

    target_course_id = payload.course_id or quiz.course_id
    if target_course_id is None and payload.group_id is None:
        raise HTTPException(status_code=400, detail="Either course_id or group_id is required.")

    student_ids: set[int] = set()
    if target_course_id is not None:
        require_course_teacher_or_admin(db, target_course_id, current_user)
        enrolled = (
            db.query(Enrollment.student_id)
            .filter(Enrollment.course_id == target_course_id, Enrollment.status != "removed")
            .all()
        )
        student_ids.update(r[0] for r in enrolled)

    if payload.group_id is not None:
        grp = db.query(StudyGroup).filter(StudyGroup.id == payload.group_id, StudyGroup.deleted_at.is_(None)).first()
        if not grp:
            raise HTTPException(status_code=404, detail="Study group not found.")
        if current_user.role != "admin" and grp.owner_teacher_id != current_user.id:
            gm = (
                db.query(GroupMember)
                .filter(
                    GroupMember.group_id == grp.id,
                    GroupMember.user_id == current_user.id,
                    GroupMember.status == "active",
                    GroupMember.role.in_(["owner", "co_teacher"]),
                )
                .first()
            )
            if not gm:
                raise HTTPException(status_code=403, detail="Not authorized to assign quizzes to this study group.")
        active_members = [m.user_id for m in grp.members if m.status == "active" and m.user_id != current_user.id]
        student_ids.update(active_members)

    existing_assign = (
        db.query(QuizAssignment)
        .filter(
            QuizAssignment.quiz_id == quiz.id,
            QuizAssignment.course_id == target_course_id,
            QuizAssignment.group_id == payload.group_id,
        )
        .first()
    )
    if existing_assign:
        existing_assign.scheduled_at = payload.scheduled_at or existing_assign.scheduled_at
        existing_assign.due_at = payload.due_at or quiz.due_at or existing_assign.due_at
        existing_assign.max_attempts = payload.max_attempts
        assignment = existing_assign
    else:
        assignment = QuizAssignment(
            quiz_id=quiz.id,
            course_id=target_course_id,
            group_id=payload.group_id,
            assigned_by_id=current_user.id,
            scheduled_at=payload.scheduled_at,
            due_at=payload.due_at or quiz.due_at,
            max_attempts=payload.max_attempts,
        )
        db.add(assignment)

    if payload.due_at is not None:
        quiz.due_at = payload.due_at
    if payload.max_attempts and payload.max_attempts > (quiz.max_attempts or 1):
        quiz.max_attempts = payload.max_attempts
    db.flush()

    if student_ids:
        dispatch_notification(
            db,
            user_ids=student_ids,
            kind="quiz_assigned",
            title=f"New Quiz Assigned: {quiz.title}",
            body=f"{current_user.full_name} assigned '{quiz.title}' ({quiz.time_limit_minutes} mins).",
            sender_id=current_user.id,
            reference_type="quiz",
            reference_id=quiz.id,
            commit=False,
        )

    db.commit()
    db.refresh(assignment)
    return {
        "assignment_id": assignment.id,
        "quiz_id": quiz.id,
        "course_id": assignment.course_id,
        "group_id": assignment.group_id,
        "notified_students": len(student_ids),
    }


@router.get("/{quiz_id}", response_model=QuizResponse)
def get_quiz_detail(
    quiz_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    quiz = db.query(Quiz).filter(Quiz.id == quiz_id, Quiz.deleted_at.is_(None)).first()
    if not quiz:
        raise HTTPException(status_code=404, detail="Quiz not found")
    if current_user.role == "admin":
        return _serialize_student_quiz(db, quiz, current_user)
    if current_user.role == "teacher" and is_teacher_approved(current_user):
        if quiz.created_by_teacher_id == current_user.id or (quiz.course_id and is_teacher_assigned_to_course(db, current_user.id, quiz.course_id)):
            return _serialize_student_quiz(db, quiz, current_user)
    if not _can_student_access_quiz(db, quiz, current_user):
        raise HTTPException(status_code=403, detail="You are not authorized to access this quiz.")
    return _serialize_student_quiz(db, quiz, current_user)


@router.post("/{quiz_id}/submit", response_model=QuizAttemptResponse)
def submit_quiz(
    quiz_id: int,
    submission: QuizSubmission,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    quiz = db.query(Quiz).filter(Quiz.id == quiz_id, Quiz.deleted_at.is_(None)).first()
    if not quiz:
        raise HTTPException(status_code=404, detail="Quiz not found")
    if not quiz.questions:
        raise HTTPException(status_code=400, detail="This quiz has no questions yet.")
    if current_user.role == "student" and not _can_student_access_quiz(db, quiz, current_user):
        raise HTTPException(status_code=403, detail="You are not authorized to attempt this quiz.")

    due, max_att = _effective_student_assignment(db, quiz, current_user)
    if due and _utc_now() > due:
        raise HTTPException(status_code=400, detail="This quiz submission deadline has passed.")

    prior_attempts = db.query(QuizAttempt).filter(
        QuizAttempt.quiz_id == quiz.id,
        QuizAttempt.student_id == current_user.id,
    ).count()
    if current_user.role == "student" and prior_attempts >= max_att:
        raise HTTPException(status_code=400, detail=f"Maximum attempts ({max_att}) reached for this quiz.")

    total_score = 0.0
    max_possible_score = 0.0
    needs_manual_review = False

    attempt = QuizAttempt(
        student_id=current_user.id,
        quiz_id=quiz_id,
        status="submitted",
        started_at=_utc_now(),
        submitted_at=_utc_now(),
    )
    db.add(attempt)
    db.flush()

    submitted_answers_map = {ans.question_id: ans for ans in submission.answers}

    for question in quiz.questions:
        max_possible_score += question.marks
        ans_in = submitted_answers_map.get(question.id)
        marks_obtained = 0.0
        selected_opt_id = None
        text_ans = None
        is_corr: Optional[bool] = None
        q_manual = False

        if ans_in:
            selected_opt_id = ans_in.selected_option_id
            text_ans = ans_in.text_answer

            if question.question_type == "short_answer":
                q_manual = True
                needs_manual_review = True
            elif selected_opt_id:
                correct_option = (
                    db.query(QuizOption)
                    .filter(
                        QuizOption.id == selected_opt_id,
                        QuizOption.question_id == question.id,
                        QuizOption.is_correct == True,
                    )
                    .first()
                )
                is_corr = correct_option is not None
                if correct_option:
                    marks_obtained = question.marks
            else:
                is_corr = False
        elif question.question_type == "short_answer":
            q_manual = True
            needs_manual_review = True
        else:
            is_corr = False

        total_score += marks_obtained

        quiz_ans = QuizAnswer(
            attempt_id=attempt.id,
            question_id=question.id,
            selected_option_id=selected_opt_id,
            text_answer=text_ans,
            marks_obtained=marks_obtained,
            is_correct=is_corr,
            needs_manual_review=q_manual,
        )
        db.add(quiz_ans)

    percentage = round((total_score / max(max_possible_score, 1.0)) * 100, 1)
    is_passed = percentage >= quiz.pass_percentage

    attempt.score = total_score
    attempt.max_score = max_possible_score
    attempt.percentage = percentage
    attempt.is_passed = is_passed
    attempt.status = "needs_review" if needs_manual_review else "graded"

    if is_passed:
        current_user.xp_points = (current_user.xp_points or 0) + 30

    db.commit()
    db.refresh(attempt)
    return _serialize_attempt(db, attempt, include_answers=True)


@router.get("/{quiz_id}/attempts", response_model=List[QuizAttemptResponse])
def list_quiz_attempts(
    quiz_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    quiz = db.query(Quiz).filter(Quiz.id == quiz_id, Quiz.deleted_at.is_(None)).first()
    if not quiz:
        raise HTTPException(status_code=404, detail="Quiz not found.")
    if current_user.role == "student":
        rows = (
            db.query(QuizAttempt)
            .filter(QuizAttempt.quiz_id == quiz_id, QuizAttempt.student_id == current_user.id)
            .order_by(QuizAttempt.id.desc())
            .all()
        )
        return [_serialize_attempt(db, a, include_answers=True) for a in rows]

    _require_quiz_teacher_or_admin(db, quiz, current_user)
    rows = db.query(QuizAttempt).filter(QuizAttempt.quiz_id == quiz_id).order_by(QuizAttempt.id.desc()).all()
    return [_serialize_attempt(db, a, include_answers=True) for a in rows]


@router.get("/attempts/{attempt_id}", response_model=QuizAttemptResponse)
def get_quiz_attempt_detail(
    attempt_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    attempt = db.query(QuizAttempt).filter(QuizAttempt.id == attempt_id).first()
    if not attempt:
        raise HTTPException(status_code=404, detail="Quiz attempt not found.")
    if attempt.student_id != current_user.id:
        quiz = db.query(Quiz).filter(Quiz.id == attempt.quiz_id).first()
        if not quiz:
            raise HTTPException(status_code=404, detail="Quiz not found.")
        _require_quiz_teacher_or_admin(db, quiz, current_user)
    return _serialize_attempt(db, attempt, include_answers=True)


@router.post("/attempts/{attempt_id}/grade", response_model=QuizAttemptResponse)
def grade_quiz_attempt(
    attempt_id: int,
    payload: QuizAttemptGradeRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_approved_teacher_or_admin),
):
    attempt = db.query(QuizAttempt).filter(QuizAttempt.id == attempt_id).first()
    if not attempt:
        raise HTTPException(status_code=404, detail="Quiz attempt not found.")
    quiz = db.query(Quiz).filter(Quiz.id == attempt.quiz_id).first()
    if not quiz:
        raise HTTPException(status_code=404, detail="Quiz not found.")
    _require_quiz_teacher_or_admin(db, quiz, current_user)

    grade_map = {g.answer_id: g for g in payload.grades}
    total_score = 0.0
    max_score = 0.0
    for ans in attempt.answers:
        q = ans.question or db.query(QuizQuestion).filter(QuizQuestion.id == ans.question_id).first()
        q_max = q.marks if q else 1.0
        max_score += q_max
        if ans.id in grade_map:
            g = grade_map[ans.id]
            ans.marks_obtained = min(max(0.0, g.marks_obtained), q_max)
            ans.is_correct = g.is_correct if g.is_correct is not None else (ans.marks_obtained >= q_max * 0.5)
            ans.teacher_comment = g.teacher_comment
            ans.needs_manual_review = False
        total_score += float(ans.marks_obtained or 0.0)

    attempt.score = total_score
    attempt.max_score = max_score
    attempt.percentage = round((total_score / max(max_score, 1.0)) * 100, 1)
    attempt.is_passed = attempt.percentage >= quiz.pass_percentage
    attempt.status = "graded"
    attempt.graded_by_id = current_user.id
    attempt.graded_at = _utc_now()
    attempt.teacher_feedback = (
        payload.teacher_feedback if payload.teacher_feedback is not None else payload.overall_feedback
    )

    dispatch_notification(
        db,
        user_ids=[attempt.student_id],
        kind="quiz_graded",
        title=f"Quiz Graded: {quiz.title}",
        body=f"Your submission was reviewed by {current_user.full_name}. Score: {attempt.percentage}%.",
        sender_id=current_user.id,
        reference_type="quiz_attempt",
        reference_id=attempt.id,
        commit=False,
    )
    db.commit()
    db.refresh(attempt)
    return _serialize_attempt(db, attempt, include_answers=True)
