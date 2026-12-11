from fastapi import APIRouter
from app.api.v1.endpoints import (
    auth,
    users,
    teachers,
    admin,
    courses,
    documents,
    quizzes,
    academic,
    ai,
    rag,
    study,
    videos,
    analytics,
    curriculum,
    library,
    messages,
    groups,
    calls,
)

api_router = APIRouter()
api_router.include_router(auth.router, prefix="/auth", tags=["Authentication"])
api_router.include_router(teachers.router, prefix="/teachers", tags=["Teacher Verification & Profiles"])
api_router.include_router(admin.router, prefix="/admin", tags=["Admin Governance"])
api_router.include_router(curriculum.router, prefix="/curriculum", tags=["Ethiopian Academic Curriculum"])
api_router.include_router(library.router, prefix="/library", tags=["Hierarchical Library & Resources"])
api_router.include_router(users.router, prefix="/users", tags=["Users"])
api_router.include_router(courses.router, prefix="/courses", tags=["Courses"])
api_router.include_router(messages.router, prefix="/messages", tags=["Student & Teacher Connect"])
api_router.include_router(groups.router, prefix="/groups", tags=["Private Study Groups"])
api_router.include_router(calls.router, prefix="/calls", tags=["WebRTC Video & Audio Calls"])
api_router.include_router(documents.router, prefix="/documents", tags=["Documents & Library"])
api_router.include_router(videos.router, prefix="/videos", tags=["Videos & YouTube Learning"])
api_router.include_router(quizzes.router, prefix="/quizzes", tags=["Quizzes & Exams"])
api_router.include_router(academic.router, prefix="/academic", tags=["Academic & GPA"])
api_router.include_router(ai.router, prefix="/ai", tags=["AI Assistant Center"])
api_router.include_router(rag.router, prefix="/rag", tags=["RAG & Vector Search"])
api_router.include_router(study.router, prefix="/study", tags=["Study Planner & Flashcards"])
api_router.include_router(analytics.router, prefix="/analytics", tags=["Learning Analytics & Track"])
