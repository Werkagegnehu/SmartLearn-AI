from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session
from typing import List, Optional
from datetime import datetime
from app.database.session import get_db
from app.models.user import User
from app.models.quiz import Quiz, QuizQuestion, QuizOption, QuizAttempt, QuizAnswer
from app.schemas.quiz import QuizResponse, QuizSubmission, QuizAttemptResponse
from app.api.deps import get_current_user

router = APIRouter()

@router.get("/", response_model=List[QuizResponse])
def get_quizzes(course_id: Optional[int] = None, db: Session = Depends(get_db)):
    query = db.query(Quiz).filter(Quiz.is_published == True)
    if course_id:
        query = query.filter(Quiz.course_id == course_id)
    return query.all()

@router.get("/{quiz_id}", response_model=QuizResponse)
def get_quiz_detail(quiz_id: int, db: Session = Depends(get_db)):
    quiz = db.query(Quiz).filter(Quiz.id == quiz_id).first()
    if not quiz:
        raise HTTPException(status_code=404, detail="Quiz not found")
    return quiz

@router.post("/{quiz_id}/submit", response_model=QuizAttemptResponse)
def submit_quiz(
    quiz_id: int,
    submission: QuizSubmission,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    quiz = db.query(Quiz).filter(Quiz.id == quiz_id).first()
    if not quiz:
        raise HTTPException(status_code=404, detail="Quiz not found")

    total_score = 0.0
    max_possible_score = 0.0

    attempt = QuizAttempt(
        student_id=current_user.id,
        quiz_id=quiz_id,
        started_at=datetime.utcnow(),
        submitted_at=datetime.utcnow()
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

        if ans_in:
            selected_opt_id = ans_in.selected_option_id
            text_ans = ans_in.text_answer

            if selected_opt_id:
                correct_option = db.query(QuizOption).filter(
                    QuizOption.id == selected_opt_id,
                    QuizOption.question_id == question.id,
                    QuizOption.is_correct == True
                ).first()
                if correct_option:
                    marks_obtained = question.marks

        total_score += marks_obtained

        quiz_ans = QuizAnswer(
            attempt_id=attempt.id,
            question_id=question.id,
            selected_option_id=selected_opt_id,
            text_answer=text_ans,
            marks_obtained=marks_obtained
        )
        db.add(quiz_ans)

    percentage = round((total_score / max(max_possible_score, 1.0)) * 100, 1)
    is_passed = percentage >= quiz.pass_percentage

    attempt.score = total_score
    attempt.max_score = max_possible_score
    attempt.percentage = percentage
    attempt.is_passed = is_passed

    db.commit()
    db.refresh(attempt)
    return attempt
