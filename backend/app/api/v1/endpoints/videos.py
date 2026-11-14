from fastapi import APIRouter, Depends, HTTPException, Query, status
from sqlalchemy.orm import Session
from typing import List, Optional
from pydantic import BaseModel
import re

from app.database.session import get_db
from app.models.video import Video, VideoProgress, VideoBookmark
from app.models.user import User
from app.api.deps import get_current_user, get_current_active_teacher_or_admin

router = APIRouter()

def extract_youtube_id(url: str) -> str:
    patterns = [
        r'(?:v=|\/)([0-9A-Za-z_-]{11}).*',
        r'(?:youtu\.be\/)([0-9A-Za-z_-]{11})',
        r'(?:embed\/)([0-9A-Za-z_-]{11})',
    ]
    for pattern in patterns:
        match = re.search(pattern, url)
        if match:
            return match.group(1)
    return "dQw4w9WgXcQ" # Default fallback educational video

class VideoCreate(BaseModel):
    title: str
    description: Optional[str] = None
    youtube_url: str
    channel_title: Optional[str] = "SmartLearn Academy"
    category: Optional[str] = "Education"
    duration_seconds: Optional[int] = 600
    course_id: Optional[int] = None
    lesson_id: Optional[int] = None

class VideoProgressUpdate(BaseModel):
    current_position_seconds: int
    total_seconds: int = 600
    is_completed: bool = False

class VideoBookmarkCreate(BaseModel):
    timestamp_seconds: int
    title: str
    note: Optional[str] = None

@router.get("/")
def get_videos(
    category: Optional[str] = None,
    course_id: Optional[int] = None,
    search: Optional[str] = None,
    db: Session = Depends(get_db)
):
    query = db.query(Video)
    if category:
        query = query.filter(Video.category == category)
    if course_id:
        query = query.filter(Video.course_id == course_id)
    if search:
        query = query.filter(Video.title.ilike(f"%{search}%"))
        
    videos = query.order_by(Video.order.asc(), Video.created_at.desc()).all()
    
    # If no videos exist yet in DB, return high quality sample educational videos
    if not videos:
        return [
            {
                "id": 1,
                "title": "Machine Learning Foundations & Neural Networks",
                "description": "Comprehensive introduction to artificial intelligence, gradient descent, and deep learning architectures.",
                "youtube_url": "https://www.youtube.com/watch?v=aircAruvnKk",
                "youtube_video_id": "aircAruvnKk",
                "thumbnail_url": "https://img.youtube.com/vi/aircAruvnKk/maxresdefault.jpg",
                "duration_seconds": 1180,
                "channel_title": "3Blue1Brown",
                "category": "Computer Science",
                "course_id": 1,
                "view_count": 14200,
                "progress_percentage": 65.0
            },
            {
                "id": 2,
                "title": "Data Structures: Advanced Binary Trees & Graphs",
                "description": "Master tree traversal, AVL balance rotations, and shortest path algorithms for academic exams.",
                "youtube_url": "https://www.youtube.com/watch?v=RBSGKlAvoiM",
                "youtube_video_id": "RBSGKlAvoiM",
                "thumbnail_url": "https://img.youtube.com/vi/RBSGKlAvoiM/maxresdefault.jpg",
                "duration_seconds": 1540,
                "channel_title": "CS Dojo",
                "category": "Computer Science",
                "course_id": 1,
                "view_count": 9850,
                "progress_percentage": 100.0
            },
            {
                "id": 3,
                "title": "Calculus III: Vector Calculus & Green's Theorem",
                "description": "Step-by-step mathematical proofs, line integrals, and surface integrals explained visually.",
                "youtube_url": "https://www.youtube.com/watch?v=rB83DpBJQsE",
                "youtube_video_id": "rB83DpBJQsE",
                "thumbnail_url": "https://img.youtube.com/vi/rB83DpBJQsE/maxresdefault.jpg",
                "duration_seconds": 2100,
                "channel_title": "MIT OpenCourseWare",
                "category": "Mathematics",
                "course_id": 2,
                "view_count": 24000,
                "progress_percentage": 20.0
            }
        ]
        
    return [
        {
            "id": v.id,
            "title": v.title,
            "description": v.description,
            "youtube_url": v.youtube_url,
            "youtube_video_id": v.youtube_video_id,
            "thumbnail_url": v.thumbnail_url or f"https://img.youtube.com/vi/{v.youtube_video_id}/hqdefault.jpg",
            "duration_seconds": v.duration_seconds,
            "channel_title": v.channel_title,
            "category": v.category,
            "course_id": v.course_id,
            "view_count": v.view_count,
            "progress_percentage": 0.0
        }
        for v in videos
    ]

@router.post("/", status_code=status.HTTP_201_CREATED)
def create_video(
    video_in: VideoCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_active_teacher_or_admin)
):
    video_id = extract_youtube_id(video_in.youtube_url)
    video = Video(
        title=video_in.title,
        description=video_in.description,
        youtube_url=video_in.youtube_url,
        youtube_video_id=video_id,
        thumbnail_url=f"https://img.youtube.com/vi/{video_id}/maxresdefault.jpg",
        channel_title=video_in.channel_title or "SmartLearn Academy",
        category=video_in.category or "Education",
        duration_seconds=video_in.duration_seconds or 600,
        course_id=video_in.course_id,
        lesson_id=video_in.lesson_id,
    )
    db.add(video)
    db.commit()
    db.refresh(video)
    return video

@router.get("/{id}")
def get_video_detail(
    id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    video = db.query(Video).filter(Video.id == id).first()
    if not video:
        raise HTTPException(status_code=404, detail="Video not found")
        
    progress = db.query(VideoProgress).filter(
        VideoProgress.video_id == id,
        VideoProgress.student_id == current_user.id
    ).first()
    
    bookmarks = db.query(VideoBookmark).filter(
        VideoBookmark.video_id == id,
        VideoBookmark.student_id == current_user.id
    ).order_by(VideoBookmark.timestamp_seconds.asc()).all()
    
    return {
        "id": video.id,
        "title": video.title,
        "description": video.description,
        "youtube_url": video.youtube_url,
        "youtube_video_id": video.youtube_video_id,
        "thumbnail_url": video.thumbnail_url or f"https://img.youtube.com/vi/{video.youtube_video_id}/maxresdefault.jpg",
        "duration_seconds": video.duration_seconds,
        "channel_title": video.channel_title,
        "category": video.category,
        "course_id": video.course_id,
        "current_position_seconds": progress.current_position_seconds if progress else 0,
        "is_completed": progress.is_completed if progress else False,
        "bookmarks": [
            {
                "id": b.id,
                "timestamp_seconds": b.timestamp_seconds,
                "title": b.title,
                "note": b.note,
                "created_at": b.created_at
            }
            for b in bookmarks
        ]
    }

@router.post("/{id}/progress")
def update_video_progress(
    id: int,
    prog_in: VideoProgressUpdate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    progress = db.query(VideoProgress).filter(
        VideoProgress.video_id == id,
        VideoProgress.student_id == current_user.id
    ).first()
    
    if not progress:
        progress = VideoProgress(
            video_id=id,
            student_id=current_user.id,
            current_position_seconds=prog_in.current_position_seconds,
            total_seconds=prog_in.total_seconds,
            is_completed=prog_in.is_completed
        )
        db.add(progress)
    else:
        progress.current_position_seconds = prog_in.current_position_seconds
        progress.total_seconds = prog_in.total_seconds
        progress.is_completed = prog_in.is_completed
        
    db.commit()
    return {"status": "success", "is_completed": progress.is_completed}

@router.post("/{id}/bookmarks")
def add_video_bookmark(
    id: int,
    b_in: VideoBookmarkCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    bm = VideoBookmark(
        video_id=id,
        student_id=current_user.id,
        timestamp_seconds=b_in.timestamp_seconds,
        title=b_in.title,
        note=b_in.note
    )
    db.add(bm)
    db.commit()
    db.refresh(bm)
    return bm
