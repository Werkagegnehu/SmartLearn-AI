from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session
from typing import List
from datetime import datetime, timedelta
from app.database.session import get_db
from app.models.user import User
from app.models.study import StudyTask, FlashcardDeck, Flashcard
from app.schemas.study import (
    StudyTaskCreate, StudyTaskResponse,
    FlashcardDeckCreate, FlashcardDeckResponse,
    FlashcardCreate, FlashcardResponse, FlashcardReviewSubmit
)
from app.api.deps import get_current_user

router = APIRouter()

# ----------------- Study Tasks (Planner) ----------------- #
@router.get("/tasks", response_model=List[StudyTaskResponse])
def get_tasks(db: Session = Depends(get_db), current_user: User = Depends(get_current_user)):
    return db.query(StudyTask).filter(StudyTask.student_id == current_user.id).order_by(StudyTask.due_date.asc()).all()

@router.post("/tasks", response_model=StudyTaskResponse, status_code=status.HTTP_201_CREATED)
def create_task(task_in: StudyTaskCreate, db: Session = Depends(get_db), current_user: User = Depends(get_current_user)):
    task = StudyTask(
        student_id=current_user.id,
        title=task_in.title,
        description=task_in.description,
        due_date=task_in.due_date,
        priority=task_in.priority
    )
    db.add(task)
    db.commit()
    db.refresh(task)
    return task

@router.put("/tasks/{task_id}/complete", response_model=StudyTaskResponse)
def complete_task(task_id: int, db: Session = Depends(get_db), current_user: User = Depends(get_current_user)):
    task = db.query(StudyTask).filter(StudyTask.id == task_id, StudyTask.student_id == current_user.id).first()
    if not task:
        raise HTTPException(status_code=404, detail="Task not found")

    task.is_completed = True
    db.commit()
    db.refresh(task)
    return task

# ----------------- Flashcards & Spaced Repetition ----------------- #
@router.get("/decks", response_model=List[FlashcardDeckResponse])
def get_decks(db: Session = Depends(get_db), current_user: User = Depends(get_current_user)):
    return db.query(FlashcardDeck).filter(FlashcardDeck.student_id == current_user.id).all()

@router.post("/decks", response_model=FlashcardDeckResponse, status_code=status.HTTP_201_CREATED)
def create_deck(deck_in: FlashcardDeckCreate, db: Session = Depends(get_db), current_user: User = Depends(get_current_user)):
    deck = FlashcardDeck(student_id=current_user.id, title=deck_in.title, description=deck_in.description)
    db.add(deck)
    db.commit()
    db.refresh(deck)
    return deck

@router.post("/flashcards", response_model=FlashcardResponse, status_code=status.HTTP_201_CREATED)
def create_flashcard(card_in: FlashcardCreate, db: Session = Depends(get_db), current_user: User = Depends(get_current_user)):
    deck = db.query(FlashcardDeck).filter(FlashcardDeck.id == card_in.deck_id, FlashcardDeck.student_id == current_user.id).first()
    if not deck:
        raise HTTPException(status_code=404, detail="Deck not found")

    card = Flashcard(
        deck_id=card_in.deck_id,
        front_content=card_in.front_content,
        back_content=card_in.back_content
    )
    db.add(card)
    db.commit()
    db.refresh(card)
    return card

@router.post("/flashcards/{card_id}/review", response_model=FlashcardResponse)
def review_flashcard(card_id: int, review_in: FlashcardReviewSubmit, db: Session = Depends(get_db), current_user: User = Depends(get_current_user)):
    card = db.query(Flashcard).join(FlashcardDeck).filter(
        Flashcard.id == card_id,
        FlashcardDeck.student_id == current_user.id
    ).first()

    if not card:
        raise HTTPException(status_code=404, detail="Flashcard not found")

    q = review_in.quality

    # SM-2 Spaced Repetition Algorithm Implementation
    if q >= 3:
        if card.repetitions == 0:
            card.interval_days = 1
        elif card.repetitions == 1:
            card.interval_days = 6
        else:
            card.interval_days = int(round(card.interval_days * card.ease_factor))
        card.repetitions += 1
    else:
        card.repetitions = 0
        card.interval_days = 1

    card.ease_factor = card.ease_factor + (0.1 - (5 - q) * (0.08 + (5 - q) * 0.02))
    if card.ease_factor < 1.3:
        card.ease_factor = 1.3

    card.next_review_date = datetime.utcnow() + timedelta(days=card.interval_days)

    db.commit()
    db.refresh(card)
    return card
