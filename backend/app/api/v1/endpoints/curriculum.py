import csv
import io
import json
import os
import re
from datetime import datetime, timezone
from typing import Any, Dict, List, Optional, Set, Tuple

from fastapi import APIRouter, Depends, File, Form, HTTPException, Query, UploadFile, status
from sqlalchemy import func, or_
from sqlalchemy.orm import Session, joinedload

from app.api.deps import get_current_active_admin, get_current_user, get_current_user_optional
from app.database.session import get_db
from app.models.course import Course, Enrollment, LessonProgress
from app.models.curriculum import (
    CurriculumLesson,
    CurriculumResource,
    CurriculumSubject,
    CurriculumUnit,
    CurriculumVersion,
    GradeSubject,
    Institution,
    UniversityCourse,
    UniversityProgram,
)
from app.models.governance import AuditLog
from app.models.library import Grade, ReadingProgress, Resource, ResourceCategory, ResourceSource, Stream, Subject
from app.models.quiz import Quiz, QuizQuestion
from app.models.user import User
from app.models.video import Video
from app.schemas.curriculum import (
    CoverageReportResponse,
    CoverageSubjectItem,
    CurriculumBulkImportRequest,
    CurriculumBulkImportResult,
    CurriculumBulkImportRow,
    CurriculumContinueItem,
    CurriculumEnrollmentResponse,
    CurriculumEnrollmentStatus,
    CurriculumGradeSummary,
    CurriculumLessonCreate,
    CurriculumLessonResponse,
    CurriculumLessonUpdate,
    CurriculumQuizSummary,
    CurriculumResourceResponse,
    CurriculumResourceUpdate,
    CurriculumStreamSummary,
    CurriculumSubjectCreate,
    CurriculumSubjectDetailResponse,
    CurriculumSubjectResponse,
    CurriculumSubjectUpdate,
    CurriculumUnitCreate,
    CurriculumUnitResponse,
    CurriculumUnitUpdate,
    CurriculumVersionCreate,
    CurriculumVersionResponse,
    CurriculumVersionUpdate,
    CurriculumVideoSummary,
    DirectPdfResourceCreate,
    InstitutionResponse,
    LessonProgressRequest,
    PracticeQuestionItem,
    ReorderIdsRequest,
    ReplaceResourceRequest,
    TvetSectorResponse,
    UnifiedSearchResponse,
    UnifiedSearchResultItem,
    UniversityCourseResponse,
    UniversityProgramResponse,
    VerifyUrlRequest,
    VerifyUrlResponse,
    WebResourceCreate,
)
from app.services.library_storage import (
    build_logical_folder,
    canonical_resource_type,
    generate_cover_thumbnail,
    inspect_upload_hash_and_type,
    process_and_save_document,
    resolve_storage_path,
    verify_remote_resource_url,
)

router = APIRouter()

COMMON_PREP_KEYS = {
    "english",
    "mathematics",
    "ict",
    "civics",
    "physical education",
}

ALL_COVERAGE_GROUPS = (
    ("Grade 9", None, "Grade 9"),
    ("Grade 10", None, "Grade 10"),
    ("Grade 11", "Natural Science", "Grade 11 • Natural Science"),
    ("Grade 11", "Social Science", "Grade 11 • Social Science"),
    ("Grade 12", "Natural Science", "Grade 12 • Natural Science"),
    ("Grade 12", "Social Science", "Grade 12 • Social Science"),
)


def _norm_subject_key(raw: Optional[str]) -> str:
    clean = (raw or "").split("(")[0].strip().lower()
    for suffix in (" for natural science", " for social science"):
        if clean.endswith(suffix):
            clean = clean[: -len(suffix)].strip()
    aliases = {
        "information technology": "ict",
        "it": "ict",
        "citizenship education": "civics",
        "health & physical education": "physical education",
    }
    return aliases.get(clean, clean)


def _norm_grade(raw: Optional[str]) -> Optional[str]:
    if not raw:
        return None
    s = raw.strip().lower()
    if s in ("9", "grade 9", "grade_9", "g9"):
        return "Grade 9"
    if s in ("10", "grade 10", "grade_10", "g10"):
        return "Grade 10"
    if s in ("11", "grade 11", "grade_11", "g11"):
        return "Grade 11"
    if s in ("12", "grade 12", "grade_12", "g12"):
        return "Grade 12"
    if "univ" in s or "higher" in s:
        return "University"
    return raw.strip()


def _norm_stream(raw: Optional[str], grade_level: Optional[str] = None) -> Optional[str]:
    if grade_level in ("Grade 9", "Grade 10"):
        return "General"
    if not raw:
        return None
    s = raw.strip().lower()
    if "natural" in s or s == "ns":
        return "Natural Science"
    if "social" in s or s == "ss":
        return "Social Science"
    if "general" in s:
        return "General"
    return raw.strip()


def _log_admin_audit(
    db: Session,
    admin: User,
    action: str,
    target_type: str,
    target_id: Optional[int] = None,
    reason: Optional[str] = None,
    metadata: Optional[Dict[str, Any]] = None,
) -> None:
    try:
        db.add(
            AuditLog(
                actor_id=admin.id,
                actor_email=getattr(admin, "email", None),
                action=action,
                target_type=target_type,
                target_id=target_id,
                decision="APPLIED",
                reason=reason,
                details_json=json.dumps(metadata, ensure_ascii=False) if metadata else None,
            )
        )
    except Exception:
        pass


def _safe_parse_questions(raw_json: Optional[str]) -> List[PracticeQuestionItem]:
    if not raw_json:
        return []
    try:
        data = json.loads(raw_json)
        if not isinstance(data, list):
            return []
        out: List[PracticeQuestionItem] = []
        for item in data:
            if not isinstance(item, dict) or not item.get("question"):
                continue
            opts = [str(o) for o in (item.get("options") or [])]
            idx = int(item.get("correct_index") or 0)
            out.append(
                PracticeQuestionItem(
                    question=str(item["question"]),
                    options=opts,
                    correct_index=max(0, min(idx, max(0, len(opts) - 1))),
                    explanation=item.get("explanation"),
                )
            )
        return out
    except Exception:
        return []


def _subject_videos(db: Session, subj: CurriculumSubject) -> List[Video]:
    s_key = _norm_subject_key(subj.name)
    candidates = (
        db.query(Video)
        .filter(
            Video.deleted_at.is_(None),
            Video.published == True,
            Video.is_available == True,
            Video.is_verified == True,
            or_(
                Video.curriculum_subject_id == subj.id,
                Video.subject_id == subj.library_subject_id if subj.library_subject_id else False,
                Video.grade_level == subj.grade_level,
            ),
        )
        .order_by(Video.order.asc(), Video.id.asc())
        .all()
    )
    matched: List[Video] = []
    seen_ids: Set[int] = set()
    for v in candidates:
        if v.id in seen_ids:
            continue
        if v.curriculum_subject_id == subj.id or (subj.library_subject_id and v.subject_id == subj.library_subject_id):
            matched.append(v)
            seen_ids.add(v.id)
        elif (v.grade_level or "").strip().lower() == (subj.grade_level or "").strip().lower():
            if _norm_subject_key(v.subject) == s_key:
                # Respect stream filter if the video explicitly sets stream_id
                if v.stream_id and subj.stream_id and v.stream_id != subj.stream_id:
                    continue
                matched.append(v)
                seen_ids.add(v.id)
    return matched


def _subject_quizzes(db: Session, subj: CurriculumSubject) -> List[Quiz]:
    linked_course_ids = [
        r[0]
        for r in db.query(Course.id)
        .filter(Course.curriculum_subject_id == subj.id, Course.deleted_at.is_(None))
        .all()
    ]
    q = db.query(Quiz).filter(Quiz.deleted_at.is_(None), Quiz.is_published == True)
    conds = [Quiz.curriculum_subject_id == subj.id]
    if linked_course_ids:
        conds.append(Quiz.course_id.in_(linked_course_ids))
    return q.filter(or_(*conds)).order_by(Quiz.id.desc()).all()


def _library_resources_for_subject(db: Session, subj: CurriculumSubject) -> List[Resource]:
    if not subj.library_subject_id:
        return []
    return (
        db.query(Resource)
        .options(joinedload(Resource.category), joinedload(Resource.resource_source))
        .filter(
            Resource.subject_id == subj.library_subject_id,
            Resource.is_published == True,
            Resource.is_archived == False,
            Resource.resource_kind != "video",
        )
        .order_by(Resource.created_at.desc())
        .all()
    )


def _serialize_curr_resource(
    r: CurriculumResource,
    lib_res: Optional[Resource] = None,
    prog: Optional[ReadingProgress] = None,
) -> CurriculumResourceResponse:
    has_file = False
    file_url = None
    is_dl = True
    pages_cnt = 1
    edition = None
    if lib_res is not None:
        has_file = bool(lib_res.stored_file_path and resolve_storage_path(lib_res.stored_file_path))
        if has_file:
            file_url = f"/api/v1/library/resources/{lib_res.id}/file"
        is_dl = bool(lib_res.is_download_permitted)
        pages_cnt = int(lib_res.pages_count or 1)
        edition = lib_res.edition
    return CurriculumResourceResponse(
        id=r.id,
        subject_id=r.subject_id,
        university_course_id=r.university_course_id,
        unit_id=r.unit_id,
        library_resource_id=r.library_resource_id or (lib_res.id if lib_res else None),
        source_id=r.source_id or (lib_res.source_id if lib_res else None),
        title=r.title,
        author=r.author,
        resource_type=r.resource_type,
        resource_category=r.resource_category or "external_website",
        resource_url=file_url if has_file and not (r.resource_url or "").startswith("http") else r.resource_url,
        file_path=r.file_path or (lib_res.stored_file_path if lib_res else None),
        file_size_mb=round(float(r.file_size_mb or (float(lib_res.file_size_bytes or 0) / (1024 * 1024) if lib_res else 0.0)), 2),
        thumbnail_url=r.thumbnail_url,
        language=r.language or "en",
        publication_year=int(r.publication_year or 2024),
        license=r.license or "Verify official license",
        verification_status=r.verification_status,
        quality_rating=float(r.quality_rating or 4.9),
        is_verified=bool(r.is_verified),
        is_published=bool(r.is_published),
        is_archived=bool(r.is_archived),
        http_status_code=r.http_status_code,
        last_verified_at=r.last_verified_at,
        has_file=has_file,
        file_url=file_url,
        is_download_permitted=is_dl,
        pages_count=pages_cnt,
        current_page=int(prog.current_page) if prog else 1,
        progress_percentage=round(float(prog.progress_percentage), 1) if prog else 0.0,
        edition=edition,
        download_count=int(r.download_count or 0),
        created_at=r.created_at,
    )


def _serialize_lib_resource_as_curr(
    lr: Resource,
    subject_id: int,
    prog: Optional[ReadingProgress] = None,
) -> CurriculumResourceResponse:
    has_file = bool(lr.stored_file_path and resolve_storage_path(lr.stored_file_path))
    file_url = f"/api/v1/library/resources/{lr.id}/file" if has_file else None
    kind = (lr.resource_kind or "").lower()
    if has_file and kind == "pdf":
        cat = "uploaded_pdf"
        res_type = "Uploaded PDF"
        verified = bool(lr.is_authorized)
    elif kind == "pdf" and (lr.external_url or "").startswith("http"):
        cat = "direct_pdf"
        res_type = "Direct PDF"
        verified = bool(lr.is_authorized and (lr.http_status_code == 200))
    else:
        cat = "textbook_webpage" if "moe" in (lr.source or "").lower() else "external_website"
        res_type = "Official Textbook Webpage" if cat == "textbook_webpage" else "External Website"
        verified = "verified" in (lr.verification_status or "").lower()
    return CurriculumResourceResponse(
        id=1000000 + lr.id,
        subject_id=subject_id,
        unit_id=lr.unit_id,
        library_resource_id=lr.id,
        source_id=lr.source_id,
        title=lr.title,
        author=lr.author,
        resource_type=res_type,
        resource_category=cat,
        resource_url=file_url or lr.external_url or "",
        file_path=lr.stored_file_path,
        file_size_mb=round(float(lr.file_size_bytes or 0) / (1024 * 1024), 2),
        thumbnail_url=f"/api/v1/library/resources/{lr.id}/thumbnail" if lr.thumbnail_path else None,
        language=lr.language or "en",
        publication_year=int(lr.publication_year or 2024),
        license=lr.license or "Verify official license",
        verification_status=lr.verification_status,
        quality_rating=4.9,
        is_verified=verified,
        is_published=bool(lr.is_published),
        is_archived=bool(lr.is_archived),
        http_status_code=lr.http_status_code,
        last_verified_at=lr.last_verified_at,
        has_file=has_file,
        file_url=file_url,
        is_download_permitted=bool(lr.is_download_permitted),
        pages_count=int(lr.pages_count or 1),
        current_page=int(prog.current_page) if prog else 1,
        progress_percentage=round(float(prog.progress_percentage), 1) if prog else 0.0,
        edition=lr.edition,
        download_count=int(lr.download_count or 0),
        created_at=lr.created_at,
    )


def _serialize_video(v: Video) -> CurriculumVideoSummary:
    return CurriculumVideoSummary(
        id=v.id,
        title=v.title,
        description=v.description,
        youtube_url=v.youtube_url,
        youtube_video_id=v.youtube_video_id or "",
        source_type=v.source_type or "youtube",
        thumbnail_url=v.thumbnail_url,
        duration_seconds=v.duration_seconds,
        channel_title=v.channel_title or "SmartLearn Academy",
        grade_level=v.grade_level,
        subject=v.subject,
        unit_title=v.unit_title,
        unit_id=v.unit_id,
        language=v.language or "English",
        is_verified=bool(v.is_verified),
        published=bool(v.published),
    )


def _serialize_quiz(db: Session, q: Quiz) -> CurriculumQuizSummary:
    q_cnt = db.query(QuizQuestion).filter(QuizQuestion.quiz_id == q.id).count()
    return CurriculumQuizSummary(
        id=q.id,
        title=q.title,
        topic=q.topic,
        difficulty=q.difficulty or "medium",
        time_limit_minutes=int(q.time_limit_minutes or 15),
        pass_percentage=float(q.pass_percentage or 70.0),
        max_attempts=int(q.max_attempts or 1),
        questions_count=q_cnt,
        status=q.status or "published",
        is_published=bool(q.is_published),
        curriculum_subject_id=q.curriculum_subject_id,
        curriculum_unit_id=q.curriculum_unit_id,
    )


def _collect_subject_resources(
    db: Session,
    subj: CurriculumSubject,
    prog_by_lib_id: Optional[Dict[int, ReadingProgress]] = None,
    include_unpublished: bool = False,
) -> Tuple[List[CurriculumResourceResponse], int, int]:
    """
    Returns (combined_resources, verified_textbooks_count, web_resources_count)
    deduplicating `CurriculumResource` entries that point to the same `library_resource_id`.
    """
    cr_query = db.query(CurriculumResource).filter(CurriculumResource.subject_id == subj.id)
    if not include_unpublished:
        cr_query = cr_query.filter(CurriculumResource.is_published == True, CurriculumResource.is_archived == False)
    curr_res_rows = cr_query.order_by(CurriculumResource.id.desc()).all()

    lib_ids = [r.library_resource_id for r in curr_res_rows if r.library_resource_id]
    lib_by_id: Dict[int, Resource] = (
        {lr.id: lr for lr in db.query(Resource).filter(Resource.id.in_(lib_ids)).all()}
        if lib_ids
        else {}
    )

    out: List[CurriculumResourceResponse] = []
    seen_lib_ids: Set[int] = set()
    for r in curr_res_rows:
        lr = lib_by_id.get(r.library_resource_id) if r.library_resource_id else None
        if r.library_resource_id:
            seen_lib_ids.add(r.library_resource_id)
        prog = prog_by_lib_id.get(r.library_resource_id) if (prog_by_lib_id and r.library_resource_id) else None
        out.append(_serialize_curr_resource(r, lib_res=lr, prog=prog))

    for lr in _library_resources_for_subject(db, subj):
        if lr.id in seen_lib_ids:
            continue
        prog = prog_by_lib_id.get(lr.id) if prog_by_lib_id else None
        out.append(_serialize_lib_resource_as_curr(lr, subj.id, prog=prog))

    verified_pdfs = sum(
        1
        for x in out
        if x.is_published
        and not x.is_archived
        and x.is_verified
        and x.resource_category in ("direct_pdf", "uploaded_pdf")
    )
    web_cnt = sum(
        1
        for x in out
        if x.is_published
        and not x.is_archived
        and x.resource_category in ("textbook_webpage", "external_website")
    )
    return out, verified_pdfs, web_cnt


def _build_subject_summary(
    db: Session,
    s: CurriculumSubject,
    enrollment_map: Optional[Dict[int, Enrollment]] = None,
    include_unpublished: bool = False,
) -> CurriculumSubjectResponse:
    unit_q = db.query(CurriculumUnit).filter(CurriculumUnit.subject_id == s.id)
    if not include_unpublished:
        unit_q = unit_q.filter(CurriculumUnit.is_published == True, CurriculumUnit.is_archived == False)
    pub_units = unit_q.all()
    pub_unit_ids = [u.id for u in pub_units]

    lessons_cnt = 0
    if pub_unit_ids:
        lq = db.query(CurriculumLesson).filter(CurriculumLesson.unit_id.in_(pub_unit_ids))
        if not include_unpublished:
            lq = lq.filter(CurriculumLesson.is_published == True, CurriculumLesson.is_archived == False)
        lessons_cnt = lq.count()

    resources, verified_pdfs, web_cnt = _collect_subject_resources(
        db, s, include_unpublished=include_unpublished
    )
    videos_cnt = len(_subject_videos(db, s)) + sum(
        1 for r in resources if r.resource_category == "video_lesson" and r.is_published and not r.is_archived
    )
    quizzes_cnt = len(_subject_quizzes(db, s))
    ver = s.curriculum_version
    enr = enrollment_map.get(s.id) if enrollment_map else None

    has_approved = (len(pub_units) > 0) or (lessons_cnt > 0) or (verified_pdfs > 0) or (videos_cnt > 0) or (quizzes_cnt > 0)
    total_res = verified_pdfs + web_cnt + videos_cnt

    return CurriculumSubjectResponse(
        id=s.id,
        curriculum_version_id=s.curriculum_version_id,
        curriculum_version_code=ver.version_code if ver else None,
        curriculum_version_title=ver.title if ver else None,
        grade_id=s.grade_id,
        stream_id=s.stream_id,
        library_subject_id=s.library_subject_id,
        name=s.name,
        code=s.code,
        grade_level=s.grade_level,
        stream=s.stream,
        description=s.description,
        learning_objectives=s.learning_objectives,
        icon=s.icon,
        color_hex=s.color_hex,
        order_index=s.order_index,
        is_official=s.is_official,
        is_common=bool(s.is_common),
        is_published=bool(s.is_published),
        is_archived=bool(s.is_archived),
        verification_status=s.verification_status,
        resources_count=total_res,
        units_count=len(pub_units),
        lessons_count=lessons_cnt,
        verified_textbooks_count=verified_pdfs,
        web_resources_count=web_cnt,
        videos_count=videos_cnt,
        quizzes_count=quizzes_cnt,
        has_approved_content=has_approved,
        progress_percentage=round(float(enr.progress_percentage or 0.0), 1) if enr else 0.0,
        is_enrolled=enr is not None,
    )


def _sync_subject_to_library(db: Session, cs: CurriculumSubject) -> None:
    """Keeps GradeSubject and library_subjects aligned whenever Admin edits/creates a CurriculumSubject."""
    g_obj = db.query(Grade).filter(Grade.name == cs.grade_level).first()
    if g_obj:
        cs.grade_id = g_obj.id
    st_obj = None
    if cs.grade_level in ("Grade 11", "Grade 12") and cs.stream in ("Natural Science", "Social Science"):
        st_obj = db.query(Stream).filter(Stream.name == cs.stream).first()
        cs.stream_id = st_obj.id if st_obj else None
    else:
        cs.stream_id = None

    if g_obj and not cs.library_subject_id:
        existing_lib = (
            db.query(Subject)
            .filter(
                Subject.grade_id == g_obj.id,
                Subject.stream_id == cs.stream_id,
                func.lower(Subject.code) == cs.code.strip().lower(),
            )
            .first()
        )
        if not existing_lib:
            existing_lib = Subject(
                education_level_id=g_obj.education_level_id,
                grade_id=g_obj.id,
                stream_id=cs.stream_id,
                legacy_curriculum_subject_id=cs.id,
                code=cs.code,
                name=cs.name.split(" (")[0].strip(),
                description=cs.description,
                is_available=bool(cs.is_published and not cs.is_archived),
                icon=cs.icon or "menu_book",
                color_hex=cs.color_hex or "#4338CA",
                display_order=cs.order_index or 1,
                is_official=cs.is_official,
            )
            db.add(existing_lib)
            db.flush()
        cs.library_subject_id = existing_lib.id
    elif cs.library_subject_id:
        lib_sub = db.query(Subject).filter(Subject.id == cs.library_subject_id).first()
        if lib_sub:
            lib_sub.name = cs.name.split(" (")[0].strip()
            lib_sub.description = cs.description
            lib_sub.display_order = cs.order_index or lib_sub.display_order
            lib_sub.is_available = bool(cs.is_published and not cs.is_archived)

    if g_obj:
        gs = (
            db.query(GradeSubject)
            .filter(GradeSubject.curriculum_subject_id == cs.id)
            .first()
        )
        if not gs:
            db.add(
                GradeSubject(
                    grade_id=g_obj.id,
                    stream_id=cs.stream_id,
                    subject_id=cs.library_subject_id,
                    curriculum_subject_id=cs.id,
                    curriculum_version_id=cs.curriculum_version_id,
                    is_common=bool(cs.is_common),
                    display_order=cs.order_index or 1,
                    is_published=bool(cs.is_published),
                    is_archived=bool(cs.is_archived),
                )
            )
        else:
            gs.grade_id = g_obj.id
            gs.stream_id = cs.stream_id
            gs.subject_id = cs.library_subject_id
            gs.curriculum_version_id = cs.curriculum_version_id
            gs.is_common = bool(cs.is_common)
            gs.display_order = cs.order_index or 1
            gs.is_published = bool(cs.is_published)
            gs.is_archived = bool(cs.is_archived)


def _match_videos_to_unit(videos: List[Video], unit: CurriculumUnit) -> List[Video]:
    unit_lower = (unit.title or "").lower()
    unit_prefix = f"unit {unit.unit_number}"
    keywords = [
        w
        for w in re.split(r"[\s,:\-]+", re.sub(r"unit\s*\d+:?", "", unit_lower))
        if len(w) >= 4 and w not in {"the", "and", "for", "with", "from", "into"}
    ]
    matched: List[Video] = []
    for v in videos:
        if v.unit_id == unit.id:
            matched.append(v)
            continue
        if v.unit_id is not None:
            continue
        vu = (v.unit_title or "").lower()
        vt = (v.title or "").lower()
        if unit_prefix in vu or unit_prefix in vt or any(kw in vu or kw in vt for kw in keywords):
            matched.append(v)
    return matched


# ==========================================
# PUBLIC & AUTHENTICATED DISCOVERY ENDPOINTS
# ==========================================

@router.get("/institutions", response_model=List[InstitutionResponse])
def get_institutions(db: Session = Depends(get_db)):
    return db.query(Institution).all()


@router.get("/grades", response_model=List[CurriculumGradeSummary])
def get_curriculum_grades(db: Session = Depends(get_db)):
    grades = db.query(Grade).order_by(Grade.grade_number.asc()).all()
    subjs = (
        db.query(CurriculumSubject)
        .filter(CurriculumSubject.is_archived == False)
        .all()
    )
    out: List[CurriculumGradeSummary] = []
    for g in grades:
        g_subs = [s for s in subjs if s.grade_id == g.id or (s.grade_level or "").lower() == g.name.lower()]
        pub_cnt = sum(1 for s in g_subs if s.is_published)
        out.append(
            CurriculumGradeSummary(
                id=g.id,
                slug=g.slug,
                name=g.name,
                grade_number=g.grade_number,
                description=g.description,
                requires_stream=g.grade_number in (11, 12),
                subjects_count=len(g_subs),
                published_subjects_count=pub_cnt,
            )
        )
    return out


@router.get("/streams", response_model=List[CurriculumStreamSummary])
def get_curriculum_streams(db: Session = Depends(get_db)):
    rows = db.query(Stream).order_by(Stream.display_order.asc()).all()
    return [
        CurriculumStreamSummary(
            id=r.id,
            slug=r.slug,
            name=r.name,
            description=r.description,
            icon=r.icon,
            accent_color=r.accent_color,
        )
        for r in rows
    ]


@router.get("/versions", response_model=List[CurriculumVersionResponse])
def list_curriculum_versions(db: Session = Depends(get_db)):
    versions = db.query(CurriculumVersion).order_by(CurriculumVersion.id.asc()).all()
    out: List[CurriculumVersionResponse] = []
    for v in versions:
        cnt = (
            db.query(CurriculumSubject)
            .filter(CurriculumSubject.curriculum_version_id == v.id, CurriculumSubject.is_archived == False)
            .count()
        )
        out.append(
            CurriculumVersionResponse(
                id=v.id,
                institution_id=v.institution_id,
                education_level_id=v.education_level_id,
                version_code=v.version_code,
                title=v.title,
                education_level=v.education_level,
                effective_year=v.effective_year,
                effective_from=v.effective_from,
                status=v.status,
                is_default=bool(v.is_default),
                description=v.description,
                subjects_count=cnt,
            )
        )
    return out


@router.get("/subjects", response_model=List[CurriculumSubjectResponse])
def get_curriculum_subjects(
    grade_level: Optional[str] = Query(None, description="e.g. Grade 9, Grade 10, Grade 11, Grade 12"),
    stream: Optional[str] = Query(None, description="e.g. Natural Science, Social Science"),
    include_common: bool = Query(True),
    has_content_only: bool = Query(False),
    search: Optional[str] = None,
    include_unpublished: bool = False,
    db: Session = Depends(get_db),
    current_user: Optional[User] = Depends(get_current_user_optional),
):
    query = db.query(CurriculumSubject).options(joinedload(CurriculumSubject.curriculum_version))

    can_see_unpub = include_unpublished and current_user is not None and current_user.role == "admin"
    if not can_see_unpub:
        query = query.filter(CurriculumSubject.is_published == True, CurriculumSubject.is_archived == False)

    norm_grade = _norm_grade(grade_level)
    if norm_grade:
        query = query.filter(func.lower(CurriculumSubject.grade_level) == norm_grade.lower())

    # Apply stream ONLY for Grade 11 & Grade 12 (never filter Grade 9/10 by Natural/Social stream)
    if norm_grade in ("Grade 11", "Grade 12") and stream:
        norm_st = _norm_stream(stream, norm_grade)
        if norm_st in ("Natural Science", "Social Science"):
            if include_common:
                query = query.filter(
                    or_(
                        func.lower(CurriculumSubject.stream) == norm_st.lower(),
                        (CurriculumSubject.is_common == True) & (func.lower(CurriculumSubject.stream) == "general"),
                    )
                )
            else:
                query = query.filter(func.lower(CurriculumSubject.stream) == norm_st.lower())
    elif stream and norm_grade not in ("Grade 9", "Grade 10"):
        query = query.filter(CurriculumSubject.stream.ilike(f"%{stream.strip()}%"))

    if search and search.strip():
        term = f"%{search.strip()}%"
        query = query.filter(
            or_(
                CurriculumSubject.name.ilike(term),
                CurriculumSubject.code.ilike(term),
                CurriculumSubject.description.ilike(term),
            )
        )

    subjects = query.order_by(CurriculumSubject.order_index.asc(), CurriculumSubject.name.asc()).all()

    enrollment_map: Dict[int, Enrollment] = {}
    if current_user is not None and subjects:
        s_ids = [s.id for s in subjects]
        for en in (
            db.query(Enrollment)
            .filter(Enrollment.student_id == current_user.id, Enrollment.subject_id.in_(s_ids))
            .all()
        ):
            if en.subject_id:
                enrollment_map[en.subject_id] = en

    result = [_build_subject_summary(db, s, enrollment_map=enrollment_map, include_unpublished=can_see_unpub) for s in subjects]
    if has_content_only:
        result = [item for item in result if item.has_approved_content]
    return result


@router.get("/subjects/{subject_id}", response_model=CurriculumSubjectDetailResponse)
def get_subject_detail(
    subject_id: int,
    include_unpublished: bool = False,
    db: Session = Depends(get_db),
    current_user: Optional[User] = Depends(get_current_user_optional),
):
    subj = (
        db.query(CurriculumSubject)
        .options(joinedload(CurriculumSubject.curriculum_version))
        .filter(CurriculumSubject.id == subject_id)
        .first()
    )
    if not subj or subj.is_archived:
        raise HTTPException(status_code=404, detail="Curriculum subject not found")

    is_admin = current_user is not None and current_user.role == "admin"
    show_unpub = include_unpublished and is_admin
    if not subj.is_published and not is_admin:
        raise HTTPException(status_code=404, detail="Curriculum subject is not published")

    completed_lesson_ids: Set[int] = set()
    prog_by_lesson_id: Dict[int, LessonProgress] = {}
    prog_by_lib_id: Dict[int, ReadingProgress] = {}
    enrollment_map: Dict[int, Enrollment] = {}

    if current_user is not None:
        enr = (
            db.query(Enrollment)
            .filter(Enrollment.student_id == current_user.id, Enrollment.subject_id == subj.id)
            .first()
        )
        if enr:
            enrollment_map[subj.id] = enr
        for lp in db.query(LessonProgress).filter(
            LessonProgress.student_id == current_user.id,
            LessonProgress.curriculum_lesson_id.isnot(None),
        ).all():
            if lp.curriculum_lesson_id:
                prog_by_lesson_id[lp.curriculum_lesson_id] = lp
                if lp.is_completed:
                    completed_lesson_ids.add(lp.curriculum_lesson_id)
        for rp in db.query(ReadingProgress).filter(ReadingProgress.user_id == current_user.id).all():
            prog_by_lib_id[rp.resource_id] = rp

    summary = _build_subject_summary(db, subj, enrollment_map=enrollment_map, include_unpublished=show_unpub)
    resources, _, _ = _collect_subject_resources(db, subj, prog_by_lib_id=prog_by_lib_id, include_unpublished=show_unpub)
    videos = _subject_videos(db, subj)
    quizzes = _subject_quizzes(db, subj)

    res_by_id = {r.id: r for r in resources}
    res_by_lib = {r.library_resource_id: r for r in resources if r.library_resource_id}
    vid_by_id = {v.id: v for v in videos}
    quiz_by_id = {q.id: q for q in quizzes}

    unit_q = db.query(CurriculumUnit).filter(CurriculumUnit.subject_id == subj.id)
    if not show_unpub:
        unit_q = unit_q.filter(CurriculumUnit.is_published == True, CurriculumUnit.is_archived == False)
    units_rows = unit_q.order_by(CurriculumUnit.unit_number.asc()).all()

    unit_responses: List[CurriculumUnitResponse] = []
    flat_lessons: List[CurriculumLessonResponse] = []

    for u in units_rows:
        lq = db.query(CurriculumLesson).filter(CurriculumLesson.unit_id == u.id)
        if not show_unpub:
            lq = lq.filter(CurriculumLesson.is_published == True, CurriculumLesson.is_archived == False)
        lesson_rows = lq.order_by(CurriculumLesson.lesson_number.asc()).all()

        u_lessons: List[CurriculumLessonResponse] = []
        completed_in_unit = 0
        for idx, l in enumerate(lesson_rows):
            lp = prog_by_lesson_id.get(l.id)
            is_comp = l.id in completed_lesson_ids
            if is_comp:
                completed_in_unit += 1
            linked_res = res_by_lib.get(l.resource_id) if l.resource_id else None
            linked_vid = _serialize_video(vid_by_id[l.video_id]) if (l.video_id and l.video_id in vid_by_id) else None
            linked_qz = _serialize_quiz(db, quiz_by_id[l.quiz_id]) if (l.quiz_id and l.quiz_id in quiz_by_id) else None

            l_resp = CurriculumLessonResponse(
                id=l.id,
                unit_id=l.unit_id,
                lesson_number=l.lesson_number,
                title=l.title,
                content_summary=l.content_summary,
                content_body=l.content_body,
                key_concepts=l.key_concepts,
                learning_outcomes=l.learning_outcomes,
                textbook_pages=l.textbook_pages,
                practice_questions=_safe_parse_questions(l.practice_questions_json),
                video_id=l.video_id,
                resource_id=l.resource_id,
                library_resource_id=linked_res.library_resource_id if linked_res else l.resource_id,
                quiz_id=l.quiz_id,
                estimated_minutes=int(l.estimated_minutes or 20),
                is_published=bool(l.is_published),
                is_archived=bool(l.is_archived),
                is_completed=is_comp,
                watched_seconds=int(lp.watched_seconds or 0) if lp else 0,
                last_position_seconds=int(lp.last_position_seconds or 0) if lp else 0,
                prev_lesson_id=lesson_rows[idx - 1].id if idx > 0 else None,
                next_lesson_id=lesson_rows[idx + 1].id if idx < len(lesson_rows) - 1 else None,
                linked_resource=linked_res,
                linked_video=linked_vid,
                linked_quiz=linked_qz,
            )
            u_lessons.append(l_resp)
            flat_lessons.append(l_resp)

        unit_videos = [_serialize_video(v) for v in _match_videos_to_unit(videos, u)]
        unit_resources = [r for r in resources if r.unit_id == u.id]
        unit_quizzes = [_serialize_quiz(db, q) for q in quizzes if q.curriculum_unit_id == u.id]

        unit_responses.append(
            CurriculumUnitResponse(
                id=u.id,
                subject_id=u.subject_id,
                unit_number=u.unit_number,
                title=u.title,
                description=u.description,
                learning_objectives=u.learning_objectives or u.competencies,
                competencies=u.competencies,
                textbook_chapter=u.textbook_chapter,
                textbook_page_range=u.textbook_page_range,
                estimated_periods=int(u.estimated_periods or 12),
                is_published=bool(u.is_published),
                is_archived=bool(u.is_archived),
                lessons=u_lessons,
                completed_lessons_count=completed_in_unit,
                resources=unit_resources,
                videos=unit_videos,
                quizzes=unit_quizzes,
            )
        )

    continue_lesson = next((l for l in flat_lessons if not l.is_completed), flat_lessons[0] if flat_lessons else None)
    textbooks = [r for r in resources if r.resource_category in ("direct_pdf", "uploaded_pdf")]
    web_resources = [r for r in resources if r.resource_category in ("textbook_webpage", "external_website")]

    return CurriculumSubjectDetailResponse(
        **summary.model_dump(),
        units=unit_responses,
        resources=resources,
        textbooks=textbooks,
        web_resources=web_resources,
        videos=[_serialize_video(v) for v in videos],
        quizzes=[_serialize_quiz(db, q) for q in quizzes],
        continue_lesson=continue_lesson,
    )


@router.get("/units/{unit_id}", response_model=CurriculumUnitResponse)
def get_unit_detail(
    unit_id: int,
    db: Session = Depends(get_db),
    current_user: Optional[User] = Depends(get_current_user_optional),
):
    u = db.query(CurriculumUnit).filter(CurriculumUnit.id == unit_id, CurriculumUnit.is_archived == False).first()
    if not u:
        raise HTTPException(status_code=404, detail="Curriculum unit not found")
    detail = get_subject_detail(u.subject_id, db=db, current_user=current_user)
    match = next((item for item in detail.units if item.id == unit_id), None)
    if not match:
        raise HTTPException(status_code=404, detail="Published curriculum unit not found")
    return match


@router.get("/lessons/{lesson_id}", response_model=CurriculumLessonResponse)
def get_lesson_detail(
    lesson_id: int,
    db: Session = Depends(get_db),
    current_user: Optional[User] = Depends(get_current_user_optional),
):
    l = db.query(CurriculumLesson).filter(CurriculumLesson.id == lesson_id, CurriculumLesson.is_archived == False).first()
    if not l or not l.unit:
        raise HTTPException(status_code=404, detail="Curriculum lesson not found")
    detail = get_subject_detail(l.unit.subject_id, db=db, current_user=current_user)
    for unit in detail.units:
        for item in unit.lessons:
            if item.id == lesson_id:
                return item
    raise HTTPException(status_code=404, detail="Published curriculum lesson not found")


@router.get("/continue-learning", response_model=List[CurriculumContinueItem])
def get_continue_learning(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    items: List[CurriculumContinueItem] = []

    # 1. Recent curriculum lesson progress (prioritize incomplete lessons)
    lps = (
        db.query(LessonProgress)
        .filter(
            LessonProgress.student_id == current_user.id,
            LessonProgress.curriculum_lesson_id.isnot(None),
        )
        .order_by(LessonProgress.is_completed.asc(), LessonProgress.id.desc())
        .limit(5)
        .all()
    )
    seen_subjects: Set[int] = set()
    for lp in lps:
        lesson = db.query(CurriculumLesson).filter(CurriculumLesson.id == lp.curriculum_lesson_id).first()
        if not lesson or not lesson.unit or not lesson.unit.subject:
            continue
        unit = lesson.unit
        subj = unit.subject
        if subj.is_archived:
            continue
        enr = db.query(Enrollment).filter(Enrollment.student_id == current_user.id, Enrollment.subject_id == subj.id).first()
        seen_subjects.add(subj.id)
        items.append(
            CurriculumContinueItem(
                item_type="lesson",
                subject_id=subj.id,
                subject_name=subj.name,
                grade_level=subj.grade_level,
                stream=subj.stream,
                unit_id=unit.id,
                unit_title=unit.title,
                lesson_id=lesson.id,
                title=lesson.title,
                subtitle=f"Unit {unit.unit_number}: {unit.title}",
                progress_percentage=round(float(enr.progress_percentage or 0.0), 1) if enr else (100.0 if lp.is_completed else 25.0),
            )
        )

    # 2. Recent textbook reading progress linked to curriculum subjects
    rps = (
        db.query(ReadingProgress)
        .filter(ReadingProgress.user_id == current_user.id, ReadingProgress.is_completed == False)
        .order_by(ReadingProgress.last_opened_at.desc())
        .limit(4)
        .all()
    )
    for rp in rps:
        lr = db.query(Resource).filter(Resource.id == rp.resource_id).first()
        if not lr or not lr.subject_id:
            continue
        cs = db.query(CurriculumSubject).filter(CurriculumSubject.library_subject_id == lr.subject_id).first()
        if not cs or cs.is_archived:
            continue
        items.append(
            CurriculumContinueItem(
                item_type="textbook",
                subject_id=cs.id,
                subject_name=cs.name,
                grade_level=cs.grade_level,
                stream=cs.stream,
                library_resource_id=lr.id,
                title=lr.title,
                subtitle=f"Textbook Page {rp.current_page} / {rp.total_pages}",
                progress_percentage=round(float(rp.progress_percentage or 0.0), 1),
            )
        )

    # 3. Enrolled subjects without lesson progress yet
    for enr in (
        db.query(Enrollment)
        .filter(Enrollment.student_id == current_user.id, Enrollment.subject_id.isnot(None))
        .order_by(Enrollment.enrolled_at.desc())
        .limit(4)
        .all()
    ):
        if not enr.subject_id or enr.subject_id in seen_subjects:
            continue
        subj = enr.subject
        if not subj or subj.is_archived:
            continue
        items.append(
            CurriculumContinueItem(
                item_type="subject",
                subject_id=subj.id,
                subject_name=subj.name,
                grade_level=subj.grade_level,
                stream=subj.stream,
                title=subj.name,
                subtitle=f"{subj.grade_level} • Enrolled subject",
                progress_percentage=round(float(enr.progress_percentage or 0.0), 1),
            )
        )

    return items[:6]


@router.get("/universities/programs", response_model=List[UniversityProgramResponse])
def get_university_programs(
    institution_code: Optional[str] = Query(None, description="e.g. AAU, ASTU"),
    department: Optional[str] = None,
    db: Session = Depends(get_db),
):
    query = db.query(UniversityProgram)
    if institution_code:
        query = query.join(Institution).filter(Institution.code.ilike(f"%{institution_code}%"))
    if department:
        query = query.filter(UniversityProgram.department.ilike(f"%{department}%"))
    return query.all()


@router.get("/universities/programs/{program_id}/courses", response_model=List[UniversityCourseResponse])
def get_program_courses(
    program_id: int,
    year_level: Optional[int] = None,
    semester: Optional[int] = None,
    db: Session = Depends(get_db),
):
    query = db.query(UniversityCourse).filter(UniversityCourse.program_id == program_id)
    if year_level:
        query = query.filter(UniversityCourse.year_level == year_level)
    if semester:
        query = query.filter(UniversityCourse.semester == semester)
    return query.order_by(UniversityCourse.year_level, UniversityCourse.semester, UniversityCourse.course_code).all()


@router.get("/resources", response_model=List[CurriculumResourceResponse])
def get_curriculum_resources(
    subject_id: Optional[int] = None,
    course_id: Optional[int] = None,
    resource_type: Optional[str] = None,
    verified_only: bool = False,
    search: Optional[str] = None,
    db: Session = Depends(get_db),
):
    query = db.query(CurriculumResource).filter(
        CurriculumResource.is_published == True,
        CurriculumResource.is_archived == False,
    )
    if subject_id:
        query = query.filter(CurriculumResource.subject_id == subject_id)
    if course_id:
        query = query.filter(CurriculumResource.university_course_id == course_id)
    if resource_type:
        query = query.filter(CurriculumResource.resource_type.ilike(f"%{resource_type}%"))
    if verified_only:
        query = query.filter(CurriculumResource.is_verified == True)
    if search:
        query = query.filter(CurriculumResource.title.ilike(f"%{search}%"))
    rows = query.order_by(CurriculumResource.created_at.desc()).all()
    return [_serialize_curr_resource(r) for r in rows]


# ==========================================
# SUBJECT & LESSON PROGRESS SYSTEM
# ==========================================

@router.get("/subjects/{subject_id}/enrollment", response_model=CurriculumEnrollmentStatus)
def get_subject_enrollment_status(
    subject_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    enrollment = (
        db.query(Enrollment)
        .filter(Enrollment.student_id == current_user.id, Enrollment.subject_id == subject_id)
        .first()
    )
    if not enrollment:
        return CurriculumEnrollmentStatus(is_enrolled=False, is_completed=False, progress_percentage=0.0)
    return CurriculumEnrollmentStatus(
        is_enrolled=True,
        is_completed=enrollment.is_completed,
        progress_percentage=enrollment.progress_percentage or 0.0,
        enrolled_at=enrollment.enrolled_at,
    )


@router.post("/subjects/{subject_id}/enroll", response_model=CurriculumEnrollmentResponse)
def enroll_in_subject(
    subject_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    subject = db.query(CurriculumSubject).filter(CurriculumSubject.id == subject_id).first()
    if not subject:
        raise HTTPException(status_code=404, detail="Curriculum subject not found")

    existing = (
        db.query(Enrollment)
        .filter(Enrollment.student_id == current_user.id, Enrollment.subject_id == subject_id)
        .first()
    )
    if existing:
        return existing

    enrollment = Enrollment(
        student_id=current_user.id,
        subject_id=subject_id,
        progress_percentage=0.0,
        is_completed=False,
    )
    db.add(enrollment)
    db.commit()
    db.refresh(enrollment)
    return enrollment


@router.get("/universities/courses/{course_id}/enrollment", response_model=CurriculumEnrollmentStatus)
def get_university_course_enrollment(
    course_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    enrollment = (
        db.query(Enrollment)
        .filter(Enrollment.student_id == current_user.id, Enrollment.university_course_id == course_id)
        .first()
    )
    if not enrollment:
        return CurriculumEnrollmentStatus(is_enrolled=False, is_completed=False, progress_percentage=0.0)
    return CurriculumEnrollmentStatus(
        is_enrolled=True,
        is_completed=enrollment.is_completed,
        progress_percentage=enrollment.progress_percentage or 0.0,
        enrolled_at=enrollment.enrolled_at,
    )


@router.post("/universities/courses/{course_id}/enroll", response_model=CurriculumEnrollmentResponse)
def enroll_in_university_course(
    course_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    u_course = db.query(UniversityCourse).filter(UniversityCourse.id == course_id).first()
    if not u_course:
        raise HTTPException(status_code=404, detail="University course not found")

    existing = (
        db.query(Enrollment)
        .filter(Enrollment.student_id == current_user.id, Enrollment.university_course_id == course_id)
        .first()
    )
    if existing:
        return existing

    enrollment = Enrollment(
        student_id=current_user.id,
        university_course_id=course_id,
        progress_percentage=0.0,
        is_completed=False,
    )
    db.add(enrollment)
    db.commit()
    db.refresh(enrollment)
    return enrollment


@router.post("/lessons/{lesson_id}/progress")
def record_curriculum_lesson_progress(
    lesson_id: int,
    progress_in: LessonProgressRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    lesson = db.query(CurriculumLesson).filter(CurriculumLesson.id == lesson_id).first()
    if not lesson:
        raise HTTPException(status_code=404, detail="Curriculum lesson not found")

    rec = (
        db.query(LessonProgress)
        .filter(LessonProgress.student_id == current_user.id, LessonProgress.curriculum_lesson_id == lesson_id)
        .first()
    )

    if not rec:
        rec = LessonProgress(
            student_id=current_user.id,
            curriculum_lesson_id=lesson_id,
            is_completed=progress_in.is_completed,
            watched_seconds=progress_in.watched_seconds,
            last_position_seconds=progress_in.last_position_seconds,
            completed_at=datetime.now(timezone.utc) if progress_in.is_completed else None,
        )
        db.add(rec)
    else:
        rec.is_completed = progress_in.is_completed
        rec.watched_seconds = max(int(rec.watched_seconds or 0), int(progress_in.watched_seconds or 0))
        rec.last_position_seconds = int(progress_in.last_position_seconds or rec.last_position_seconds or 0)
        if progress_in.is_completed and not rec.completed_at:
            rec.completed_at = datetime.now(timezone.utc)

    db.commit()

    pct = 0.0
    unit = lesson.unit
    if unit and unit.subject_id:
        subject = unit.subject
        pub_units = [u for u in subject.units if u.is_published and not u.is_archived]
        all_lessons = [l for u in pub_units for l in u.lessons if l.is_published and not l.is_archived]
        if all_lessons:
            lesson_ids = [l.id for l in all_lessons]
            completed_count = (
                db.query(LessonProgress)
                .filter(
                    LessonProgress.student_id == current_user.id,
                    LessonProgress.curriculum_lesson_id.in_(lesson_ids),
                    LessonProgress.is_completed == True,
                )
                .count()
            )
            pct = round((completed_count / len(all_lessons)) * 100, 1)

            enrollment = (
                db.query(Enrollment)
                .filter(Enrollment.student_id == current_user.id, Enrollment.subject_id == subject.id)
                .first()
            )
            if not enrollment:
                enrollment = Enrollment(
                    student_id=current_user.id,
                    subject_id=subject.id,
                    progress_percentage=pct,
                    is_completed=(pct >= 100.0),
                )
                db.add(enrollment)
            else:
                enrollment.progress_percentage = pct
                enrollment.is_completed = pct >= 100.0
            db.commit()

    return {"status": "success", "is_completed": rec.is_completed, "progress_percentage": pct}


@router.get("/my-enrollments")
def get_student_enrollments(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    enrollments = db.query(Enrollment).filter(Enrollment.student_id == current_user.id).all()
    results = []
    for e in enrollments:
        if e.subject_id:
            s = e.subject
            if s:
                results.append(
                    {
                        "type": "subject",
                        "enrollment_id": e.id,
                        "id": s.id,
                        "title": s.name,
                        "code": s.code,
                        "grade_level": s.grade_level,
                        "stream": s.stream,
                        "progress_percentage": e.progress_percentage or 0.0,
                        "is_completed": e.is_completed,
                        "color_hex": s.color_hex,
                        "icon": s.icon,
                    }
                )
        elif e.university_course_id:
            uc = e.university_course
            if uc:
                results.append(
                    {
                        "type": "university_course",
                        "enrollment_id": e.id,
                        "id": uc.id,
                        "title": uc.course_title,
                        "code": uc.course_code,
                        "credit_hours": uc.credit_hours,
                        "department": uc.program.department if uc.program else "University",
                        "progress_percentage": e.progress_percentage or 0.0,
                        "is_completed": e.is_completed,
                    }
                )
        elif e.course_id:
            c = e.course
            if c:
                results.append(
                    {
                        "type": "course",
                        "enrollment_id": e.id,
                        "id": c.id,
                        "title": c.title,
                        "level": c.level,
                        "progress_percentage": e.progress_percentage or 0.0,
                        "is_completed": e.is_completed,
                    }
                )
    return results


@router.get("/search", response_model=UnifiedSearchResponse)
def unified_curriculum_search(
    q: str = Query(..., min_length=1),
    db: Session = Depends(get_db),
):
    term = f"%{q.strip()}%"
    results: List[UnifiedSearchResultItem] = []

    subjects = (
        db.query(CurriculumSubject)
        .filter(
            CurriculumSubject.is_published == True,
            CurriculumSubject.is_archived == False,
            CurriculumSubject.name.ilike(term) | CurriculumSubject.description.ilike(term) | CurriculumSubject.code.ilike(term),
        )
        .limit(8)
        .all()
    )
    for s in subjects:
        results.append(
            UnifiedSearchResultItem(
                id=s.id,
                category="School Subject",
                title=s.name,
                subtitle=f"{s.grade_level} • {s.stream}",
                badge=s.grade_level,
                grade_or_level=s.grade_level,
                target_type="subject",
                target_id=s.id,
            )
        )

    units = (
        db.query(CurriculumUnit)
        .filter(
            CurriculumUnit.is_published == True,
            CurriculumUnit.is_archived == False,
            CurriculumUnit.title.ilike(term) | CurriculumUnit.description.ilike(term),
        )
        .limit(8)
        .all()
    )
    for u in units:
        sub_name = u.subject.name if u.subject else "Subject"
        results.append(
            UnifiedSearchResultItem(
                id=u.id,
                category="Curriculum Unit",
                title=f"Unit {u.unit_number}: {u.title}",
                subtitle=f"Belongs to {sub_name} ({u.subject.grade_level if u.subject else ''})",
                badge=f"Unit {u.unit_number}",
                grade_or_level=u.subject.grade_level if u.subject else None,
                target_type="unit",
                target_id=u.id,
                parent_id=u.subject_id,
            )
        )

    lessons = (
        db.query(CurriculumLesson)
        .filter(
            CurriculumLesson.is_published == True,
            CurriculumLesson.is_archived == False,
            CurriculumLesson.title.ilike(term) | CurriculumLesson.content_summary.ilike(term),
        )
        .limit(8)
        .all()
    )
    for l in lessons:
        u_title = l.unit.title if l.unit else ""
        results.append(
            UnifiedSearchResultItem(
                id=l.id,
                category="Chapter / Lesson",
                title=l.title,
                subtitle=f"Unit {l.unit.unit_number if l.unit else ''}: {u_title}",
                badge="Lesson",
                target_type="chapter",
                target_id=l.id,
                parent_id=l.unit.subject_id if l.unit else None,
            )
        )

    progs = (
        db.query(UniversityProgram)
        .filter(UniversityProgram.department.ilike(term) | UniversityProgram.faculty_or_college.ilike(term))
        .limit(5)
        .all()
    )
    for p in progs:
        results.append(
            UnifiedSearchResultItem(
                id=p.id,
                category="University Department",
                title=p.department,
                subtitle=f"{p.faculty_or_college} • {p.institution.name if p.institution else ''}",
                badge="University",
                grade_or_level="Higher Education",
                target_type="department",
                target_id=p.id,
            )
        )

    uni_courses = (
        db.query(UniversityCourse)
        .filter(UniversityCourse.course_title.ilike(term) | UniversityCourse.course_code.ilike(term))
        .limit(8)
        .all()
    )
    for uc in uni_courses:
        dept = uc.program.department if uc.program else "University"
        results.append(
            UnifiedSearchResultItem(
                id=uc.id,
                category="University Course",
                title=f"{uc.course_code}: {uc.course_title}",
                subtitle=f"{dept} • {uc.credit_hours} Cr. Hrs • Year {uc.year_level} Sem {uc.semester}",
                badge=uc.course_code,
                grade_or_level="University",
                target_type="university_course",
                target_id=uc.id,
                parent_id=uc.program_id,
            )
        )

    courses = (
        db.query(Course)
        .filter(
            Course.deleted_at.is_(None),
            Course.is_published == True,
            Course.title.ilike(term) | Course.description.ilike(term) | Course.tags.ilike(term),
        )
        .limit(5)
        .all()
    )
    for c in courses:
        results.append(
            UnifiedSearchResultItem(
                id=c.id,
                category="Course",
                title=c.title,
                subtitle=f"Level: {c.level} • {c.estimated_hours} Hours",
                badge=c.level,
                target_type="course",
                target_id=c.id,
            )
        )

    return UnifiedSearchResponse(query=q, total_results=len(results), results=results)


@router.get("/tvet/sectors", response_model=List[TvetSectorResponse])
def get_tvet_sectors():
    return [
        TvetSectorResponse(
            id="ict",
            title="Information & Communication Technology",
            icon="computer",
            description="Hardware maintenance, network infrastructure, database management, and software support.",
            qualifications=["Level I - IT Assistance", "Level II - Hardware & Network Support", "Level III - Database Admin", "Level IV - System Administration"],
            programs=["IT Support Service", "Network Administration", "Database Administration", "Web & Mobile Applications"],
        ),
        TvetSectorResponse(
            id="construction",
            title="Construction & Civil Works",
            icon="construction",
            description="Building construction, surveying, architectural drafting, plumbing, and masonry.",
            qualifications=["Level I - Basic Masonry", "Level II - Building Construction", "Level III - Surveying & Draftsperson", "Level IV - Construction Supervision"],
            programs=["Building Construction Technology", "Surveying Technology", "Drafting & Architectural Design", "Sanitary & Plumbing"],
        ),
        TvetSectorResponse(
            id="electrical",
            title="Electrical & Electronics",
            icon="electric_bolt",
            description="Domestic electrical installation, industrial motor control, power distribution, and electronics servicing.",
            qualifications=["Level I - Basic Electrical Works", "Level II - Domestic Installation", "Level III - Industrial Electrical Systems", "Level IV - Power Systems"],
            programs=["Electrical / Electronics Technology", "Industrial Control Systems", "Renewable Energy / Solar Installation", "Electronics Maintenance"],
        ),
        TvetSectorResponse(
            id="automotive",
            title="Automotive Technology",
            icon="directions_car",
            description="Vehicle engine overhaul, automotive diagnostics, braking systems, and auto electrical wiring.",
            qualifications=["Level I - Auto Servicing", "Level II - Automotive Mechanics", "Level III - Advanced Diagnostics", "Level IV - Fleet Maintenance"],
            programs=["Automotive Powertrain Service", "Auto Electricity & Electronics", "Heavy Duty Machinery Maintenance", "Chassis & Transmission"],
        ),
        TvetSectorResponse(
            id="agriculture",
            title="Agriculture & Agro-Processing",
            icon="eco",
            description="Horticulture, animal health, crop production, dairy farming, and modern irrigation management.",
            qualifications=["Level I - Basic Farming", "Level II - Animal Husbandry", "Level III - Crop & Soil Tech", "Level IV - Agricultural Management"],
            programs=["Crop Production & Protection", "Animal Health & Production", "Agro-Processing & Value Addition", "Irrigation & Drainage"],
        ),
        TvetSectorResponse(
            id="business",
            title="Business & Finance",
            icon="account_balance",
            description="Financial bookkeeping, office management, secretarial services, and customer care.",
            qualifications=["Level I - Basic Office Records", "Level II - Bookkeeping", "Level III - Accounting & Finance", "Level IV - Business Operations"],
            programs=["Accounting & Budget Service", "Marketing & Sales Management", "Purchasing & Supply Chain", "Secretarial & Office Administration"],
        ),
        TvetSectorResponse(
            id="hospitality",
            title="Hospitality & Tourism",
            icon="restaurant",
            description="Food preparation, professional culinary arts, hotel front desk, and Ethiopian tour guiding.",
            qualifications=["Level I - Kitchen Assistant", "Level II - Commercial Cooking", "Level III - Food & Beverage Service", "Level IV - Hotel Management"],
            programs=["Food Preparation & Culinary Arts", "Hotel Front Office Operations", "Tour Guiding & Tourism Management", "Housekeeping & Laundry"],
        ),
    ]


# ==========================================
# ADMIN CURRICULUM MANAGER (ADMIN ONLY)
# ==========================================

@router.get("/admin/coverage-report", response_model=CoverageReportResponse)
def admin_curriculum_coverage_report(
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    subjects = (
        db.query(CurriculumSubject)
        .filter(CurriculumSubject.is_archived == False)
        .order_by(CurriculumSubject.grade_level.asc(), CurriculumSubject.stream.asc(), CurriculumSubject.order_index.asc())
        .all()
    )
    groups: Dict[str, List[CoverageSubjectItem]] = {label: [] for _, _, label in ALL_COVERAGE_GROUPS}
    items: List[CoverageSubjectItem] = []
    broken_total = 0

    for s in subjects:
        summary = _build_subject_summary(db, s, include_unpublished=True)
        broken_cnt = (
            db.query(CurriculumResource)
            .filter(
                CurriculumResource.subject_id == s.id,
                CurriculumResource.is_archived == False,
                or_(
                    CurriculumResource.http_status_code >= 400,
                    CurriculumResource.verification_status.ilike("%Broken%"),
                ),
            )
            .count()
        )
        broken_total += broken_cnt
        missing: List[str] = []
        if summary.units_count == 0:
            missing.append("Units")
        if summary.lessons_count == 0:
            missing.append("Lessons")
        if summary.verified_textbooks_count == 0:
            missing.append("Verified Textbook PDF")
        if summary.videos_count == 0:
            missing.append("Video Lessons")
        if summary.quizzes_count == 0:
            missing.append("Quizzes")

        item = CoverageSubjectItem(
            subject_id=s.id,
            code=s.code,
            name=s.name,
            grade_level=s.grade_level,
            stream=s.stream,
            is_common=bool(s.is_common),
            is_published=bool(s.is_published),
            units_count=summary.units_count,
            lessons_count=summary.lessons_count,
            verified_textbooks_count=summary.verified_textbooks_count,
            web_resources_count=summary.web_resources_count,
            videos_count=summary.videos_count,
            quizzes_count=summary.quizzes_count,
            broken_links_count=broken_cnt,
            missing_items=missing,
        )
        items.append(item)

        placed = False
        for g_name, st_name, label in ALL_COVERAGE_GROUPS:
            if s.grade_level == g_name and (st_name is None or s.stream == st_name):
                groups[label].append(item)
                placed = True
                break
        if not placed:
            groups.setdefault(f"{s.grade_level} • {s.stream}", []).append(item)

    return CoverageReportResponse(
        total_subjects=len(items),
        subjects_with_units=sum(1 for x in items if x.units_count > 0),
        subjects_with_lessons=sum(1 for x in items if x.lessons_count > 0),
        subjects_with_verified_textbooks=sum(1 for x in items if x.verified_textbooks_count > 0),
        subjects_with_videos=sum(1 for x in items if x.videos_count > 0),
        subjects_with_quizzes=sum(1 for x in items if x.quizzes_count > 0),
        broken_links_total=broken_total,
        groups=groups,
        items=items,
    )


@router.get("/admin/subjects", response_model=List[CurriculumSubjectResponse])
def admin_list_subjects(
    grade_level: Optional[str] = None,
    stream: Optional[str] = None,
    include_archived: bool = False,
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    q = db.query(CurriculumSubject).options(joinedload(CurriculumSubject.curriculum_version))
    if not include_archived:
        q = q.filter(CurriculumSubject.is_archived == False)
    if grade_level:
        norm_g = _norm_grade(grade_level)
        if norm_g:
            q = q.filter(func.lower(CurriculumSubject.grade_level) == norm_g.lower())
    if stream and (_norm_grade(grade_level) in ("Grade 11", "Grade 12", None)):
        norm_st = _norm_stream(stream, _norm_grade(grade_level))
        if norm_st:
            q = q.filter(func.lower(CurriculumSubject.stream) == norm_st.lower())
    subjs = q.order_by(CurriculumSubject.grade_level.asc(), CurriculumSubject.order_index.asc(), CurriculumSubject.name.asc()).all()
    return [_build_subject_summary(db, s, include_unpublished=True) for s in subjs]


@router.post("/admin/versions", response_model=CurriculumVersionResponse, status_code=status.HTTP_201_CREATED)
def admin_create_version(
    req: CurriculumVersionCreate,
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    inst = (
        db.query(Institution).filter(Institution.id == req.institution_id).first()
        if req.institution_id
        else db.query(Institution).filter(Institution.code == "MOE").first()
    )
    if not inst:
        inst = db.query(Institution).first()
    if not inst:
        raise HTTPException(status_code=404, detail="No institution exists for curriculum version")

    if req.is_default:
        db.query(CurriculumVersion).update({"is_default": False})

    v = CurriculumVersion(
        institution_id=inst.id,
        education_level_id=req.education_level_id,
        version_code=req.version_code.strip().upper(),
        title=req.title.strip(),
        education_level=req.education_level.strip(),
        effective_year=req.effective_year.strip(),
        status=req.status.strip(),
        is_default=req.is_default,
        description=req.description,
    )
    db.add(v)
    db.flush()
    _log_admin_audit(db, admin, "CURRICULUM_VERSION_CREATED", "curriculum_version", v.id, metadata={"code": v.version_code})
    db.commit()
    db.refresh(v)
    return CurriculumVersionResponse(**{k: getattr(v, k) for k in ("id", "institution_id", "education_level_id", "version_code", "title", "education_level", "effective_year", "effective_from", "status", "is_default", "description")}, subjects_count=0)


@router.patch("/admin/versions/{version_id}", response_model=CurriculumVersionResponse)
def admin_update_version(
    version_id: int,
    req: CurriculumVersionUpdate,
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    v = db.query(CurriculumVersion).filter(CurriculumVersion.id == version_id).first()
    if not v:
        raise HTTPException(status_code=404, detail="Curriculum version not found")
    if req.is_default is True:
        db.query(CurriculumVersion).update({"is_default": False})
    for field in ("title", "effective_year", "status", "is_default", "description"):
        val = getattr(req, field)
        if val is not None:
            setattr(v, field, val)
    _log_admin_audit(db, admin, "CURRICULUM_VERSION_UPDATED", "curriculum_version", v.id)
    db.commit()
    db.refresh(v)
    cnt = db.query(CurriculumSubject).filter(CurriculumSubject.curriculum_version_id == v.id, CurriculumSubject.is_archived == False).count()
    return CurriculumVersionResponse(**{k: getattr(v, k) for k in ("id", "institution_id", "education_level_id", "version_code", "title", "education_level", "effective_year", "effective_from", "status", "is_default", "description")}, subjects_count=cnt)


@router.post("/admin/subjects", response_model=CurriculumSubjectResponse, status_code=status.HTTP_201_CREATED)
def admin_create_subject(
    req: CurriculumSubjectCreate,
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    norm_g = _norm_grade(req.grade_level) or req.grade_level.strip()
    norm_st = _norm_stream(req.stream, norm_g) or "General"
    if norm_g in ("Grade 11", "Grade 12") and norm_st not in ("Natural Science", "Social Science") and not req.is_common:
        raise HTTPException(status_code=400, detail="Grade 11 and 12 subjects must belong to Natural Science, Social Science, or be marked Common.")

    ver = (
        db.query(CurriculumVersion).filter(CurriculumVersion.id == req.curriculum_version_id).first()
        if req.curriculum_version_id
        else db.query(CurriculumVersion).filter(CurriculumVersion.is_default == True).first() or db.query(CurriculumVersion).first()
    )
    if not ver:
        raise HTTPException(status_code=404, detail="No active curriculum version found")

    dup = db.query(CurriculumSubject).filter(
        func.lower(CurriculumSubject.code) == req.code.strip().lower(),
        CurriculumSubject.is_archived == False,
    ).first()
    if dup:
        raise HTTPException(status_code=409, detail=f"Subject code '{req.code}' already exists.")

    cs = CurriculumSubject(
        curriculum_version_id=ver.id,
        name=req.name.strip(),
        code=req.code.strip().upper(),
        grade_level=norm_g,
        stream=norm_st,
        description=req.description,
        learning_objectives=req.learning_objectives,
        icon=req.icon,
        color_hex=req.color_hex,
        order_index=req.order_index,
        is_official=req.is_official,
        is_common=req.is_common,
        is_published=req.is_published,
        is_archived=False,
        verification_status="Admin Reviewed",
    )
    db.add(cs)
    db.flush()
    _sync_subject_to_library(db, cs)
    _log_admin_audit(db, admin, "CURRICULUM_SUBJECT_CREATED", "curriculum_subject", cs.id, metadata={"code": cs.code, "grade": norm_g})
    db.commit()
    db.refresh(cs)
    return _build_subject_summary(db, cs, include_unpublished=True)


@router.patch("/admin/subjects/{subject_id}", response_model=CurriculumSubjectResponse)
def admin_update_subject(
    subject_id: int,
    req: CurriculumSubjectUpdate,
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    cs = db.query(CurriculumSubject).filter(CurriculumSubject.id == subject_id).first()
    if not cs:
        raise HTTPException(status_code=404, detail="Curriculum subject not found")

    if req.name is not None:
        cs.name = req.name.strip()
    if req.code is not None:
        cs.code = req.code.strip().upper()
    if req.grade_level is not None:
        cs.grade_level = _norm_grade(req.grade_level) or cs.grade_level
    if req.stream is not None:
        cs.stream = _norm_stream(req.stream, cs.grade_level) or cs.stream
    for field in ("curriculum_version_id", "description", "learning_objectives", "icon", "color_hex", "order_index", "is_common", "is_published", "is_archived", "verification_status"):
        val = getattr(req, field)
        if val is not None:
            setattr(cs, field, val)

    _sync_subject_to_library(db, cs)
    _log_admin_audit(db, admin, "CURRICULUM_SUBJECT_UPDATED", "curriculum_subject", cs.id)
    db.commit()
    db.refresh(cs)
    return _build_subject_summary(db, cs, include_unpublished=True)


@router.post("/admin/subjects/reorder")
def admin_reorder_subjects(
    req: ReorderIdsRequest,
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    for idx, sid in enumerate(req.ordered_ids, start=1):
        cs = db.query(CurriculumSubject).filter(CurriculumSubject.id == sid).first()
        if cs:
            cs.order_index = idx
            _sync_subject_to_library(db, cs)
    _log_admin_audit(db, admin, "CURRICULUM_SUBJECTS_REORDERED", "curriculum_subject", metadata={"ordered_ids": req.ordered_ids})
    db.commit()
    return {"status": "ok", "reordered": len(req.ordered_ids)}


@router.post("/admin/subjects/{subject_id}/units", response_model=CurriculumUnitResponse, status_code=status.HTTP_201_CREATED)
def admin_create_unit(
    subject_id: int,
    req: CurriculumUnitCreate,
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    subj = db.query(CurriculumSubject).filter(CurriculumSubject.id == subject_id).first()
    if not subj:
        raise HTTPException(status_code=404, detail="Curriculum subject not found")
    dup = db.query(CurriculumUnit).filter(
        CurriculumUnit.subject_id == subject_id,
        CurriculumUnit.unit_number == req.unit_number,
        CurriculumUnit.is_archived == False,
    ).first()
    if dup:
        raise HTTPException(status_code=409, detail=f"Unit {req.unit_number} already exists in this subject.")
    u = CurriculumUnit(
        subject_id=subject_id,
        unit_number=req.unit_number,
        title=req.title.strip(),
        description=req.description,
        learning_objectives=req.learning_objectives or req.competencies,
        competencies=req.competencies or req.learning_objectives,
        textbook_chapter=req.textbook_chapter,
        textbook_page_range=req.textbook_page_range,
        estimated_periods=req.estimated_periods,
        is_published=req.is_published,
        is_archived=False,
    )
    db.add(u)
    db.flush()
    _log_admin_audit(db, admin, "CURRICULUM_UNIT_CREATED", "curriculum_unit", u.id, metadata={"subject_id": subject_id})
    db.commit()
    db.refresh(u)
    return CurriculumUnitResponse(
        id=u.id,
        subject_id=u.subject_id,
        unit_number=u.unit_number,
        title=u.title,
        description=u.description,
        learning_objectives=u.learning_objectives,
        competencies=u.competencies,
        textbook_chapter=u.textbook_chapter,
        textbook_page_range=u.textbook_page_range,
        estimated_periods=u.estimated_periods,
        is_published=u.is_published,
        is_archived=u.is_archived,
    )


@router.patch("/admin/units/{unit_id}", response_model=CurriculumUnitResponse)
def admin_update_unit(
    unit_id: int,
    req: CurriculumUnitUpdate,
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    u = db.query(CurriculumUnit).filter(CurriculumUnit.id == unit_id).first()
    if not u:
        raise HTTPException(status_code=404, detail="Curriculum unit not found")
    for field in ("unit_number", "title", "description", "learning_objectives", "competencies", "textbook_chapter", "textbook_page_range", "estimated_periods", "is_published", "is_archived"):
        val = getattr(req, field)
        if val is not None:
            setattr(u, field, val.strip() if isinstance(val, str) else val)
    _log_admin_audit(db, admin, "CURRICULUM_UNIT_UPDATED", "curriculum_unit", u.id)
    db.commit()
    db.refresh(u)
    return get_unit_detail(u.id, db=db, current_user=admin)


@router.post("/admin/subjects/{subject_id}/units/reorder")
def admin_reorder_units(
    subject_id: int,
    req: ReorderIdsRequest,
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    for idx, uid in enumerate(req.ordered_ids, start=1):
        u = db.query(CurriculumUnit).filter(CurriculumUnit.id == uid, CurriculumUnit.subject_id == subject_id).first()
        if u:
            u.unit_number = idx
    _log_admin_audit(db, admin, "CURRICULUM_UNITS_REORDERED", "curriculum_subject", subject_id, metadata={"ordered_ids": req.ordered_ids})
    db.commit()
    return {"status": "ok"}


@router.post("/admin/units/{unit_id}/lessons", response_model=CurriculumLessonResponse, status_code=status.HTTP_201_CREATED)
def admin_create_lesson(
    unit_id: int,
    req: CurriculumLessonCreate,
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    u = db.query(CurriculumUnit).filter(CurriculumUnit.id == unit_id).first()
    if not u:
        raise HTTPException(status_code=404, detail="Curriculum unit not found")
    l = CurriculumLesson(
        unit_id=unit_id,
        lesson_number=req.lesson_number,
        title=req.title.strip(),
        content_summary=req.content_summary,
        content_body=req.content_body,
        key_concepts=req.key_concepts,
        learning_outcomes=req.learning_outcomes,
        textbook_pages=req.textbook_pages,
        practice_questions_json=json.dumps([q.model_dump() for q in req.practice_questions], ensure_ascii=False) if req.practice_questions else None,
        video_id=req.video_id,
        resource_id=req.resource_id,
        quiz_id=req.quiz_id,
        estimated_minutes=req.estimated_minutes,
        is_published=req.is_published,
        is_archived=False,
    )
    db.add(l)
    db.flush()
    _log_admin_audit(db, admin, "CURRICULUM_LESSON_CREATED", "curriculum_lesson", l.id, metadata={"unit_id": unit_id})
    db.commit()
    db.refresh(l)
    return CurriculumLessonResponse(
        id=l.id,
        unit_id=l.unit_id,
        lesson_number=l.lesson_number,
        title=l.title,
        content_summary=l.content_summary,
        content_body=l.content_body,
        key_concepts=l.key_concepts,
        learning_outcomes=l.learning_outcomes,
        textbook_pages=l.textbook_pages,
        practice_questions=_safe_parse_questions(l.practice_questions_json),
        video_id=l.video_id,
        resource_id=l.resource_id,
        library_resource_id=l.resource_id,
        quiz_id=l.quiz_id,
        estimated_minutes=l.estimated_minutes,
        is_published=l.is_published,
        is_archived=l.is_archived,
    )


@router.patch("/admin/lessons/{lesson_id}", response_model=CurriculumLessonResponse)
def admin_update_lesson(
    lesson_id: int,
    req: CurriculumLessonUpdate,
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    l = db.query(CurriculumLesson).filter(CurriculumLesson.id == lesson_id).first()
    if not l:
        raise HTTPException(status_code=404, detail="Curriculum lesson not found")
    for field in ("lesson_number", "title", "content_summary", "content_body", "key_concepts", "learning_outcomes", "textbook_pages", "video_id", "resource_id", "quiz_id", "estimated_minutes", "is_published", "is_archived"):
        val = getattr(req, field)
        if val is not None:
            setattr(l, field, val.strip() if isinstance(val, str) else val)
    if req.practice_questions is not None:
        l.practice_questions_json = json.dumps([q.model_dump() for q in req.practice_questions], ensure_ascii=False)
    _log_admin_audit(db, admin, "CURRICULUM_LESSON_UPDATED", "curriculum_lesson", l.id)
    db.commit()
    db.refresh(l)
    return CurriculumLessonResponse(
        id=l.id,
        unit_id=l.unit_id,
        lesson_number=l.lesson_number,
        title=l.title,
        content_summary=l.content_summary,
        content_body=l.content_body,
        key_concepts=l.key_concepts,
        learning_outcomes=l.learning_outcomes,
        textbook_pages=l.textbook_pages,
        practice_questions=_safe_parse_questions(l.practice_questions_json),
        video_id=l.video_id,
        resource_id=l.resource_id,
        library_resource_id=l.resource_id,
        quiz_id=l.quiz_id,
        estimated_minutes=int(l.estimated_minutes or 20),
        is_published=bool(l.is_published),
        is_archived=bool(l.is_archived),
    )


@router.post("/admin/units/{unit_id}/lessons/reorder")
def admin_reorder_lessons(
    unit_id: int,
    req: ReorderIdsRequest,
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    for idx, lid in enumerate(req.ordered_ids, start=1):
        l = db.query(CurriculumLesson).filter(CurriculumLesson.id == lid, CurriculumLesson.unit_id == unit_id).first()
        if l:
            l.lesson_number = idx
    _log_admin_audit(db, admin, "CURRICULUM_LESSONS_REORDERED", "curriculum_unit", unit_id, metadata={"ordered_ids": req.ordered_ids})
    db.commit()
    return {"status": "ok"}


@router.post("/admin/resources/verify-url", response_model=VerifyUrlResponse)
def admin_verify_resource_url(
    req: VerifyUrlRequest,
    admin: User = Depends(get_current_active_admin),
):
    res = verify_remote_resource_url(req.url, expected_category=req.expected_category)
    return VerifyUrlResponse(
        is_valid=bool(res["is_valid"]),
        is_pdf=bool(res["is_pdf"]),
        http_status_code=res["http_status_code"],  # type: ignore[arg-type]
        mime_type=res["mime_type"],  # type: ignore[arg-type]
        pages_count=res["pages_count"],  # type: ignore[arg-type]
        file_size_bytes=res["file_size_bytes"],  # type: ignore[arg-type]
        content_hash=res["content_hash"],  # type: ignore[arg-type]
        final_url=str(res["final_url"]),
        error=res["error"],  # type: ignore[arg-type]
        verified_at=res["verified_at"],  # type: ignore[arg-type]
    )


def _resolve_textbook_category_id(db: Session) -> int:
    cat = db.query(ResourceCategory).filter(ResourceCategory.slug == "official_textbook").first()
    if not cat:
        cat = db.query(ResourceCategory).first()
    if not cat:
        cat = ResourceCategory(slug="official_textbook", name="Official Textbook", scope="school", icon="menu_book", display_order=1)
        db.add(cat)
        db.flush()
    return cat.id


@router.post("/admin/resources/direct-pdf", response_model=CurriculumResourceResponse, status_code=status.HTTP_201_CREATED)
def admin_add_verified_direct_pdf(
    req: DirectPdfResourceCreate,
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    subj = db.query(CurriculumSubject).filter(CurriculumSubject.id == req.subject_id).first()
    if not subj:
        raise HTTPException(status_code=404, detail="Curriculum subject not found")
    _sync_subject_to_library(db, subj)

    dup = db.query(CurriculumResource).filter(
        CurriculumResource.subject_id == subj.id,
        func.lower(CurriculumResource.resource_url) == req.resource_url.strip().lower(),
        CurriculumResource.is_archived == False,
    ).first()
    if dup:
        raise HTTPException(status_code=409, detail=f'Duplicate PDF URL: "{dup.title}" already exists on this subject.')

    verification = verify_remote_resource_url(req.resource_url, expected_category="direct_pdf", download_pdf_bytes=True)
    if not verification["is_valid"] or not verification["is_pdf"]:
        raise HTTPException(
            status_code=400,
            detail=f"Direct PDF validation failed: {verification.get('error') or 'Not a valid openable PDF document.'}",
        )

    raw_bytes = verification.get("raw_bytes")
    lib_res_id: Optional[int] = None
    stored_rel: Optional[str] = None
    pages_count = int(verification.get("pages_count") or 1)

    if req.import_to_server and isinstance(raw_bytes, (bytes, bytearray)):
        cat_id = _resolve_textbook_category_id(db)
        folder = build_logical_folder(
            grade_name=subj.grade_level,
            stream_name=subj.stream if subj.grade_level in ("Grade 11", "Grade 12") else None,
            subject_name=subj.name,
            category_slug="official_textbook",
        )
        processed = process_and_save_document(
            upload=None,
            logical_folder=folder,
            title=req.title.strip(),
            subtitle=subj.name,
            badge=subj.code,
            accent_hex=subj.color_hex or "#4338CA",
            pre_read=(
                f"{subj.code.lower()}.pdf",
                ".pdf",
                "pdf",
                "application/pdf",
                bytes(raw_bytes),
                str(verification.get("content_hash") or ""),
            ),
        )
        stored_rel = processed.rel_file_path
        pages_count = processed.pages_count
        lr = Resource(
            title=req.title.strip(),
            author=req.author.strip(),
            edition=req.edition,
            language=req.language,
            source=subj.name,
            source_id=req.source_id,
            license=req.license,
            publication_year=req.publication_year,
            category_id=cat_id,
            grade_id=subj.grade_id,
            stream_id=subj.stream_id,
            subject_id=subj.library_subject_id,
            unit_id=req.unit_id,
            resource_kind="pdf",
            resource_type="TEXTBOOK",
            stored_file_path=processed.rel_file_path,
            original_filename=processed.original_filename,
            mime_type="application/pdf",
            file_size_bytes=processed.file_size_bytes,
            pages_count=processed.pages_count,
            content_hash=processed.content_hash,
            thumbnail_path=processed.rel_thumb_path,
            external_url=str(verification["final_url"]),
            extracted_text_json=processed.extracted_text_json,
            is_download_permitted=req.is_download_permitted,
            is_published=req.is_published,
            is_authorized=True,
            verification_status="Verified Direct PDF",
            http_status_code=verification["http_status_code"],  # type: ignore[arg-type]
            last_verified_at=verification["verified_at"],  # type: ignore[arg-type]
            uploader_id=admin.id,
        )
        db.add(lr)
        db.flush()
        lib_res_id = lr.id

    cr = CurriculumResource(
        subject_id=subj.id,
        unit_id=req.unit_id,
        library_resource_id=lib_res_id,
        source_id=req.source_id,
        title=req.title.strip(),
        author=req.author.strip(),
        resource_type="Direct PDF",
        resource_category="direct_pdf",
        resource_url=str(verification["final_url"]),
        file_path=stored_rel,
        file_size_mb=round(float(verification.get("file_size_bytes") or 0) / (1024 * 1024), 2),
        language=req.language,
        publication_year=req.publication_year,
        license=req.license,
        verification_status="Verified Direct PDF",
        is_verified=True,
        is_published=req.is_published,
        is_archived=False,
        http_status_code=verification["http_status_code"],  # type: ignore[arg-type]
        last_verified_at=verification["verified_at"],  # type: ignore[arg-type]
    )
    db.add(cr)
    db.flush()
    _log_admin_audit(db, admin, "CURRICULUM_DIRECT_PDF_ADDED", "curriculum_resource", cr.id, metadata={"url": cr.resource_url, "pages": pages_count})
    db.commit()
    db.refresh(cr)
    return _serialize_curr_resource(cr, lib_res=db.query(Resource).filter(Resource.id == lib_res_id).first() if lib_res_id else None)


@router.post("/admin/resources/upload", response_model=CurriculumResourceResponse, status_code=status.HTTP_201_CREATED)
def admin_upload_curriculum_pdf(
    file: UploadFile = File(...),
    subject_id: int = Form(...),
    title: str = Form(...),
    author: str = Form("Ethiopian Ministry of Education"),
    edition: Optional[str] = Form("2023 MoE Edition"),
    language: str = Form("en"),
    license: str = Form("Authorized Educational Textbook Upload"),
    publication_year: int = Form(2024),
    unit_id: Optional[int] = Form(None),
    is_download_permitted: bool = Form(True),
    is_published: bool = Form(True),
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    subj = db.query(CurriculumSubject).filter(CurriculumSubject.id == subject_id).first()
    if not subj:
        raise HTTPException(status_code=404, detail="Curriculum subject not found")
    _sync_subject_to_library(db, subj)

    pre = inspect_upload_hash_and_type(file)
    if pre[1] != ".pdf":
        raise HTTPException(status_code=400, detail="Only valid .pdf files can be uploaded as curriculum PDFs.")

    folder = build_logical_folder(
        grade_name=subj.grade_level,
        stream_name=subj.stream if subj.grade_level in ("Grade 11", "Grade 12") else None,
        subject_name=subj.name,
        category_slug="official_textbook",
    )
    processed = process_and_save_document(
        upload=None,
        logical_folder=folder,
        title=title.strip(),
        subtitle=subj.name,
        badge=subj.code,
        accent_hex=subj.color_hex or "#4338CA",
        pre_read=pre,
    )
    cat_id = _resolve_textbook_category_id(db)
    now_utc = datetime.now(timezone.utc)
    lr = Resource(
        title=title.strip(),
        author=author.strip(),
        edition=edition,
        language=language,
        source=subj.name,
        license=license,
        publication_year=publication_year,
        category_id=cat_id,
        grade_id=subj.grade_id,
        stream_id=subj.stream_id,
        subject_id=subj.library_subject_id,
        unit_id=unit_id,
        resource_kind="pdf",
        resource_type="TEXTBOOK",
        stored_file_path=processed.rel_file_path,
        original_filename=processed.original_filename,
        mime_type=processed.mime_type,
        file_size_bytes=processed.file_size_bytes,
        pages_count=processed.pages_count,
        content_hash=processed.content_hash,
        thumbnail_path=processed.rel_thumb_path,
        extracted_text_json=processed.extracted_text_json,
        is_download_permitted=is_download_permitted,
        is_published=is_published,
        is_authorized=True,
        verification_status="Verified Uploaded PDF",
        http_status_code=200,
        last_verified_at=now_utc,
        uploader_id=admin.id,
    )
    db.add(lr)
    db.flush()

    cr = CurriculumResource(
        subject_id=subj.id,
        unit_id=unit_id,
        library_resource_id=lr.id,
        title=title.strip(),
        author=author.strip(),
        resource_type="Uploaded PDF",
        resource_category="uploaded_pdf",
        resource_url=f"/api/v1/library/resources/{lr.id}/file",
        file_path=processed.rel_file_path,
        file_size_mb=round(float(processed.file_size_bytes) / (1024 * 1024), 2),
        language=language,
        publication_year=publication_year,
        license=license,
        verification_status="Verified Uploaded PDF",
        is_verified=True,
        is_published=is_published,
        is_archived=False,
        http_status_code=200,
        last_verified_at=now_utc,
    )
    db.add(cr)
    db.flush()
    _log_admin_audit(db, admin, "CURRICULUM_PDF_UPLOADED", "curriculum_resource", cr.id, metadata={"pages": processed.pages_count})
    db.commit()
    db.refresh(cr)
    return _serialize_curr_resource(cr, lib_res=lr)


@router.post("/admin/resources/webpage", response_model=CurriculumResourceResponse, status_code=status.HTTP_201_CREATED)
def admin_add_web_resource(
    req: WebResourceCreate,
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    subj = db.query(CurriculumSubject).filter(CurriculumSubject.id == req.subject_id).first()
    if not subj:
        raise HTTPException(status_code=404, detail="Curriculum subject not found")

    cat = req.resource_category if req.resource_category in ("textbook_webpage", "external_website") else "external_website"
    status_code = None
    verified_at = None
    v_status = "Unverified External Webpage"
    is_ver = False

    if req.verify_reachability:
        check = verify_remote_resource_url(req.resource_url, expected_category=cat)
        status_code = check.get("http_status_code")  # type: ignore[assignment]
        verified_at = check.get("verified_at")  # type: ignore[assignment]
        if not check["is_valid"]:
            raise HTTPException(status_code=400, detail=f"Webpage check failed: {check.get('error')}")
        is_ver = True
        v_status = "Official Collection Webpage" if cat == "textbook_webpage" else "Verified External Website"

    cr = CurriculumResource(
        subject_id=subj.id,
        unit_id=req.unit_id,
        source_id=req.source_id,
        title=req.title.strip(),
        author=req.author.strip(),
        resource_type="Official Textbook Webpage" if cat == "textbook_webpage" else "External Website",
        resource_category=cat,
        resource_url=req.resource_url.strip(),
        language=req.language,
        publication_year=req.publication_year,
        license=req.license,
        verification_status=v_status,
        is_verified=is_ver,
        is_published=req.is_published,
        is_archived=False,
        http_status_code=status_code,
        last_verified_at=verified_at,
    )
    db.add(cr)
    db.flush()
    _log_admin_audit(db, admin, "CURRICULUM_WEBPAGE_ADDED", "curriculum_resource", cr.id, metadata={"category": cat})
    db.commit()
    db.refresh(cr)
    return _serialize_curr_resource(cr)


@router.patch("/admin/resources/{resource_id}", response_model=CurriculumResourceResponse)
def admin_update_curriculum_resource(
    resource_id: int,
    req: CurriculumResourceUpdate,
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    cr = db.query(CurriculumResource).filter(CurriculumResource.id == resource_id).first()
    if not cr:
        raise HTTPException(status_code=404, detail="Curriculum resource not found")
    if req.is_published is True and cr.resource_category == "direct_pdf" and not (cr.is_verified or req.is_verified):
        raise HTTPException(status_code=400, detail="Verify a Direct PDF URL before publishing it.")
    for field in ("title", "author", "unit_id", "source_id", "language", "publication_year", "license", "is_published", "is_archived", "is_verified", "verification_status"):
        val = getattr(req, field)
        if val is not None:
            setattr(cr, field, val)
    if cr.library_resource_id:
        lr = db.query(Resource).filter(Resource.id == cr.library_resource_id).first()
        if lr:
            if req.is_published is not None:
                lr.is_published = req.is_published
            if req.is_archived is not None:
                lr.is_archived = req.is_archived
            if req.title is not None:
                lr.title = req.title
    _log_admin_audit(db, admin, "CURRICULUM_RESOURCE_UPDATED", "curriculum_resource", cr.id)
    db.commit()
    db.refresh(cr)
    return _serialize_curr_resource(cr)


@router.post("/admin/resources/{resource_id}/verify", response_model=CurriculumResourceResponse)
def admin_reverify_resource(
    resource_id: int,
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    cr = db.query(CurriculumResource).filter(CurriculumResource.id == resource_id).first()
    if not cr:
        raise HTTPException(status_code=404, detail="Curriculum resource not found")
    if cr.resource_category == "uploaded_pdf" and cr.file_path:
        exists = bool(resolve_storage_path(cr.file_path) and os.path.isfile(resolve_storage_path(cr.file_path) or ""))
        cr.is_verified = exists
        cr.http_status_code = 200 if exists else 404
        cr.last_verified_at = datetime.now(timezone.utc)
        cr.verification_status = "Verified Uploaded PDF" if exists else "Missing Local File"
    else:
        check = verify_remote_resource_url(cr.resource_url, expected_category=cr.resource_category or "external_website")
        cr.http_status_code = check.get("http_status_code")  # type: ignore[assignment]
        cr.last_verified_at = check.get("verified_at")  # type: ignore[assignment]
        cr.is_verified = bool(check["is_valid"])
        if not cr.is_verified:
            cr.is_published = False
            cr.verification_status = f"Broken / Unverified ({check.get('error') or 'Check Failed'})"
        else:
            cr.verification_status = (
                "Verified Direct PDF"
                if cr.resource_category == "direct_pdf"
                else ("Official Collection Webpage" if cr.resource_category == "textbook_webpage" else "Verified External Website")
            )
    _log_admin_audit(db, admin, "CURRICULUM_RESOURCE_VERIFIED", "curriculum_resource", cr.id, metadata={"verified": cr.is_verified, "http": cr.http_status_code})
    db.commit()
    db.refresh(cr)
    return _serialize_curr_resource(cr)


@router.post("/admin/resources/{resource_id}/replace", response_model=CurriculumResourceResponse)
def admin_replace_resource(
    resource_id: int,
    req: ReplaceResourceRequest,
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    old = db.query(CurriculumResource).filter(CurriculumResource.id == resource_id).first()
    if not old:
        raise HTTPException(status_code=404, detail="Original curriculum resource not found")
    target_url = (req.new_url or old.resource_url).strip()
    is_ver = old.is_verified
    status_code = old.http_status_code
    verified_at = old.last_verified_at
    v_status = old.verification_status

    if req.new_url and old.resource_category == "direct_pdf":
        check = verify_remote_resource_url(target_url, expected_category="direct_pdf")
        if not check["is_valid"] or not check["is_pdf"]:
            raise HTTPException(status_code=400, detail=f"Replacement PDF validation failed: {check.get('error')}")
        is_ver = True
        status_code = check["http_status_code"]  # type: ignore[assignment]
        verified_at = check["verified_at"]  # type: ignore[assignment]
        v_status = "Verified Direct PDF"

    new_cr = CurriculumResource(
        subject_id=old.subject_id,
        unit_id=old.unit_id,
        source_id=old.source_id,
        title=(req.new_title or old.title).strip(),
        author=old.author,
        resource_type=old.resource_type,
        resource_category=old.resource_category,
        resource_url=target_url,
        file_path=old.file_path,
        file_size_mb=old.file_size_mb,
        language=old.language,
        publication_year=old.publication_year,
        license=old.license,
        verification_status=v_status,
        is_verified=is_ver,
        is_published=True if is_ver else False,
        is_archived=False,
        http_status_code=status_code,
        last_verified_at=verified_at,
    )
    db.add(new_cr)
    db.flush()

    if req.archive_old:
        old.is_archived = True
        old.is_published = False

    _log_admin_audit(db, admin, "CURRICULUM_RESOURCE_REPLACED", "curriculum_resource", new_cr.id, metadata={"replaced_id": old.id})
    db.commit()
    db.refresh(new_cr)
    return _serialize_curr_resource(new_cr)


@router.post("/admin/broken-links/check")
def admin_check_broken_links(
    limit: int = Query(default=20, ge=1, le=100),
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    rows = (
        db.query(CurriculumResource)
        .filter(CurriculumResource.is_archived == False, CurriculumResource.resource_url.ilike("http%"))
        .order_by(CurriculumResource.last_verified_at.asc().nullsfirst())
        .limit(limit)
        .all()
    )
    checked = 0
    broken: List[Dict[str, Any]] = []
    for r in rows:
        res = verify_remote_resource_url(r.resource_url, expected_category=r.resource_category or "external_website", timeout=8)
        r.http_status_code = res.get("http_status_code")  # type: ignore[assignment]
        r.last_verified_at = res.get("verified_at")  # type: ignore[assignment]
        checked += 1
        if not res["is_valid"]:
            r.is_verified = False
            r.is_published = False
            r.verification_status = f"Broken ({res.get('error') or 'HTTP error'})"
            broken.append({"id": r.id, "title": r.title, "url": r.resource_url, "error": res.get("error")})
        else:
            r.is_verified = True
    _log_admin_audit(db, admin, "CURRICULUM_BROKEN_LINK_SCAN", "curriculum_resource", metadata={"checked": checked, "broken_count": len(broken)})
    db.commit()
    return {"checked": checked, "broken_count": len(broken), "broken": broken}


@router.post("/admin/import", response_model=CurriculumBulkImportResult)
def admin_bulk_import_curriculum(
    req: CurriculumBulkImportRequest,
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    rows = list(req.rows)
    if req.format.lower() == "csv" and req.csv_text:
        reader = csv.DictReader(io.StringIO(req.csv_text.strip()))
        for raw in reader:
            try:
                rows.append(
                    CurriculumBulkImportRow(
                        grade_level=(raw.get("grade_level") or "").strip(),
                        stream=(raw.get("stream") or "").strip() or None,
                        subject_code=(raw.get("subject_code") or "").strip(),
                        subject_name=(raw.get("subject_name") or "").strip(),
                        unit_number=int(raw["unit_number"]) if (raw.get("unit_number") or "").strip().isdigit() else None,
                        unit_title=(raw.get("unit_title") or "").strip() or None,
                        unit_objectives=(raw.get("unit_objectives") or "").strip() or None,
                        textbook_chapter=(raw.get("textbook_chapter") or "").strip() or None,
                        textbook_page_range=(raw.get("textbook_page_range") or "").strip() or None,
                        lesson_number=int(raw["lesson_number"]) if (raw.get("lesson_number") or "").strip().isdigit() else None,
                        lesson_title=(raw.get("lesson_title") or "").strip() or None,
                        learning_outcomes=(raw.get("learning_outcomes") or "").strip() or None,
                        content_body=(raw.get("content_body") or "").strip() or None,
                        key_concepts=(raw.get("key_concepts") or "").strip() or None,
                        textbook_pages=(raw.get("textbook_pages") or "").strip() or None,
                    )
                )
            except Exception as exc:
                return CurriculumBulkImportResult(
                    total_rows=0,
                    subjects_created_or_matched=0,
                    units_created_or_updated=0,
                    lessons_created_or_updated=0,
                    errors=[f"CSV parse error: {exc}"],
                )

    ver = db.query(CurriculumVersion).filter(CurriculumVersion.is_default == True).first() or db.query(CurriculumVersion).first()
    if not ver:
        raise HTTPException(status_code=400, detail="Create an active CurriculumVersion before importing.")

    touched_subjs: Set[int] = set()
    units_cnt = 0
    lessons_cnt = 0
    errors: List[str] = []

    for idx, r in enumerate(rows, start=1):
        norm_g = _norm_grade(r.grade_level)
        if not norm_g or not r.subject_code or not r.subject_name:
            errors.append(f"Row {idx}: grade_level, subject_code, and subject_name are required.")
            continue
        norm_st = _norm_stream(r.stream, norm_g) or "General"
        cs = db.query(CurriculumSubject).filter(func.lower(CurriculumSubject.code) == r.subject_code.strip().lower()).first()
        if not cs:
            cs = CurriculumSubject(
                curriculum_version_id=ver.id,
                name=r.subject_name.strip(),
                code=r.subject_code.strip().upper(),
                grade_level=norm_g,
                stream=norm_st,
                is_published=True,
                verification_status="Admin Imported",
            )
            db.add(cs)
            db.flush()
            _sync_subject_to_library(db, cs)
        touched_subjs.add(cs.id)

        unit_obj: Optional[CurriculumUnit] = None
        if r.unit_number and r.unit_title:
            unit_obj = db.query(CurriculumUnit).filter(
                CurriculumUnit.subject_id == cs.id,
                CurriculumUnit.unit_number == r.unit_number,
            ).first()
            if not unit_obj:
                unit_obj = CurriculumUnit(
                    subject_id=cs.id,
                    unit_number=r.unit_number,
                    title=r.unit_title.strip(),
                    learning_objectives=r.unit_objectives,
                    competencies=r.unit_objectives,
                    textbook_chapter=r.textbook_chapter,
                    textbook_page_range=r.textbook_page_range,
                    is_published=True,
                )
                db.add(unit_obj)
                db.flush()
            else:
                unit_obj.title = r.unit_title.strip()
                if r.unit_objectives:
                    unit_obj.learning_objectives = r.unit_objectives
                    unit_obj.competencies = r.unit_objectives
                if r.textbook_chapter:
                    unit_obj.textbook_chapter = r.textbook_chapter
                if r.textbook_page_range:
                    unit_obj.textbook_page_range = r.textbook_page_range
            units_cnt += 1

        if unit_obj and r.lesson_number and r.lesson_title:
            lesson_obj = db.query(CurriculumLesson).filter(
                CurriculumLesson.unit_id == unit_obj.id,
                CurriculumLesson.lesson_number == r.lesson_number,
            ).first()
            if not lesson_obj:
                lesson_obj = CurriculumLesson(
                    unit_id=unit_obj.id,
                    lesson_number=r.lesson_number,
                    title=r.lesson_title.strip(),
                    learning_outcomes=r.learning_outcomes,
                    content_body=r.content_body,
                    content_summary=(r.content_body or "")[:240] or None,
                    key_concepts=r.key_concepts,
                    textbook_pages=r.textbook_pages,
                    is_published=True,
                )
                db.add(lesson_obj)
            else:
                lesson_obj.title = r.lesson_title.strip()
                if r.learning_outcomes:
                    lesson_obj.learning_outcomes = r.learning_outcomes
                if r.content_body:
                    lesson_obj.content_body = r.content_body
                    lesson_obj.content_summary = r.content_body[:240]
                if r.key_concepts:
                    lesson_obj.key_concepts = r.key_concepts
                if r.textbook_pages:
                    lesson_obj.textbook_pages = r.textbook_pages
            lessons_cnt += 1

    _log_admin_audit(
        db,
        admin,
        "CURRICULUM_BULK_IMPORT",
        "curriculum",
        metadata={"rows": len(rows), "units": units_cnt, "lessons": lessons_cnt},
    )
    db.commit()
    return CurriculumBulkImportResult(
        total_rows=len(rows),
        subjects_created_or_matched=len(touched_subjs),
        units_created_or_updated=units_cnt,
        lessons_created_or_updated=lessons_cnt,
        errors=errors,
    )


@router.get("/admin/audit-logs")
def admin_curriculum_audit_logs(
    limit: int = Query(default=50, ge=1, le=200),
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    rows = (
        db.query(AuditLog)
        .filter(AuditLog.action.ilike("CURRICULUM_%"))
        .order_by(AuditLog.created_at.desc())
        .limit(limit)
        .all()
    )
    return [
        {
            "id": r.id,
            "action": r.action,
            "target_type": r.target_type,
            "target_id": r.target_id,
            "decision": r.decision,
            "reason": r.reason,
            "actor_email": r.actor_email,
            "metadata": json.loads(r.details_json) if r.details_json else None,
            "created_at": r.created_at,
        }
        for r in rows
    ]
