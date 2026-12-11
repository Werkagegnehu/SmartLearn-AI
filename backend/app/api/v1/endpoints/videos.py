import os
import re
import uuid
from datetime import datetime, timedelta, timezone
from typing import Any, Dict, List, Optional
from urllib.parse import parse_qs, urlparse

import requests
from fastapi import APIRouter, Depends, File, Form, HTTPException, Query, Request, UploadFile, status
from fastapi.responses import StreamingResponse
from fastapi.security import OAuth2PasswordBearer
from pydantic import BaseModel
from sqlalchemy import func, or_
from sqlalchemy.orm import Session, joinedload

from app.ai.factory import get_ai_provider
from app.api.deps import (
    get_current_active_admin,
    get_current_user,
    is_student_enrolled_in_course,
    is_teacher_approved,
    is_teacher_assigned_to_course,
)
from app.core.config import settings
from app.database.session import get_db
from app.models.curriculum import Institution
from app.models.library import AcademicYear, Course, Department, EducationLevel, Faculty, Grade, Semester, Stream, Subject
from app.models.user import User
from app.models.video import (
    Video,
    VideoBookmark,
    VideoDownloadPermission,
    VideoProgress,
    VideoSource,
    VideoSourceType,
)
from app.schemas.video import (
    VideoAskAiRequest,
    VideoAskAiResponse,
    VideoBookmarkResponse,
    VideoFavoriteRequest,
    VideoLessonBulkImportRequest,
    VideoLessonCreateRequest,
    VideoLessonUpdateRequest,
    VideoPlaybackResponse,
    VideoProgressResponse,
    VideoSourceCreateRequest,
    VideoSourceResponse,
    VideoUrlValidateRequest,
    VideoUrlValidateResponse,
)
from app.services.audit_service import record_audit_log
from app.services.library_storage import validate_safe_external_url
from app.services.security import JWTError, jwt

router = APIRouter()
_optional_oauth2 = OAuth2PasswordBearer(tokenUrl=f"{settings.API_V1_STR}/auth/login", auto_error=False)

BACKEND_APP_DIR = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
PRIVATE_VIDEO_DIR = os.path.join(BACKEND_APP_DIR, "private_uploads", "videos")
os.makedirs(PRIVATE_VIDEO_DIR, exist_ok=True)

ALLOWED_VIDEO_EXTENSIONS = {".mp4", ".m4v", ".webm", ".mov"}
EXTENSION_TO_MIME = {
    ".mp4": "video/mp4",
    ".m4v": "video/mp4",
    ".webm": "video/webm",
    ".mov": "video/quicktime",
}
SAFE_STORED_VIDEO_RE = re.compile(r"^[0-9a-fA-F-]{16,64}\.(mp4|m4v|webm|mov)$")
MAX_BACKEND_VIDEO_BYTES = 500 * 1024 * 1024  # 500 MB


def get_optional_current_user(
    db: Session = Depends(get_db),
    token: Optional[str] = Depends(_optional_oauth2),
) -> Optional[User]:
    if not token:
        return None
    try:
        payload = jwt.decode(token, settings.SECRET_KEY, algorithms=[settings.ALGORITHM])
        user_id = payload.get("sub")
        if not user_id:
            return None
        user = db.query(User).filter(User.id == int(user_id), User.deleted_at.is_(None)).first()
        if not user or not user.is_active or getattr(user, "is_suspended", False):
            return None
        return user
    except (JWTError, ValueError, TypeError):
        return None


def extract_youtube_id(url: str) -> Optional[str]:
    if not url:
        return None
    clean_url = url.strip()
    if re.match(r"^[0-9A-Za-z_-]{11}$", clean_url):
        return clean_url

    patterns = [
        r"(?:youtube(?:-nocookie)?\.com\/watch\?(?:.*&)?v=)([0-9A-Za-z_-]{11})(?:[^0-9A-Za-z_-]|$)",
        r"(?:youtu\.be\/)([0-9A-Za-z_-]{11})(?:[?#\/]|$)",
        r"(?:youtube(?:-nocookie)?\.com\/embed\/)([0-9A-Za-z_-]{11})(?:[?#\/]|$)",
        r"(?:youtube(?:-nocookie)?\.com\/shorts\/)([0-9A-Za-z_-]{11})(?:[?#\/]|$)",
        r"(?:youtube(?:-nocookie)?\.com\/live\/)([0-9A-Za-z_-]{11})(?:[?#\/]|$)",
        r"(?:youtube(?:-nocookie)?\.com\/v\/)([0-9A-Za-z_-]{11})(?:[?#\/]|$)",
    ]
    for pattern in patterns:
        match = re.search(pattern, clean_url, re.IGNORECASE)
        if match:
            return match.group(1)
    return None


def extract_youtube_playlist_id(url: str) -> Optional[str]:
    if not url:
        return None
    clean_url = url.strip()
    try:
        parsed = urlparse(clean_url)
        host = (parsed.hostname or "").lower()
        if "youtube" not in host and "youtu.be" not in host:
            return None
        qs = parse_qs(parsed.query)
        list_vals = qs.get("list") or []
        if list_vals:
            candidate = list_vals[0].strip()
            if re.match(r"^[A-Za-z0-9_-]{10,120}$", candidate):
                return candidate
    except Exception:
        return None
    return None


def detect_source_type(
    url: Optional[str],
    video_id: Optional[str] = None,
    media_storage_path: Optional[str] = None,
    explicit_type: Optional[str] = None,
) -> str:
    if media_storage_path or (explicit_type == VideoSourceType.BACKEND_HOSTED.value):
        return VideoSourceType.BACKEND_HOSTED.value
    if extract_youtube_id(url or "") or extract_youtube_id(video_id or ""):
        return VideoSourceType.YOUTUBE.value
    if extract_youtube_playlist_id(url or ""):
        return VideoSourceType.YOUTUBE_PLAYLIST.value
    lower = (url or "").strip().lower().split("?")[0]
    if any(lower.endswith(ext) for ext in (".mp4", ".m4v", ".m3u8", ".webm", ".mkv", ".mov")):
        return VideoSourceType.DIRECT_MEDIA.value
    if explicit_type == VideoSourceType.DIRECT_MEDIA.value and (url or "").strip().startswith(("http://", "https://", "/api/")):
        return VideoSourceType.DIRECT_MEDIA.value
    if (url or "").strip().startswith(("http://", "https://")):
        return VideoSourceType.EXTERNAL_WEBPAGE.value
    return VideoSourceType.INVALID.value


def _normalize_download_permission(raw: Optional[str]) -> str:
    val = (raw or VideoDownloadPermission.NONE.value).strip().lower()
    if val in {
        VideoDownloadPermission.NONE.value,
        VideoDownloadPermission.ENROLLED_STUDENTS.value,
        VideoDownloadPermission.ALL_AUTHENTICATED.value,
    }:
        return val
    return VideoDownloadPermission.NONE.value


def _create_stream_token(user_id: int, video_id: int) -> str:
    payload = {
        "sub": str(user_id),
        "vid": int(video_id),
        "typ": "video_stream",
        "exp": datetime.now(timezone.utc) + timedelta(hours=2),
    }
    return jwt.encode(payload, settings.SECRET_KEY, algorithm=settings.ALGORITHM)


def _can_user_access_video(db: Session, video: Video, user: Optional[User]) -> bool:
    if video.deleted_at is not None:
        return bool(user and user.role == "admin")
    if not video.published:
        if not user:
            return False
        if user.role == "admin":
            return True
        if user.role == "teacher" and video.course_id and is_teacher_approved(user):
            return is_teacher_assigned_to_course(db, user.id, video.course_id)
        return False
    if video.course_id is not None:
        if not user:
            return False
        if user.role == "admin":
            return True
        if user.role == "teacher" and is_teacher_approved(user) and is_teacher_assigned_to_course(db, user.id, video.course_id):
            return True
        return is_student_enrolled_in_course(db, user.id, video.course_id)
    return True


def _can_user_download_video(db: Session, video: Video, user: Optional[User], src_type: str) -> bool:
    if not user or not _can_user_access_video(db, video, user):
        return False
    if src_type not in (VideoSourceType.DIRECT_MEDIA.value, VideoSourceType.BACKEND_HOSTED.value):
        return False
    if not video.is_available:
        return False
    perm = _normalize_download_permission(getattr(video, "download_permission", "none"))
    if user.role == "admin":
        return perm != VideoDownloadPermission.NONE.value or src_type == VideoSourceType.BACKEND_HOSTED.value
    if perm == VideoDownloadPermission.ALL_AUTHENTICATED.value:
        return True
    if perm == VideoDownloadPermission.ENROLLED_STUDENTS.value:
        if video.course_id is not None:
            if user.role == "teacher" and is_teacher_approved(user) and is_teacher_assigned_to_course(db, user.id, video.course_id):
                return True
            return is_student_enrolled_in_course(db, user.id, video.course_id)
        return True
    return False


class VideoProgressUpdate(BaseModel):
    current_position_seconds: int = 0
    total_seconds: Optional[int] = None
    is_completed: bool = False


class VideoBookmarkCreate(BaseModel):
    timestamp_seconds: int = 0
    title: str
    note: Optional[str] = None
    is_favorite: bool = False


def _serialize_video(
    v: Video,
    progress: Optional[VideoProgress] = None,
    *,
    db: Optional[Session] = None,
    current_user: Optional[User] = None,
) -> Dict[str, Any]:
    raw_url = (v.source_url or v.youtube_url or "").strip()
    ext_id = extract_youtube_id(v.external_video_id or v.youtube_video_id or raw_url) or ""
    playlist_id = getattr(v, "playlist_id", None) or extract_youtube_playlist_id(raw_url)
    stored_src_type = getattr(v, "source_type", None)
    media_storage_path = getattr(v, "media_storage_path", None)
    src_type = detect_source_type(raw_url, ext_id, media_storage_path=media_storage_path, explicit_type=stored_src_type)
    if src_type == VideoSourceType.BACKEND_HOSTED.value and not raw_url:
        raw_url = f"{settings.API_V1_STR}/videos/{v.id}/stream"

    resolved_thumb = v.thumbnail_url
    if not resolved_thumb and ext_id:
        resolved_thumb = f"https://img.youtube.com/vi/{ext_id}/hqdefault.jpg"

    dur = v.duration_seconds if (v.duration_seconds is not None and v.duration_seconds > 0) else None
    cur_pos = progress.current_position_seconds if progress else 0
    is_comp = bool(progress.is_completed) if progress else False
    is_fav = bool(progress.is_favorite) if progress else False
    pct = 0.0
    if is_comp:
        pct = 100.0
    elif progress and cur_pos > 0:
        denom = (progress.total_seconds if (progress.total_seconds and progress.total_seconds > 0) else dur) or 0
        if denom > 0:
            pct = round(min(100.0, (cur_pos / denom) * 100.0), 1)
        else:
            pct = 10.0  # Started watching even when total duration is unavailable

    dl_perm = _normalize_download_permission(getattr(v, "download_permission", "none"))
    dl_allowed = bool(db and current_user and _can_user_download_video(db, v, current_user, src_type))

    return {
        "id": v.id,
        "title": v.title,
        "description": v.description,
        "youtube_url": (v.youtube_url or raw_url) if src_type != VideoSourceType.BACKEND_HOSTED.value else f"{settings.API_V1_STR}/videos/{v.id}/stream",
        "source_url": raw_url if src_type != VideoSourceType.BACKEND_HOSTED.value else f"{settings.API_V1_STR}/videos/{v.id}/stream",
        "provider": v.provider or ("youtube" if ext_id or playlist_id else src_type),
        "youtube_video_id": ext_id,
        "external_video_id": ext_id,
        "playlist_id": playlist_id,
        "source_type": src_type,
        "thumbnail_url": resolved_thumb,
        "duration_seconds": dur,
        "channel_title": v.channel_title,
        "category": v.category,
        "grade_level": v.grade.name if v.grade else (v.grade_level or ""),
        "subject": v.library_subject.name if v.library_subject else (v.subject or v.category or "General"),
        "unit_title": v.unit_title or "General",
        "department_name": v.department.name if v.department else v.department_name,
        "language": v.language or "English",
        "source_id": v.source_id,
        "source_name": v.source.name if v.source else None,
        "grade_id": v.grade_id,
        "grade_name": v.grade.name if v.grade else v.grade_level,
        "stream_id": v.stream_id,
        "stream_name": v.stream.name if v.stream else None,
        "subject_id": v.subject_id,
        "subject_name": v.library_subject.name if v.library_subject else v.subject,
        "institution_id": v.institution_id,
        "institution_name": v.institution.name if v.institution else None,
        "faculty_id": v.faculty_id,
        "faculty_name": v.faculty.name if v.faculty else None,
        "department_id": v.department_id,
        "academic_year_id": v.academic_year_id,
        "academic_year_name": v.academic_year.name if v.academic_year else None,
        "semester_id": v.semester_id,
        "semester_name": v.semester.name if v.semester else None,
        "library_course_id": v.library_course_id,
        "course_code": v.library_course.code if v.library_course else None,
        "course_title": v.library_course.title if v.library_course else None,
        "course_id": v.library_course_id or v.course_id,
        "is_verified": bool(v.is_verified if v.is_verified is not None else v.published),
        "published": bool(v.published if v.published is not None else v.is_verified),
        "is_embeddable": bool(v.is_embeddable if v.is_embeddable is not None else True),
        "is_available": bool(v.is_available if v.is_available is not None else True),
        "is_international_reference": bool(v.is_international_reference),
        "has_transcript": bool(v.transcript_text and v.transcript_text.strip()),
        "download_permission": dl_perm,
        "download_allowed": dl_allowed,
        "media_mime_type": getattr(v, "media_mime_type", None),
        "media_file_size": getattr(v, "media_file_size", None),
        "embed_check_status": getattr(v, "embed_check_status", None) or "url_format_only",
        "embed_check_http_status": getattr(v, "embed_check_http_status", None),
        "last_checked_at": getattr(v, "last_checked_at", None),
        "view_count": v.view_count or 0,
        "current_position_seconds": cur_pos,
        "progress_percentage": pct,
        "is_completed": is_comp,
        "is_favorite": is_fav,
        "last_watched_at": progress.last_watched_at if progress else None,
        "created_at": v.created_at,
        "updated_at": v.updated_at,
    }


def _probe_remote_video_url(raw_url: str, *, perform_network_check: bool = True) -> VideoUrlValidateResponse:
    safe_url = validate_safe_external_url(raw_url, block_private_ips=True)
    if not safe_url:
        raise HTTPException(status_code=400, detail="A valid public HTTP/HTTPS URL is required.")

    src_type = detect_source_type(safe_url)
    ext_id = extract_youtube_id(safe_url)
    playlist_id = extract_youtube_playlist_id(safe_url)
    parsed = urlparse(safe_url)
    provider = (
        "youtube"
        if src_type in (VideoSourceType.YOUTUBE.value, VideoSourceType.YOUTUBE_PLAYLIST.value)
        else ("direct_media" if src_type == VideoSourceType.DIRECT_MEDIA.value else parsed.netloc)
    )

    if src_type == VideoSourceType.INVALID.value:
        raise HTTPException(status_code=400, detail="Unsupported or malformed URL.")

    if not perform_network_check:
        return VideoUrlValidateResponse(
            url=safe_url,
            is_safe_public_url=True,
            source_type=src_type,
            provider=provider,
            external_video_id=ext_id,
            playlist_id=playlist_id,
            detected_thumbnail_url=f"https://img.youtube.com/vi/{ext_id}/hqdefault.jpg" if ext_id else None,
            is_embeddable=(src_type in (VideoSourceType.YOUTUBE.value, VideoSourceType.YOUTUBE_PLAYLIST.value, VideoSourceType.DIRECT_MEDIA.value)),
            embed_check_status="url_format_only",
            message="Public URL format validated (SSRF check passed). Live embeddability not yet confirmed.",
        )

    headers = {"User-Agent": "SmartLearnAI/2.0 (Educational Link Verifier)"}
    if src_type == VideoSourceType.YOUTUBE.value and ext_id:
        try:
            r = requests.get(
                "https://www.youtube.com/oembed",
                params={"url": f"https://www.youtube.com/watch?v={ext_id}", "format": "json"},
                headers=headers,
                timeout=8,
            )
            if r.status_code == 200:
                payload = r.json()
                embed_allowed = True
                try:
                    watch_res = requests.get(
                        f"https://www.youtube.com/watch?v={ext_id}",
                        headers=headers,
                        timeout=6,
                    )
                    if '"playableInEmbed":false' in watch_res.text:
                        embed_allowed = False
                except Exception:
                    pass
                return VideoUrlValidateResponse(
                    url=safe_url,
                    is_safe_public_url=True,
                    source_type=src_type,
                    provider="youtube",
                    external_video_id=ext_id,
                    playlist_id=playlist_id,
                    is_reachable=True,
                    http_status_code=200,
                    detected_title=payload.get("title"),
                    detected_author=payload.get("author_name"),
                    detected_thumbnail_url=payload.get("thumbnail_url") or f"https://img.youtube.com/vi/{ext_id}/hqdefault.jpg",
                    is_embeddable=embed_allowed,
                    embed_check_status="oembed_verified" if embed_allowed else "embed_restricted",
                    message=(
                        "YouTube video verified and embeddable via oEmbed."
                        if embed_allowed
                        else "YouTube video exists, but the owner disabled in-app embedding (Watch on YouTube required)."
                    ),
                )
            restricted = r.status_code in (401, 403)
            return VideoUrlValidateResponse(
                url=safe_url,
                is_safe_public_url=True,
                source_type=src_type,
                provider="youtube",
                external_video_id=ext_id,
                playlist_id=playlist_id,
                is_reachable=True if restricted else False,
                http_status_code=r.status_code,
                detected_thumbnail_url=f"https://img.youtube.com/vi/{ext_id}/hqdefault.jpg",
                is_embeddable=False,
                embed_check_status="embed_restricted" if restricted else "unavailable",
                message=(
                    f"YouTube oEmbed returned HTTP {r.status_code}. Embedding is restricted by the owner; Watch on YouTube fallback required."
                    if restricted
                    else f"YouTube video returned HTTP {r.status_code} and may be removed or private."
                ),
            )
        except Exception as exc:
            return VideoUrlValidateResponse(
                url=safe_url,
                is_safe_public_url=True,
                source_type=src_type,
                provider="youtube",
                external_video_id=ext_id,
                playlist_id=playlist_id,
                is_reachable=False,
                detected_thumbnail_url=f"https://img.youtube.com/vi/{ext_id}/hqdefault.jpg",
                is_embeddable=False,
                embed_check_status="probe_failed",
                message=f"Could not verify remote YouTube status: {exc}",
            )

    if src_type == VideoSourceType.YOUTUBE_PLAYLIST.value and playlist_id:
        try:
            r = requests.get(
                "https://www.youtube.com/oembed",
                params={"url": f"https://www.youtube.com/playlist?list={playlist_id}", "format": "json"},
                headers=headers,
                timeout=8,
            )
            ok = r.status_code == 200
            payload = r.json() if ok else {}
            return VideoUrlValidateResponse(
                url=safe_url,
                is_safe_public_url=True,
                source_type=src_type,
                provider="youtube",
                playlist_id=playlist_id,
                is_reachable=ok,
                http_status_code=r.status_code,
                detected_title=payload.get("title"),
                detected_author=payload.get("author_name"),
                detected_thumbnail_url=payload.get("thumbnail_url"),
                is_embeddable=ok,
                embed_check_status="oembed_verified" if ok else "unavailable",
                message="YouTube playlist verified via oEmbed." if ok else f"YouTube playlist returned HTTP {r.status_code}.",
            )
        except Exception as exc:
            return VideoUrlValidateResponse(
                url=safe_url,
                is_safe_public_url=True,
                source_type=src_type,
                provider="youtube",
                playlist_id=playlist_id,
                is_reachable=False,
                is_embeddable=False,
                embed_check_status="probe_failed",
                message=f"Could not verify YouTube playlist: {exc}",
            )

    try:
        r = requests.head(safe_url, headers=headers, timeout=8, allow_redirects=True)
        if r.status_code == 405:
            r = requests.get(
                safe_url,
                headers={**headers, "Range": "bytes=0-1"},
                timeout=8,
                allow_redirects=True,
                stream=True,
            )
        validate_safe_external_url(r.url, block_private_ips=True)
        ctype = (r.headers.get("content-type") or "").lower()
        is_html = "text/html" in ctype
        ok = r.status_code < 400 and not (src_type == VideoSourceType.DIRECT_MEDIA.value and is_html)
        return VideoUrlValidateResponse(
            url=safe_url,
            is_safe_public_url=True,
            source_type=src_type,
            provider=provider,
            external_video_id=ext_id,
            playlist_id=playlist_id,
            is_reachable=ok,
            http_status_code=r.status_code,
            is_embeddable=(src_type == VideoSourceType.DIRECT_MEDIA.value and ok),
            embed_check_status="direct_verified" if (src_type == VideoSourceType.DIRECT_MEDIA.value and ok) else "unavailable",
            message=(
                f"Direct media stream reachable (HTTP {r.status_code}, {ctype or 'unknown MIME'})."
                if ok
                else f"Remote URL returned HTTP {r.status_code} ({ctype or 'HTML/error page'})."
            ),
        )
    except HTTPException:
        raise
    except Exception as exc:
        return VideoUrlValidateResponse(
            url=safe_url,
            is_safe_public_url=True,
            source_type=src_type,
            provider=provider,
            external_video_id=ext_id,
            playlist_id=playlist_id,
            is_reachable=False,
            is_embeddable=False,
            embed_check_status="probe_failed",
            message=f"Remote probe failed: {exc}",
        )


def _apply_taxonomy_fields(db: Session, video: Video, data: Dict[str, Any]) -> None:
    grade_id = data.get("grade_id")
    stream_id = data.get("stream_id")
    subject_id = data.get("subject_id")
    department_id = data.get("department_id")
    library_course_id = data.get("library_course_id")

    if grade_id is not None:
        g = db.query(Grade).filter(Grade.id == grade_id).first()
        if not g:
            raise HTTPException(status_code=404, detail="Target grade not found")
        if g.grade_number in (9, 10) and stream_id is not None:
            raise HTTPException(
                status_code=400,
                detail="High School Grades 9-10 must not use streams.",
            )
        video.grade_id = g.id
        video.grade_level = g.name
        if g.grade_number in (9, 10):
            # High School Grade 9-10 NEVER uses streams
            video.stream_id = None

    if stream_id is not None:
        st = db.query(Stream).filter(Stream.id == stream_id).first()
        if not st:
            raise HTTPException(status_code=404, detail="Target stream not found")
        if video.grade_id:
            g = db.query(Grade).filter(Grade.id == video.grade_id).first()
            if g and g.grade_number in (9, 10):
                raise HTTPException(status_code=400, detail="High School Grades 9-10 must not use streams.")
        video.stream_id = st.id

    if subject_id is not None:
        subj = db.query(Subject).filter(Subject.id == subject_id).first()
        if not subj:
            raise HTTPException(status_code=404, detail="Target subject not found")
        video.subject_id = subj.id
        video.subject = subj.name
        video.category = subj.name
        video.grade_id = subj.grade_id
        if subj.grade:
            video.grade_level = subj.grade.name
        video.stream_id = subj.stream_id

    if library_course_id is not None:
        crs = db.query(Course).filter(Course.id == library_course_id).first()
        if not crs:
            raise HTTPException(status_code=404, detail="Target university course not found")
        video.library_course_id = crs.id
        video.department_id = crs.department_id
        video.academic_year_id = crs.academic_year_id
        video.semester_id = crs.semester_id
        video.grade_level = "University"
        if crs.department:
            video.institution_id = crs.department.institution_id
            video.faculty_id = crs.department.faculty_id
            video.department_name = crs.department.name
    elif department_id is not None:
        dept = db.query(Department).filter(Department.id == department_id).first()
        if not dept:
            raise HTTPException(status_code=404, detail="Target department not found")
        video.department_id = dept.id
        video.institution_id = dept.institution_id
        video.faculty_id = dept.faculty_id
        video.department_name = dept.name
        if not video.grade_level or video.grade_level == "Grade 9":
            video.grade_level = "University"


def _progress_map_for_user(db: Session, user: Optional[User]) -> Dict[int, VideoProgress]:
    if not user:
        return {}
    rows = db.query(VideoProgress).filter(VideoProgress.student_id == user.id).all()
    return {p.video_id: p for p in rows}


def _base_video_query(db: Session, *, include_deleted: bool = False):
    q = db.query(Video).options(
        joinedload(Video.source),
        joinedload(Video.grade),
        joinedload(Video.stream),
        joinedload(Video.library_subject),
        joinedload(Video.institution),
        joinedload(Video.faculty),
        joinedload(Video.department),
        joinedload(Video.academic_year),
        joinedload(Video.semester),
        joinedload(Video.library_course),
    )
    if not include_deleted:
        q = q.filter(Video.deleted_at.is_(None))
    return q


# ============================================================
# SOURCES & HIERARCHY DISCOVERY
# ============================================================


@router.get("/sources", response_model=List[VideoSourceResponse])
def list_video_sources(
    source_type: Optional[str] = None,
    active_only: bool = False,
    international_only: Optional[bool] = None,
    db: Session = Depends(get_db),
):
    q = db.query(VideoSource)
    if source_type and source_type.lower() not in ("", "all"):
        q = q.filter(VideoSource.source_type == source_type.strip().lower())
    if active_only:
        q = q.filter(VideoSource.is_active == True)
    if international_only is not None:
        q = q.filter(VideoSource.is_international_reference == international_only)

    sources = q.order_by(VideoSource.display_order.asc(), VideoSource.id.asc()).all()
    counts = dict(
        db.query(Video.source_id, func.count(Video.id))
        .filter(Video.source_id.isnot(None), Video.published == True)
        .group_by(Video.source_id)
        .all()
    )
    out = []
    for s in sources:
        item = VideoSourceResponse.model_validate(s)
        item.lessons_count = int(counts.get(s.id, 0))
        out.append(item)
    return out


@router.get("/hierarchy")
def get_video_hierarchy(db: Session = Depends(get_db)):
    levels = db.query(EducationLevel).all()
    level_by_slug = {l.slug: l for l in levels}

    # Count published videos by subject_id and library_course_id
    subj_counts = dict(
        db.query(Video.subject_id, func.count(Video.id))
        .filter(Video.subject_id.isnot(None), Video.published == True)
        .group_by(Video.subject_id)
        .all()
    )
    course_counts = dict(
        db.query(Video.library_course_id, func.count(Video.id))
        .filter(Video.library_course_id.isnot(None), Video.published == True)
        .group_by(Video.library_course_id)
        .all()
    )
    dept_counts = dict(
        db.query(Video.department_name, func.count(Video.id))
        .filter(Video.department_name.isnot(None), Video.published == True)
        .group_by(Video.department_name)
        .all()
    )

    hs_lvl = level_by_slug.get("high_school")
    prep_lvl = level_by_slug.get("preparatory")

    grades = db.query(Grade).order_by(Grade.grade_number.asc()).all()
    streams = db.query(Stream).order_by(Stream.display_order.asc()).all()
    subjects = db.query(Subject).order_by(Subject.display_order.asc(), Subject.name.asc()).all()

    hs_grades = []
    if hs_lvl:
        for g in [x for x in grades if x.education_level_id == hs_lvl.id]:
            g_subjs = [s for s in subjects if s.grade_id == g.id and s.stream_id is None]
            hs_grades.append(
                {
                    "id": g.id,
                    "slug": g.slug,
                    "name": g.name,
                    "grade_number": g.grade_number,
                    "has_streams": False,
                    "subjects": [
                        {
                            "id": s.id,
                            "code": s.code,
                            "name": s.name,
                            "icon": s.icon,
                            "color_hex": s.color_hex,
                            "videos_count": int(subj_counts.get(s.id, 0)),
                        }
                        for s in g_subjs
                    ],
                }
            )

    prep_grades = []
    if prep_lvl:
        for g in [x for x in grades if x.education_level_id == prep_lvl.id]:
            stream_list = []
            for st in [x for x in streams if x.education_level_id == prep_lvl.id]:
                st_subjs = [s for s in subjects if s.grade_id == g.id and s.stream_id == st.id]
                stream_list.append(
                    {
                        "id": st.id,
                        "slug": st.slug,
                        "name": st.name,
                        "subjects": [
                            {
                                "id": s.id,
                                "code": s.code,
                                "name": s.name,
                                "icon": s.icon,
                                "color_hex": s.color_hex,
                                "videos_count": int(subj_counts.get(s.id, 0)),
                            }
                            for s in st_subjs
                        ],
                    }
                )
            prep_grades.append(
                {
                    "id": g.id,
                    "slug": g.slug,
                    "name": g.name,
                    "grade_number": g.grade_number,
                    "has_streams": True,
                    "streams": stream_list,
                }
            )

    department_tracks = [
        {
            "name": name,
            "topics": topics,
            "videos_count": int(dept_counts.get(name, 0)),
        }
        for name, topics in [
            ("Computer Science", "Programming, algorithms, databases, OS, networks, software engineering, AI"),
            ("Engineering", "Mathematics, physics, electrical, mechanical, civil engineering"),
            ("Natural Sciences", "Mathematics, statistics, physics, chemistry, biology"),
            ("Business", "Accounting, economics, management, finance, marketing"),
            ("Social Sciences", "History, geography, civics, sociology, psychology"),
            ("Health Sciences", "Anatomy, physiology, public health"),
        ]
    ]

    institutions = db.query(Institution).filter(Institution.code != "MOE").order_by(Institution.id.asc()).all()
    faculties = db.query(Faculty).order_by(Faculty.display_order.asc(), Faculty.id.asc()).all()
    departments = db.query(Department).order_by(Department.name.asc()).all()
    courses = db.query(Course).order_by(Course.code.asc()).all()

    inst_items = []
    for inst in institutions:
        inst_facs = [f for f in faculties if f.institution_id == inst.id]
        if not inst_facs:
            continue
        fac_payload = []
        for fac in inst_facs:
            fac_depts = [d for d in departments if d.faculty_id == fac.id]
            fac_payload.append(
                {
                    "id": fac.id,
                    "name": fac.name,
                    "code": fac.code,
                    "departments": [
                        {
                            "id": d.id,
                            "name": d.name,
                            "program_type": d.program_type,
                            "degree_awarded": d.degree_awarded,
                            "courses_count": len([c for c in courses if c.department_id == d.id]),
                            "videos_count": sum(int(course_counts.get(c.id, 0)) for c in courses if c.department_id == d.id)
                            + int(dept_counts.get(d.name, 0)),
                        }
                        for d in fac_depts
                    ],
                }
            )
        inst_items.append(
            {
                "id": inst.id,
                "name": inst.name,
                "code": inst.code,
                "city": inst.city,
                "faculties": fac_payload,
            }
        )

    return {
        "high_school": {"grades": hs_grades},
        "preparatory": {"grades": prep_grades},
        "university": {
            "department_tracks": department_tracks,
            "institutions": inst_items,
        },
    }


@router.get("/browse/tree")
def get_video_browse_tree(
    grade_level: str = Query("Grade 9", description="Filter grade, e.g. Grade 9, Grade 10, Grade 11, Grade 12"),
    stream_id: Optional[int] = None,
    subject_id: Optional[int] = None,
    db: Session = Depends(get_db),
):
    q = db.query(Video).filter(Video.published == True, Video.is_available == True)
    if grade_level:
        q = q.filter(Video.grade_level == grade_level)
    if stream_id is not None:
        q = q.filter(Video.stream_id == stream_id)
    if subject_id is not None:
        q = q.filter(Video.subject_id == subject_id)

    videos = q.order_by(Video.order.asc(), Video.id.asc()).all()

    tree: Dict[str, Any] = {}
    for v in videos:
        subj = v.library_subject.name if v.library_subject else (v.subject or v.category or "General")
        unit = v.unit_title or "General Lessons"
        if subj not in tree:
            tree[subj] = {"subject": subj, "total_videos": 0, "units": {}}
        tree[subj]["total_videos"] += 1
        if unit not in tree[subj]["units"]:
            tree[subj]["units"][unit] = {
                "unit_title": unit,
                "video_count": 0,
                "sample_thumbnail": v.thumbnail_url,
            }
        tree[subj]["units"][unit]["video_count"] += 1

    result = [
        {"subject": subj_name, "total_videos": data["total_videos"], "units": list(data["units"].values())}
        for subj_name, data in tree.items()
    ]
    result.sort(key=lambda x: x["total_videos"], reverse=True)
    return {
        "grade_level": grade_level,
        "total_subjects": len(result),
        "total_videos": sum(s["total_videos"] for s in result),
        "subjects": result,
    }


@router.get("/continue-watching")
def get_continue_watching(
    limit: int = Query(15, ge=1, le=50),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    rows = (
        db.query(VideoProgress)
        .filter(
            VideoProgress.student_id == current_user.id,
            VideoProgress.is_completed == False,
            VideoProgress.current_position_seconds > 0,
        )
        .order_by(VideoProgress.last_watched_at.desc())
        .limit(limit)
        .all()
    )
    vid_ids = [r.video_id for r in rows]
    if not vid_ids:
        return []
    videos = {v.id: v for v in _base_video_query(db).filter(Video.id.in_(vid_ids), Video.published == True).all()}
    return [
        _serialize_video(videos[r.video_id], r, db=db, current_user=current_user)
        for r in rows
        if r.video_id in videos and _can_user_access_video(db, videos[r.video_id], current_user)
    ]


@router.get("/recently-watched")
def get_recently_watched(
    limit: int = Query(15, ge=1, le=50),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    rows = (
        db.query(VideoProgress)
        .filter(VideoProgress.student_id == current_user.id)
        .order_by(VideoProgress.last_watched_at.desc())
        .limit(limit)
        .all()
    )
    vid_ids = [r.video_id for r in rows]
    if not vid_ids:
        return []
    videos = {v.id: v for v in _base_video_query(db).filter(Video.id.in_(vid_ids), Video.published == True).all()}
    return [
        _serialize_video(videos[r.video_id], r, db=db, current_user=current_user)
        for r in rows
        if r.video_id in videos and _can_user_access_video(db, videos[r.video_id], current_user)
    ]


@router.get("/favorites")
def get_favorite_videos(
    limit: int = Query(50, ge=1, le=100),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    rows = (
        db.query(VideoProgress)
        .filter(VideoProgress.student_id == current_user.id, VideoProgress.is_favorite == True)
        .order_by(VideoProgress.updated_at.desc())
        .limit(limit)
        .all()
    )
    vid_ids = [r.video_id for r in rows]
    if not vid_ids:
        return []
    videos = {v.id: v for v in _base_video_query(db).filter(Video.id.in_(vid_ids)).all()}
    return [
        _serialize_video(videos[r.video_id], r, db=db, current_user=current_user)
        for r in rows
        if r.video_id in videos and _can_user_access_video(db, videos[r.video_id], current_user)
    ]


# ============================================================
# MAIN FILTERABLE VIDEO LESSONS LIST
# ============================================================


@router.get("/")
def get_videos(
    category: Optional[str] = None,
    grade_level: Optional[str] = None,
    grade_id: Optional[int] = None,
    stream_id: Optional[int] = None,
    subject_id: Optional[int] = None,
    subject: Optional[str] = None,
    unit: Optional[str] = None,
    institution_id: Optional[int] = None,
    faculty_id: Optional[int] = None,
    department_id: Optional[int] = None,
    department_name: Optional[str] = None,
    academic_year_id: Optional[int] = None,
    semester_id: Optional[int] = None,
    library_course_id: Optional[int] = None,
    course_id: Optional[int] = None,
    source_id: Optional[int] = None,
    language: Optional[str] = None,
    is_verified: Optional[bool] = True,
    published: Optional[bool] = True,
    include_unavailable: bool = False,
    include_deleted: bool = False,
    favorites_only: bool = False,
    international_only: Optional[bool] = None,
    search: Optional[str] = None,
    skip: int = Query(0, ge=0),
    limit: int = Query(50, ge=1, le=200),
    db: Session = Depends(get_db),
    current_user: Optional[User] = Depends(get_optional_current_user),
):
    is_admin = bool(current_user and current_user.role == "admin")
    allow_deleted = bool(include_deleted and is_admin)
    query = _base_video_query(db, include_deleted=allow_deleted)
    if is_admin:
        if published is not None:
            query = query.filter(Video.published == published)
        if is_verified is not None:
            query = query.filter(Video.is_verified == is_verified)
    else:
        query = query.filter(Video.published == True)
        if is_verified is not None:
            query = query.filter(Video.is_verified == is_verified)
    if not (include_unavailable and is_admin):
        query = query.filter(Video.is_available == True)

    if grade_id is not None:
        query = query.filter(Video.grade_id == grade_id)
    elif grade_level and grade_level != "All":
        query = query.filter(Video.grade_level.ilike(f"%{grade_level}%"))

    if stream_id is not None:
        query = query.filter(Video.stream_id == stream_id)
    if subject_id is not None:
        query = query.filter(Video.subject_id == subject_id)
    elif subject and subject != "All":
        query = query.filter(or_(Video.subject.ilike(f"%{subject}%"), Video.category.ilike(f"%{subject}%")))
    elif category and category != "All":
        query = query.filter(or_(Video.category.ilike(f"%{category}%"), Video.subject.ilike(f"%{category}%")))

    if unit and unit != "All":
        query = query.filter(Video.unit_title.ilike(f"%{unit}%"))

    if institution_id is not None:
        query = query.filter(Video.institution_id == institution_id)
    if faculty_id is not None:
        query = query.filter(Video.faculty_id == faculty_id)
    if department_id is not None:
        query = query.filter(Video.department_id == department_id)
    elif department_name and department_name != "All":
        query = query.filter(Video.department_name.ilike(f"%{department_name}%"))
    if academic_year_id is not None:
        query = query.filter(Video.academic_year_id == academic_year_id)
    if semester_id is not None:
        query = query.filter(Video.semester_id == semester_id)
    if library_course_id is not None:
        query = query.filter(Video.library_course_id == library_course_id)
    elif course_id is not None:
        query = query.filter(or_(Video.library_course_id == course_id, Video.course_id == course_id))

    if source_id is not None:
        query = query.filter(Video.source_id == source_id)
    if language and language != "All":
        query = query.filter(Video.language.ilike(f"%{language}%"))
    if international_only is not None:
        query = query.filter(Video.is_international_reference == international_only)

    if search and search.strip():
        pat = f"%{search.strip()}%"
        query = query.outerjoin(Department, Video.department_id == Department.id).outerjoin(
            Course, Video.library_course_id == Course.id
        ).filter(
            or_(
                Video.title.ilike(pat),
                Video.description.ilike(pat),
                Video.channel_title.ilike(pat),
                Video.grade_level.ilike(pat),
                Video.subject.ilike(pat),
                Video.unit_title.ilike(pat),
                Video.department_name.ilike(pat),
                Department.name.ilike(pat),
                Course.code.ilike(pat),
                Course.title.ilike(pat),
            )
        )

    prog_map = _progress_map_for_user(db, current_user)
    if favorites_only:
        fav_ids = [vid_id for vid_id, p in prog_map.items() if p.is_favorite]
        if not fav_ids:
            return []
        query = query.filter(Video.id.in_(fav_ids))

    videos = query.order_by(Video.order.asc(), Video.created_at.desc()).offset(skip).limit(limit).all()
    return [
        _serialize_video(v, prog_map.get(v.id), db=db, current_user=current_user)
        for v in videos
        if _can_user_access_video(db, v, current_user)
    ]


# ============================================================
# ADMIN-ONLY VIDEO MANAGEMENT ENDPOINTS
# ============================================================


@router.post("/admin/validate-url", response_model=VideoUrlValidateResponse)
def admin_validate_video_url(
    req: VideoUrlValidateRequest,
    current_user: User = Depends(get_current_active_admin),
):
    return _probe_remote_video_url(req.url, perform_network_check=True)


@router.post("/admin/sources", response_model=VideoSourceResponse, status_code=status.HTTP_201_CREATED)
def admin_create_video_source(
    req: VideoSourceCreateRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_active_admin),
):
    safe_url = validate_safe_external_url(req.source_url, block_private_ips=True)
    if not safe_url:
        raise HTTPException(status_code=400, detail="Valid source URL required.")
    slug = re.sub(r"[^a-z0-9]+", "_", req.name.lower()).strip("_")[:100] or "video_source"
    if db.query(VideoSource).filter(VideoSource.slug == slug).first():
        slug = f"{slug}_{int(datetime.now(timezone.utc).timestamp())}"

    src = VideoSource(
        slug=slug,
        name=req.name.strip(),
        source_type=req.source_type.strip().lower(),
        source_url=safe_url,
        provider=req.provider.strip(),
        external_id=req.external_id,
        owner_name=req.owner_name,
        grade_scope=req.grade_scope,
        stream_scope=req.stream_scope,
        subject_scope=req.subject_scope,
        department_scope=req.department_scope,
        language=req.language,
        description=req.description,
        access_conditions=req.access_conditions,
        verification_status="Verified Source",
        is_official=False,
        is_active=True,
        is_international_reference=req.is_international_reference,
        last_verified_at=datetime.now(timezone.utc),
    )
    db.add(src)
    db.commit()
    db.refresh(src)
    out = VideoSourceResponse.model_validate(src)
    out.lessons_count = 0
    return out


@router.post("/admin/media", status_code=status.HTTP_201_CREATED)
async def admin_upload_video_media(
    file: UploadFile = File(...),
    video_id: Optional[int] = Form(None),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_active_admin),
):
    """Admin-only upload for backend-hosted MP4/WebM/MOV media files in private storage."""
    orig_name = os.path.basename(file.filename or "lesson.mp4")
    ext = os.path.splitext(orig_name)[1].lower()
    if ext not in ALLOWED_VIDEO_EXTENSIONS:
        raise HTTPException(
            status_code=400,
            detail=f"Unsupported video file format '{ext}'. Allowed formats: {', '.join(sorted(ALLOWED_VIDEO_EXTENSIONS))}.",
        )

    mime_type = (file.content_type or "").lower().split(";")[0].strip()
    resolved_mime = EXTENSION_TO_MIME.get(ext, "video/mp4")
    if mime_type and not mime_type.startswith("video/") and mime_type != "application/octet-stream":
        raise HTTPException(status_code=400, detail=f"Invalid media content-type '{mime_type}'.")

    stored_filename = f"{uuid.uuid4().hex}{ext}"
    dest_path = os.path.join(PRIVATE_VIDEO_DIR, stored_filename)
    total_size = 0
    try:
        with open(dest_path, "wb") as out_f:
            while True:
                chunk = await file.read(1024 * 256)
                if not chunk:
                    break
                total_size += len(chunk)
                if total_size > MAX_BACKEND_VIDEO_BYTES:
                    raise HTTPException(status_code=413, detail="Video file exceeds maximum allowed size (500 MB).")
                out_f.write(chunk)
        if total_size == 0:
            raise HTTPException(status_code=400, detail="Uploaded video file is empty.")
    except HTTPException:
        if os.path.exists(dest_path):
            os.remove(dest_path)
        raise
    except Exception as exc:
        if os.path.exists(dest_path):
            os.remove(dest_path)
        raise HTTPException(status_code=500, detail=f"Failed to store video file: {exc}")

    if video_id is not None:
        video = _base_video_query(db, include_deleted=True).filter(Video.id == video_id).first()
        if not video:
            if os.path.exists(dest_path):
                os.remove(dest_path)
            raise HTTPException(status_code=404, detail="Target video lesson not found")
        video.media_storage_path = stored_filename
        video.media_mime_type = resolved_mime
        video.media_file_size = total_size
        video.source_type = VideoSourceType.BACKEND_HOSTED.value
        video.provider = "smartlearn_backend"
        video.source_url = f"{settings.API_V1_STR}/videos/{video.id}/stream"
        video.youtube_url = video.source_url
        video.is_embeddable = True
        video.is_available = True
        video.embed_check_status = "direct_verified"
        video.last_checked_at = datetime.now(timezone.utc)
        record_audit_log(db, actor=current_user, action="video.upload_media", target_type="video", target_id=video.id)
        db.commit()
        db.refresh(video)
        return {
            "media_token": stored_filename,
            "mime_type": resolved_mime,
            "file_size_bytes": total_size,
            "video": _serialize_video(video, db=db, current_user=current_user),
        }

    return {
        "media_token": stored_filename,
        "mime_type": resolved_mime,
        "file_size_bytes": total_size,
    }


def _resolve_uploaded_media_token(token: Optional[str]) -> Optional[tuple[str, str, int]]:
    if not token or not token.strip():
        return None
    cleaned = token.strip()
    if not SAFE_STORED_VIDEO_RE.match(cleaned):
        raise HTTPException(status_code=400, detail="Invalid uploaded media reference token.")
    full_path = os.path.join(PRIVATE_VIDEO_DIR, cleaned)
    if not os.path.isfile(full_path):
        raise HTTPException(status_code=404, detail="Uploaded media file not found on server.")
    ext = os.path.splitext(cleaned)[1].lower()
    return cleaned, EXTENSION_TO_MIME.get(ext, "video/mp4"), os.path.getsize(full_path)


@router.post("/admin/lessons", status_code=status.HTTP_201_CREATED)
def admin_create_video_lesson(
    req: VideoLessonCreateRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_active_admin),
):
    uploaded_media = _resolve_uploaded_media_token(req.media_token)
    raw_url = (req.source_url or req.youtube_url or "").strip()

    if uploaded_media:
        stored_name, media_mime, media_size = uploaded_media
        video = Video(
            title=req.title.strip(),
            description=req.description,
            youtube_url="",
            source_url="",
            provider="smartlearn_backend",
            source_type=VideoSourceType.BACKEND_HOSTED.value,
            youtube_video_id="",
            external_video_id="",
            thumbnail_url=req.thumbnail_url,
            duration_seconds=req.duration_seconds if (req.duration_seconds and req.duration_seconds > 0) else None,
            channel_title=req.channel_title or "SmartLearn Official Media",
            category=req.category or req.subject or "Education",
            grade_level=req.grade_level or "Grade 10",
            subject=req.subject or req.category,
            unit_title=req.unit_title,
            department_name=req.department_name,
            language=req.language or "English",
            is_verified=req.published,
            published=req.published,
            is_embeddable=True,
            is_available=True,
            download_permission=_normalize_download_permission(req.download_permission),
            media_storage_path=stored_name,
            media_mime_type=media_mime,
            media_file_size=media_size,
            embed_check_status="direct_verified",
            last_checked_at=datetime.now(timezone.utc),
            is_international_reference=req.is_international_reference,
            transcript_text=req.transcript_text,
            source_id=req.source_id,
            course_id=req.course_id,
            lesson_id=req.lesson_id,
            order=req.order,
        )
        _apply_taxonomy_fields(db, video, req.model_dump())
        db.add(video)
        db.flush()
        stream_path = f"{settings.API_V1_STR}/videos/{video.id}/stream"
        video.source_url = stream_path
        video.youtube_url = stream_path
        record_audit_log(db, actor=current_user, action="video.create_hosted", target_type="video", target_id=video.id)
        db.commit()
        db.refresh(video)
        return _serialize_video(video, db=db, current_user=current_user)

    if not raw_url:
        raise HTTPException(status_code=400, detail="A public video URL or uploaded video file is required.")
    safe_url = validate_safe_external_url(raw_url, block_private_ips=True)
    if not safe_url:
        raise HTTPException(status_code=400, detail="Valid external video URL required.")

    src_type = detect_source_type(safe_url, explicit_type=req.source_type)
    if src_type == VideoSourceType.INVALID.value:
        raise HTTPException(status_code=400, detail="Unsupported video URL format.")

    probe = _probe_remote_video_url(safe_url, perform_network_check=req.validate_remote)
    ext_id = probe.external_video_id or extract_youtube_id(safe_url) or ""
    playlist_id = probe.playlist_id or req.playlist_id or extract_youtube_playlist_id(safe_url)
    thumb = req.thumbnail_url or probe.detected_thumbnail_url or (f"https://img.youtube.com/vi/{ext_id}/hqdefault.jpg" if ext_id else None)

    video = Video(
        title=req.title.strip(),
        description=req.description,
        youtube_url=safe_url,
        source_url=safe_url,
        provider=req.provider or probe.provider,
        source_type=src_type,
        youtube_video_id=ext_id,
        external_video_id=ext_id,
        playlist_id=playlist_id,
        thumbnail_url=thumb,
        duration_seconds=req.duration_seconds if (req.duration_seconds and req.duration_seconds > 0) else None,
        channel_title=req.channel_title or probe.detected_author or "SmartLearn Verified Source",
        category=req.category or req.subject or "Education",
        grade_level=req.grade_level or "Grade 10",
        subject=req.subject or req.category,
        unit_title=req.unit_title,
        department_name=req.department_name,
        language=req.language or "English",
        is_verified=req.published,
        published=req.published,
        is_embeddable=req.is_embeddable if not req.validate_remote else probe.is_embeddable,
        is_available=req.is_available if (not req.validate_remote or probe.is_reachable is not False) else False,
        download_permission=_normalize_download_permission(req.download_permission),
        embed_check_status=probe.embed_check_status,
        embed_check_http_status=probe.http_status_code,
        last_checked_at=datetime.now(timezone.utc) if req.validate_remote else None,
        is_international_reference=req.is_international_reference,
        transcript_text=req.transcript_text,
        source_id=req.source_id,
        course_id=req.course_id,
        lesson_id=req.lesson_id,
        order=req.order,
    )
    _apply_taxonomy_fields(db, video, req.model_dump())
    db.add(video)
    db.flush()
    record_audit_log(db, actor=current_user, action="video.create", target_type="video", target_id=video.id)
    db.commit()
    db.refresh(video)
    return _serialize_video(video, db=db, current_user=current_user)


@router.post("/", status_code=status.HTTP_201_CREATED)
def create_video_compat(
    req: VideoLessonCreateRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_active_admin),
):
    return admin_create_video_lesson(req=req, db=db, current_user=current_user)


@router.post("/admin/lessons/bulk", status_code=status.HTTP_201_CREATED)
def admin_bulk_import_videos(
    req: VideoLessonBulkImportRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_active_admin),
):
    created: List[Dict[str, Any]] = []
    skipped: List[str] = []
    errors: List[Dict[str, str]] = []

    for item in req.lessons:
        raw_url = (item.source_url or item.youtube_url or "").strip()
        if not raw_url and not item.media_token:
            errors.append({"title": item.title, "error": "Missing source URL"})
            continue
        ext_id = extract_youtube_id(raw_url) or ""
        if req.skip_duplicates and raw_url:
            dup = (
                db.query(Video)
                .filter(
                    or_(
                        Video.youtube_url == raw_url,
                        Video.source_url == raw_url,
                        (Video.youtube_video_id == ext_id) if ext_id else False,
                    )
                )
                .first()
            )
            if dup:
                skipped.append(item.title)
                continue
        try:
            item.validate_remote = item.validate_remote or req.validate_remote
            res = admin_create_video_lesson(req=item, db=db, current_user=current_user)
            created.append(res)
        except HTTPException as exc:
            errors.append({"title": item.title, "error": str(exc.detail)})

    return {"created_count": len(created), "skipped_count": len(skipped), "error_count": len(errors), "created": created, "skipped": skipped, "errors": errors}


@router.patch("/admin/lessons/{video_id}")
def admin_update_video_lesson(
    video_id: int,
    req: VideoLessonUpdateRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_active_admin),
):
    video = _base_video_query(db).filter(Video.id == video_id).first()
    if not video:
        raise HTTPException(status_code=404, detail="Video lesson not found")

    data = req.model_dump(exclude_unset=True)
    if data.get("media_token"):
        stored_name, media_mime, media_size = _resolve_uploaded_media_token(data["media_token"])
        video.media_storage_path = stored_name
        video.media_mime_type = media_mime
        video.media_file_size = media_size
        video.source_type = VideoSourceType.BACKEND_HOSTED.value
        video.provider = "smartlearn_backend"
        video.source_url = f"{settings.API_V1_STR}/videos/{video.id}/stream"
        video.youtube_url = video.source_url
        video.embed_check_status = "direct_verified"
        video.is_embeddable = True
        video.is_available = True
        video.last_checked_at = datetime.now(timezone.utc)
    elif "source_url" in data and data["source_url"] is not None:
        safe_url = validate_safe_external_url(data["source_url"], block_private_ips=True)
        if not safe_url:
            raise HTTPException(status_code=400, detail="Valid external video URL required.")
        video.media_storage_path = None
        video.media_mime_type = None
        video.media_file_size = None
        video.source_url = safe_url
        video.youtube_url = safe_url
        ext_id = extract_youtube_id(safe_url) or ""
        pl_id = extract_youtube_playlist_id(safe_url)
        video.external_video_id = ext_id
        video.youtube_video_id = ext_id
        video.playlist_id = pl_id
        video.source_type = detect_source_type(safe_url, ext_id, explicit_type=data.get("source_type"))
        video.embed_check_status = "url_format_only"
        if ext_id and not video.thumbnail_url:
            video.thumbnail_url = f"https://img.youtube.com/vi/{ext_id}/hqdefault.jpg"

    simple_fields = (
        "title",
        "description",
        "channel_title",
        "grade_level",
        "subject",
        "unit_title",
        "department_name",
        "language",
        "thumbnail_url",
        "duration_seconds",
        "transcript_text",
        "course_id",
        "is_embeddable",
        "is_available",
        "is_international_reference",
    )
    for field in simple_fields:
        if field in data:
            setattr(video, field, data[field])

    if "download_permission" in data and data["download_permission"] is not None:
        video.download_permission = _normalize_download_permission(data["download_permission"])

    if "published" in data and data["published"] is not None:
        video.published = bool(data["published"])
        video.is_verified = bool(data["published"])

    _apply_taxonomy_fields(db, video, data)
    record_audit_log(db, actor=current_user, action="video.update", target_type="video", target_id=video.id)
    db.commit()
    db.refresh(video)
    return _serialize_video(video, db=db, current_user=current_user)


@router.post("/admin/lessons/{video_id}/check-availability")
def admin_check_video_availability(
    video_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_active_admin),
):
    video = _base_video_query(db, include_deleted=True).filter(Video.id == video_id).first()
    if not video:
        raise HTTPException(status_code=404, detail="Video lesson not found")

    if video.media_storage_path:
        full_path = os.path.join(PRIVATE_VIDEO_DIR, os.path.basename(video.media_storage_path))
        exists = os.path.isfile(full_path)
        video.is_available = exists
        video.is_embeddable = exists
        video.embed_check_status = "direct_verified" if exists else "unavailable"
        video.last_checked_at = datetime.now(timezone.utc)
        db.commit()
        return {
            "video": _serialize_video(video, db=db, current_user=current_user),
            "probe": {
                "url": f"{settings.API_V1_STR}/videos/{video.id}/stream",
                "is_safe_public_url": True,
                "source_type": VideoSourceType.BACKEND_HOSTED.value,
                "provider": "smartlearn_backend",
                "is_reachable": exists,
                "is_embeddable": exists,
                "embed_check_status": video.embed_check_status,
                "message": "Hosted media file verified in private storage." if exists else "Hosted media file is missing from storage.",
            },
        }

    probe = _probe_remote_video_url(video.source_url or video.youtube_url, perform_network_check=True)
    video.is_embeddable = bool(probe.is_embeddable)
    video.embed_check_status = probe.embed_check_status
    video.embed_check_http_status = probe.http_status_code
    video.last_checked_at = datetime.now(timezone.utc)
    if probe.is_reachable is not None:
        video.is_available = bool(probe.is_reachable)
    db.commit()
    return {"video": _serialize_video(video, db=db, current_user=current_user), "probe": probe.model_dump()}


@router.delete("/admin/lessons/{video_id}")
def admin_delete_video_lesson(
    video_id: int,
    hard_delete: bool = False,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_active_admin),
):
    video = db.query(Video).filter(Video.id == video_id).first()
    if not video:
        raise HTTPException(status_code=404, detail="Video lesson not found")
    if hard_delete:
        db.delete(video)
        record_audit_log(db, actor=current_user, action="video.hard_delete", target_type="video", target_id=video_id)
        db.commit()
        return {"status": "deleted", "id": video_id}
    video.deleted_at = datetime.now(timezone.utc)
    video.published = False
    video.is_verified = False
    record_audit_log(db, actor=current_user, action="video.soft_delete", target_type="video", target_id=video_id)
    db.commit()
    return {"status": "deleted", "id": video_id, "soft_deleted": True}


@router.post("/admin/lessons/{video_id}/restore")
def admin_restore_video_lesson(
    video_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_active_admin),
):
    video = db.query(Video).filter(Video.id == video_id).first()
    if not video:
        raise HTTPException(status_code=404, detail="Video lesson not found")
    video.deleted_at = None
    record_audit_log(db, actor=current_user, action="video.restore", target_type="video", target_id=video_id)
    db.commit()
    db.refresh(video)
    return _serialize_video(video, db=db, current_user=current_user)


# ============================================================
# VIDEO DETAIL, PLAYBACK AUTH, BYTE-RANGE STREAM, PROGRESS & AI TUTOR
# ============================================================


@router.get("/{id}")
def get_video_detail(
    id: int,
    db: Session = Depends(get_db),
    current_user: Optional[User] = Depends(get_optional_current_user),
):
    video = _base_video_query(db, include_deleted=True).filter(Video.id == id).first()
    if not video:
        raise HTTPException(status_code=404, detail="Video not found")
    if video.deleted_at is not None and (not current_user or current_user.role != "admin"):
        raise HTTPException(status_code=404, detail="Video not found")
    if not video.published and (not current_user or current_user.role not in ("admin", "teacher")):
        raise HTTPException(status_code=404, detail="Video not found")
    if video.course_id is not None and not _can_user_access_video(db, video, current_user):
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN if current_user else status.HTTP_401_UNAUTHORIZED,
            detail="Course enrollment or teacher/admin assignment is required to access this video.",
        )

    progress = None
    bookmarks: List[VideoBookmark] = []
    if current_user:
        progress = (
            db.query(VideoProgress)
            .filter(VideoProgress.video_id == id, VideoProgress.student_id == current_user.id)
            .first()
        )
        bookmarks = (
            db.query(VideoBookmark)
            .filter(VideoBookmark.video_id == id, VideoBookmark.student_id == current_user.id)
            .order_by(VideoBookmark.timestamp_seconds.asc())
            .all()
        )

    payload = _serialize_video(video, progress, db=db, current_user=current_user)
    payload["bookmarks"] = [VideoBookmarkResponse.model_validate(b).model_dump() for b in bookmarks]
    return payload


@router.get("/{id}/playback", response_model=VideoPlaybackResponse)
def get_video_playback_info(
    id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    video = _base_video_query(db, include_deleted=True).filter(Video.id == id).first()
    if not video:
        raise HTTPException(status_code=404, detail="Video not found")
    if not _can_user_access_video(db, video, current_user):
        if video.deleted_at is not None or not video.published:
            raise HTTPException(status_code=404, detail="Video not found")
        raise HTTPException(status_code=403, detail="You are not authorized to access this video lesson.")

    raw_url = (video.source_url or video.youtube_url or "").strip()
    ext_id = extract_youtube_id(video.external_video_id or video.youtube_video_id or raw_url) or None
    playlist_id = getattr(video, "playlist_id", None) or extract_youtube_playlist_id(raw_url)
    src_type = detect_source_type(
        raw_url,
        ext_id,
        media_storage_path=getattr(video, "media_storage_path", None),
        explicit_type=getattr(video, "source_type", None),
    )

    progress = (
        db.query(VideoProgress)
        .filter(VideoProgress.video_id == id, VideoProgress.student_id == current_user.id)
        .first()
    )
    resume_pos = progress.current_position_seconds if progress else 0
    is_comp = bool(progress.is_completed) if progress else False
    dur = video.duration_seconds if (video.duration_seconds and video.duration_seconds > 0) else None
    denom = (progress.total_seconds if (progress and progress.total_seconds and progress.total_seconds > 0) else dur) or 0
    pct = 100.0 if is_comp else (round(min(100.0, (resume_pos / denom) * 100.0), 1) if (denom > 0 and resume_pos > 0) else 0.0)

    dl_allowed = _can_user_download_video(db, video, current_user, src_type)
    dl_perm = _normalize_download_permission(getattr(video, "download_permission", "none"))

    playback_url: Optional[str] = raw_url or None
    stream_url: Optional[str] = None
    fallback_external: Optional[str] = raw_url or None
    supports_byte_range = False
    status_message: Optional[str] = None

    if src_type == VideoSourceType.BACKEND_HOSTED.value:
        stream_token = _create_stream_token(current_user.id, video.id)
        stream_url = f"{settings.API_V1_STR}/videos/{video.id}/stream?token={stream_token}"
        playback_url = stream_url
        fallback_external = None
        supports_byte_range = True
        if not video.is_available or not getattr(video, "media_storage_path", None):
            status_message = "Hosted video media file is currently unavailable."
    elif src_type == VideoSourceType.YOUTUBE.value and ext_id:
        playback_url = f"https://www.youtube.com/watch?v={ext_id}"
        fallback_external = playback_url
        if not video.is_embeddable:
            status_message = "In-app YouTube embedding is disabled for this video; use Watch on YouTube."
    elif src_type == VideoSourceType.YOUTUBE_PLAYLIST.value and playlist_id:
        playback_url = f"https://www.youtube.com/playlist?list={playlist_id}"
        fallback_external = playback_url
    elif src_type == VideoSourceType.DIRECT_MEDIA.value:
        supports_byte_range = True
        if not video.is_available:
            status_message = "Remote media stream is marked unavailable."

    dl_url = None
    if dl_allowed:
        if src_type == VideoSourceType.BACKEND_HOSTED.value:
            stream_token = _create_stream_token(current_user.id, video.id)
            dl_url = f"{settings.API_V1_STR}/videos/{video.id}/stream?download=1&token={stream_token}"
        elif src_type == VideoSourceType.DIRECT_MEDIA.value:
            dl_url = playback_url

    return VideoPlaybackResponse(
        video_id=video.id,
        title=video.title,
        source_type=src_type,
        provider=video.provider or ("smartlearn_backend" if src_type == VideoSourceType.BACKEND_HOSTED.value else "youtube"),
        playback_url=playback_url,
        stream_url=stream_url,
        fallback_external_url=fallback_external,
        youtube_video_id=ext_id,
        playlist_id=playlist_id,
        mime_type=getattr(video, "media_mime_type", None) or ("video/mp4" if src_type == VideoSourceType.DIRECT_MEDIA.value and (playback_url or "").lower().endswith(".mp4") else None),
        file_size_bytes=getattr(video, "media_file_size", None),
        duration_seconds=dur,
        supports_byte_range=supports_byte_range,
        is_embeddable=bool(video.is_embeddable),
        embed_check_status=getattr(video, "embed_check_status", None) or "url_format_only",
        is_available=bool(video.is_available),
        download_permission=dl_perm,
        download_allowed=dl_allowed,
        download_url=dl_url,
        resume_position_seconds=resume_pos,
        progress_percentage=pct,
        is_completed=is_comp,
        last_watched_at=progress.last_watched_at if progress else None,
        status_message=status_message,
    )


def _authenticate_stream_user(
    request: Request,
    db: Session,
    token_param: Optional[str],
    video_id: int,
) -> User:
    raw_token = token_param
    if not raw_token:
        auth_header = request.headers.get("authorization") or ""
        if auth_header.lower().startswith("bearer "):
            raw_token = auth_header[7:].strip()
    if not raw_token:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Authentication required to stream media.")
    try:
        payload = jwt.decode(raw_token, settings.SECRET_KEY, algorithms=[settings.ALGORITHM])
        tok_typ = payload.get("typ")
        if tok_typ == "video_stream" and int(payload.get("vid") or 0) != video_id:
            raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Stream token is not valid for this video.")
        user_id = int(payload.get("sub") or 0)
        user = db.query(User).filter(User.id == user_id, User.deleted_at.is_(None)).first()
        if not user or not user.is_active or getattr(user, "is_suspended", False):
            raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Invalid stream user.")
        return user
    except HTTPException:
        raise
    except Exception:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Invalid or expired stream token.")


@router.get("/{id}/stream")
def stream_backend_video(
    id: int,
    request: Request,
    token: Optional[str] = Query(None),
    download: bool = Query(False),
    db: Session = Depends(get_db),
):
    user = _authenticate_stream_user(request, db, token, id)
    video = db.query(Video).filter(Video.id == id).first()
    if not video or not _can_user_access_video(db, video, user):
        raise HTTPException(status_code=403 if video else 404, detail="Not authorized to stream this video.")

    stored_rel = getattr(video, "media_storage_path", None)
    if not stored_rel or not SAFE_STORED_VIDEO_RE.match(os.path.basename(stored_rel)):
        raise HTTPException(status_code=404, detail="Backend media file not attached to this lesson.")
    file_path = os.path.join(PRIVATE_VIDEO_DIR, os.path.basename(stored_rel))
    if not os.path.isfile(file_path):
        raise HTTPException(status_code=404, detail="Media file missing from storage.")

    if download and not _can_user_download_video(db, video, user, VideoSourceType.BACKEND_HOSTED.value):
        raise HTTPException(status_code=403, detail="Offline download is not permitted for this video.")

    file_size = os.path.getsize(file_path)
    ext = os.path.splitext(file_path)[1].lower()
    mime_type = getattr(video, "media_mime_type", None) or EXTENSION_TO_MIME.get(ext, "video/mp4")
    range_header = request.headers.get("range") or request.headers.get("Range")

    base_headers = {
        "Accept-Ranges": "bytes",
        "Cache-Control": "private, no-store",
    }
    if download:
        safe_title = re.sub(r"[^a-zA-Z0-9._ -]+", "_", video.title or "lesson").strip(" ._")[:80] or f"video_{video.id}"
        base_headers["Content-Disposition"] = f'attachment; filename="{safe_title}{ext}"'

    def _iter_file(start: int, length: int):
        chunk_size = 64 * 1024
        with open(file_path, "rb") as f:
            f.seek(start)
            remaining = length
            while remaining > 0:
                data = f.read(min(chunk_size, remaining))
                if not data:
                    break
                remaining -= len(data)
                yield data

    if range_header:
        m = re.match(r"bytes=(\d*)-(\d*)", range_header.strip())
        if not m:
            raise HTTPException(status_code=416, detail="Invalid Range header.")
        start_str, end_str = m.groups()
        if start_str == "" and end_str == "":
            raise HTTPException(status_code=416, detail="Empty byte range.")
        if start_str == "":
            suffix = int(end_str)
            start = max(0, file_size - suffix)
            end = file_size - 1
        else:
            start = int(start_str)
            end = int(end_str) if end_str else file_size - 1
        if start >= file_size or end < start:
            raise HTTPException(
                status_code=416,
                detail="Requested byte range not satisfiable.",
                headers={"Content-Range": f"bytes */{file_size}"},
            )
        end = min(end, file_size - 1)
        length = end - start + 1
        headers = {
            **base_headers,
            "Content-Range": f"bytes {start}-{end}/{file_size}",
            "Content-Length": str(length),
        }
        return StreamingResponse(
            _iter_file(start, length),
            status_code=status.HTTP_206_PARTIAL_CONTENT,
            media_type=mime_type,
            headers=headers,
        )

    headers = {
        **base_headers,
        "Content-Length": str(file_size),
    }
    return StreamingResponse(
        _iter_file(0, file_size),
        status_code=status.HTTP_200_OK,
        media_type=mime_type,
        headers=headers,
    )


@router.get("/{id}/progress", response_model=VideoProgressResponse)
def get_video_progress(
    id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    video = db.query(Video).filter(Video.id == id).first()
    if not video or not _can_user_access_video(db, video, current_user):
        raise HTTPException(status_code=404 if not video else 403, detail="Video not found or unauthorized.")
    progress = (
        db.query(VideoProgress)
        .filter(VideoProgress.video_id == id, VideoProgress.student_id == current_user.id)
        .first()
    )
    if not progress:
        return VideoProgressResponse(
            student_id=current_user.id,
            video_id=id,
            current_position_seconds=0,
            total_seconds=video.duration_seconds,
            progress_percentage=0.0,
            is_completed=False,
            is_favorite=False,
        )
    denom = (progress.total_seconds if (progress.total_seconds and progress.total_seconds > 0) else video.duration_seconds) or 0
    pct = 100.0 if progress.is_completed else (round(min(100.0, (progress.current_position_seconds / denom) * 100.0), 1) if (denom > 0 and progress.current_position_seconds > 0) else 0.0)
    return VideoProgressResponse(
        student_id=current_user.id,
        video_id=id,
        current_position_seconds=progress.current_position_seconds,
        total_seconds=progress.total_seconds or video.duration_seconds,
        progress_percentage=pct,
        is_completed=bool(progress.is_completed),
        is_favorite=bool(progress.is_favorite),
        last_watched_at=progress.last_watched_at,
    )


@router.post("/{id}/progress")
def update_video_progress(
    id: int,
    prog_in: VideoProgressUpdate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    video = db.query(Video).filter(Video.id == id).first()
    if not video or not _can_user_access_video(db, video, current_user):
        raise HTTPException(status_code=404 if not video else 403, detail="Video not found or unauthorized.")

    progress = (
        db.query(VideoProgress)
        .filter(VideoProgress.video_id == id, VideoProgress.student_id == current_user.id)
        .first()
    )
    resolved_total = prog_in.total_seconds if (prog_in.total_seconds and prog_in.total_seconds > 0) else video.duration_seconds
    if not progress:
        progress = VideoProgress(
            video_id=id,
            student_id=current_user.id,
            current_position_seconds=max(0, prog_in.current_position_seconds),
            total_seconds=resolved_total,
            is_completed=prog_in.is_completed,
            last_watched_at=datetime.now(timezone.utc),
        )
        db.add(progress)
    else:
        progress.current_position_seconds = max(0, prog_in.current_position_seconds)
        if resolved_total:
            progress.total_seconds = resolved_total
        progress.is_completed = prog_in.is_completed or progress.is_completed
        progress.last_watched_at = datetime.now(timezone.utc)

    db.commit()
    db.refresh(progress)
    return {
        "status": "success",
        "student_id": current_user.id,
        "video_id": id,
        "is_completed": progress.is_completed,
        "current_position_seconds": progress.current_position_seconds,
        "total_seconds": progress.total_seconds,
        "last_watched_at": progress.last_watched_at,
    }


@router.post("/{id}/favorite")
def toggle_video_favorite(
    id: int,
    req: VideoFavoriteRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    video = db.query(Video).filter(Video.id == id).first()
    if not video:
        raise HTTPException(status_code=404, detail="Video not found")

    progress = (
        db.query(VideoProgress)
        .filter(VideoProgress.video_id == id, VideoProgress.student_id == current_user.id)
        .first()
    )
    if not progress:
        progress = VideoProgress(
            video_id=id,
            student_id=current_user.id,
            current_position_seconds=0,
            total_seconds=video.duration_seconds,
            is_favorite=req.is_favorite,
            last_watched_at=datetime.now(timezone.utc),
        )
        db.add(progress)
    else:
        progress.is_favorite = req.is_favorite
    db.commit()
    return {"status": "success", "video_id": id, "is_favorite": progress.is_favorite}


@router.post("/{id}/bookmarks")
def add_video_bookmark(
    id: int,
    b_in: VideoBookmarkCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    video = db.query(Video).filter(Video.id == id).first()
    if not video:
        raise HTTPException(status_code=404, detail="Video not found")

    bm = VideoBookmark(
        video_id=id,
        student_id=current_user.id,
        timestamp_seconds=max(0, b_in.timestamp_seconds),
        title=b_in.title.strip() or "Lesson Bookmark",
        note=b_in.note,
        is_favorite=b_in.is_favorite,
    )
    db.add(bm)
    db.commit()
    db.refresh(bm)
    return VideoBookmarkResponse.model_validate(bm)


@router.delete("/{id}/bookmarks/{bookmark_id}")
def delete_video_bookmark(
    id: int,
    bookmark_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    bm = (
        db.query(VideoBookmark)
        .filter(
            VideoBookmark.id == bookmark_id,
            VideoBookmark.video_id == id,
            VideoBookmark.student_id == current_user.id,
        )
        .first()
    )
    if not bm:
        raise HTTPException(status_code=404, detail="Bookmark not found")
    db.delete(bm)
    db.commit()
    return {"status": "deleted", "id": bookmark_id}


@router.post("/{id}/ask-ai", response_model=VideoAskAiResponse)
def ask_ai_about_video(
    id: int,
    req: VideoAskAiRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    video = _base_video_query(db).filter(Video.id == id).first()
    if not video or (not video.published and current_user.role not in ("admin", "teacher")):
        raise HTTPException(status_code=404, detail="Video lesson not found")

    transcript = (video.transcript_text or "").strip()
    has_transcript = bool(transcript)
    transcript_notice = (
        "Using verified lesson transcript and curriculum metadata."
        if has_transcript
        else "No verified transcript is stored for this video. SmartLearn AI has not watched the video stream and will answer using only the verified lesson title, unit, subject/course metadata, and description."
    )

    context_lines = [
        f"Lesson Title: {video.title}",
        f"Grade / Level: {video.grade.name if video.grade else video.grade_level}",
        f"Subject / Field: {video.library_subject.name if video.library_subject else (video.subject or video.category)}",
    ]
    if video.stream:
        context_lines.append(f"Stream: {video.stream.name}")
    if video.unit_title:
        context_lines.append(f"Unit / Chapter: {video.unit_title}")
    if video.department:
        context_lines.append(f"Department: {video.department.name}")
    if video.library_course:
        context_lines.append(f"University Course: {video.library_course.code} — {video.library_course.title}")
    if video.channel_title:
        context_lines.append(f"Channel / Source: {video.channel_title}")
    if video.description:
        context_lines.append(f"Description: {video.description}")
    if has_transcript:
        excerpt = transcript[:4500]
        context_lines.append(f"Verified Transcript Excerpt:\n{excerpt}")
    else:
        context_lines.append("[Transcript Availability]: NOT AVAILABLE. Do NOT invent spoken quotes or claim to have watched the video.")

    mode = (req.mode or "explain").strip().lower()
    mode_prompt = {
        "explain": "Explain the core concepts expected in this curriculum lesson clearly for an Ethiopian student.",
        "revision_questions": "Generate 5 focused revision questions (with concise study hints) aligned with this lesson topic.",
        "quiz": "Create a 4-question multiple-choice practice quiz with answer key on this lesson topic.",
    }.get(mode, req.question or "Help me study this video lesson.")

    if req.question and req.question.strip():
        user_task = f"{mode_prompt}\nStudent Question: {req.question.strip()}"
    else:
        user_task = mode_prompt

    system_prompt = (
        "You are SmartLearn AI Tutor assisting a student studying a verified video lesson. "
        "STRICT HONESTY RULE: You can only inspect the metadata and transcript provided below. "
        "If no transcript is provided, explicitly state that you cannot see the video frames or spoken transcript, "
        "never fabricate timestamps or dialogue, and instead teach the stated curriculum topic accurately."
    )
    user_prompt = f"Lesson Context:\n{chr(10).join(context_lines)}\n\nTask:\n{user_task}"

    try:
        provider = get_ai_provider(req.provider or "openrouter")
        answer = provider.generate_response(
            req.model or "openai/gpt-4o",
            [
                {"role": "system", "content": system_prompt},
                {"role": "user", "content": user_prompt},
            ],
        )
    except Exception:
        # Honest structured offline/no-API-credit educational fallback
        topic_label = video.unit_title or video.subject or video.title
        limitation_prefix = (
            ""
            if has_transcript
            else f"> Note: {transcript_notice}\n\n"
        )
        if mode == "revision_questions":
            answer = (
                f"{limitation_prefix}**Revision Questions for {video.title} ({topic_label}):**\n"
                f"1. Define the central principle introduced in {topic_label}.\n"
                f"2. Identify the key notation, formulas, or rules covered in {video.subject or 'this topic'}.\n"
                f"3. Work through one solved problem step-by-step and verify units/assumptions.\n"
                f"4. Compare common mistakes students make in {topic_label}.\n"
                f"5. Summarize how this topic connects to the next unit in your syllabus."
            )
        elif mode == "quiz":
            answer = (
                f"{limitation_prefix}**Practice Quiz ({video.title}):**\n"
                f"Q1. Which topic focus matches **{video.title}**?\n"
                f"A) {topic_label}\nB) Unrelated topic\nC) Skipping exercises\n"
                f"**Answer:** A ({topic_label}).\n\n"
                f"Q2. What is the best follow-up after watching {video.subject or 'a lesson'}?\n"
                f"A) Passive re-reading only\nB) Practicing worked problems and saving key formulas in Study Notes\n"
                f"**Answer:** B."
            )
        else:
            answer = (
                f"{limitation_prefix}**Concept Guide: {video.title}**\n"
                f"- **Subject / Unit:** {video.subject or video.category} — {video.unit_title or 'General'}\n"
                f"- **Source:** {video.channel_title or 'Verified Source'} ({video.language})\n"
                + (f"- **Transcript excerpt:** {transcript[:300]}...\n" if has_transcript else "")
                + "\nUse the personal Study Notes panel below the player to record formulas and definitions as you watch."
            )

    return VideoAskAiResponse(
        video_id=video.id,
        video_title=video.title,
        mode=mode,
        answer=answer,
        has_transcript=has_transcript,
        used_transcript=has_transcript,
        transcript_notice=transcript_notice,
    )
