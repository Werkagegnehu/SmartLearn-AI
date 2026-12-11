import json
import os
import re
from datetime import datetime, timezone
from typing import Dict, List, Optional

from fastapi import APIRouter, Depends, File, Form, HTTPException, Query, UploadFile, status
from fastapi.responses import FileResponse
from sqlalchemy import func, or_
from sqlalchemy.orm import Session, joinedload

from app.ai.factory import get_ai_provider
from app.api.deps import get_current_active_admin, get_current_active_teacher_or_admin, get_current_user
from app.database.session import get_db
from app.models.curriculum import Institution
from app.models.library import (
    ONLINE_RESOURCE_DISCIPLINES,
    AcademicYear,
    AppStoreCategory,
    Bookmark,
    Course,
    Department,
    EducationalApp,
    EducationalAppCurriculumLink,
    EducationalAppUserState,
    EducationLevel,
    Faculty,
    Favorite,
    Grade,
    ReadingProgress,
    Resource,
    ResourceCategory,
    ResourceSource,
    Semester,
    Stream,
    Subject,
)
from app.models.user import User
from app.schemas.library import (
    AcademicYearCreate,
    AcademicYearResponse,
    AdminUrlImportRequest,
    AppCategoryResponse,
    AppFavoriteRequest,
    AskResourceAiRequest,
    AskResourceAiResponse,
    BookmarkCreateRequest,
    BookmarkItemResponse,
    BulkUploadItemResult,
    BulkUploadResponse,
    DepartmentCreate,
    DepartmentResponse,
    DisciplineSummaryResponse,
    EducationalAppCreate,
    EducationalAppCurriculumLinkInput,
    EducationalAppCurriculumLinkResponse,
    EducationalAppResponse,
    EducationalAppUpdate,
    EducationLevelResponse,
    FacultyCreate,
    FacultyResponse,
    FavoriteToggleRequest,
    GradeResponse,
    LibraryCourseCreate,
    LibraryCourseResponse,
    LibraryInstitutionCreate,
    LibraryInstitutionResponse,
    LibraryResourceCreate,
    LibraryResourceResponse,
    LibraryResourceUpdate,
    PaginatedResourceResponse,
    ReadingProgressRequest,
    ReadingProgressResponse,
    ResourceCategoryResponse,
    ResourcePageTextResponse,
    ResourceSourceCreate,
    ResourceSourceResponse,
    ResourceSourceUpdate,
    ResourceTextSearchHit,
    ResourceTextSearchResponse,
    SemesterCreate,
    SemesterResponse,
    StreamResponse,
    SubjectConfigUpdate,
    SubjectCreate,
    SubjectResponse,
    UnifiedLibrarySearchResponse,
)
from app.services.library_storage import (
    build_logical_folder,
    canonical_resource_type,
    generate_cover_thumbnail,
    inspect_upload_hash_and_type,
    process_and_save_document,
    remove_storage_file,
    resolve_storage_path,
    safe_fetch_remote_document,
    slugify_segment,
    validate_safe_external_url,
)

router = APIRouter()

TEXTBOOK_CATEGORY_SLUGS = {
    "official_textbook",
    "student_textbook",
    "teacher_guide",
    "course_textbook",
}


def _serialize_resource(
    res: Resource,
    *,
    bookmark_map: Optional[Dict[int, Bookmark]] = None,
    favorite_ids: Optional[set[int]] = None,
    progress_map: Optional[Dict[int, ReadingProgress]] = None,
) -> LibraryResourceResponse:
    bm = bookmark_map.get(res.id) if bookmark_map else None
    prog = progress_map.get(res.id) if progress_map else None
    has_file = bool(res.stored_file_path and resolve_storage_path(res.stored_file_path))
    has_thumb = bool(res.thumbnail_path and resolve_storage_path(res.thumbnail_path))
    is_fav = (res.id in favorite_ids) if favorite_ids is not None else False
    if bm and bm.is_favorite:
        is_fav = True
    src_obj = res.resource_source
    resolved_type = canonical_resource_type(
        res.resource_kind,
        res.category.slug if res.category else None,
        getattr(res, "resource_type", None),
    )

    return LibraryResourceResponse(
        id=res.id,
        title=res.title,
        author=res.author,
        edition=res.edition,
        language=res.language,
        source=res.source or (src_obj.name if src_obj else None),
        source_id=res.source_id,
        source_name=src_obj.name if src_obj else None,
        source_collection_url=src_obj.collection_url if src_obj else None,
        license=res.license or (src_obj.license_summary if src_obj else None),
        discipline=res.discipline,
        publication_year=res.publication_year,
        description=res.description,
        category_id=res.category_id,
        category_slug=res.category.slug if res.category else None,
        category_name=res.category.name if res.category else None,
        education_level_id=res.education_level_id,
        education_level_slug=res.education_level.slug if res.education_level else None,
        grade_id=res.grade_id,
        grade_name=res.grade.name if res.grade else None,
        stream_id=res.stream_id,
        stream_name=res.stream.name if res.stream else None,
        subject_id=res.subject_id,
        subject_name=res.subject.name if res.subject else None,
        institution_id=res.institution_id,
        institution_name=res.institution.name if res.institution else None,
        faculty_id=res.faculty_id,
        department_id=res.department_id,
        academic_year_id=res.academic_year_id,
        semester_id=res.semester_id,
        course_id=res.course_id,
        course_code=res.course.code if res.course else None,
        course_title=res.course.title if res.course else None,
        resource_kind=res.resource_kind,
        resource_type=resolved_type,
        mime_type=res.mime_type,
        content_hash=res.content_hash,
        has_file=has_file,
        file_url=f"/api/v1/library/resources/{res.id}/file" if has_file else None,
        thumbnail_url=f"/api/v1/library/resources/{res.id}/thumbnail" if has_thumb else None,
        external_url=res.external_url,
        file_size_bytes=int(res.file_size_bytes or 0),
        file_size_mb=round(float(res.file_size_bytes or 0) / (1024 * 1024), 2),
        pages_count=int(res.pages_count or 1),
        is_download_permitted=bool(res.is_download_permitted),
        is_published=bool(res.is_published),
        is_authorized=bool(res.is_authorized),
        is_sample=bool(res.is_sample),
        verification_status=res.verification_status,
        download_count=int(res.download_count or 0),
        is_bookmarked=bm is not None or is_fav,
        is_favorite=is_fav,
        current_page=int(prog.current_page) if prog else 1,
        progress_percentage=round(float(prog.progress_percentage), 1) if prog else 0.0,
        is_completed=bool(prog.is_completed) if prog else False,
        created_at=res.created_at,
        updated_at=res.updated_at,
    )


def _user_resource_maps(db: Session, user_id: int, resource_ids: List[int]):
    if not resource_ids:
        return {}, set(), {}
    bookmarks = (
        db.query(Bookmark)
        .filter(Bookmark.user_id == user_id, Bookmark.resource_id.in_(resource_ids))
        .all()
    )
    fav_ids = {
        r[0]
        for r in db.query(Favorite.resource_id)
        .filter(Favorite.user_id == user_id, Favorite.resource_id.in_(resource_ids))
        .all()
        if r[0] is not None
    }
    progresses = (
        db.query(ReadingProgress)
        .filter(ReadingProgress.user_id == user_id, ReadingProgress.resource_id.in_(resource_ids))
        .all()
    )
    bm_map: Dict[int, Bookmark] = {}
    for bm in bookmarks:
        if bm.is_favorite:
            fav_ids.add(bm.resource_id)
        if bm.resource_id not in bm_map or bm.is_favorite:
            bm_map[bm.resource_id] = bm
    prog_map = {p.resource_id: p for p in progresses}
    return bm_map, fav_ids, prog_map


# ==========================================
# HIERARCHY DISCOVERY ENDPOINTS
# ==========================================

@router.get("/education-levels", response_model=List[EducationLevelResponse])
def list_education_levels(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    levels = (
        db.query(EducationLevel)
        .filter(EducationLevel.is_active == True)
        .order_by(EducationLevel.display_order)
        .all()
    )
    uni_inst_count = (
        db.query(Institution)
        .filter(Institution.institution_type != "National Ministry")
        .count()
    )
    res_counts = dict(
        db.query(Resource.education_level_id, func.count(Resource.id))
        .filter(Resource.is_published == True)
        .group_by(Resource.education_level_id)
        .all()
    )
    subj_counts = dict(
        db.query(Subject.education_level_id, func.count(Subject.id))
        .group_by(Subject.education_level_id)
        .all()
    )
    out: List[EducationLevelResponse] = []
    for lvl in levels:
        out.append(
            EducationLevelResponse(
                id=lvl.id,
                slug=lvl.slug,
                name=lvl.name,
                short_name=lvl.short_name,
                subtitle=lvl.subtitle,
                description=lvl.description,
                icon=lvl.icon,
                accent_color=lvl.accent_color,
                display_order=lvl.display_order,
                subjects_count=int(subj_counts.get(lvl.id, 0)),
                institutions_count=uni_inst_count if lvl.slug == "university" else 0,
                resources_count=int(res_counts.get(lvl.id, 0)),
            )
        )
    return out


@router.get("/streams", response_model=List[StreamResponse])
def list_streams(
    education_level_id: Optional[int] = None,
    education_level_slug: Optional[str] = None,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    query = db.query(Stream)
    if education_level_id:
        query = query.filter(Stream.education_level_id == education_level_id)
    elif education_level_slug:
        query = query.join(EducationLevel).filter(EducationLevel.slug == education_level_slug)
    return query.order_by(Stream.display_order).all()


@router.get("/grades", response_model=List[GradeResponse])
def list_grades(
    education_level_id: Optional[int] = None,
    education_level_slug: Optional[str] = None,
    stream_id: Optional[int] = None,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    query = db.query(Grade)
    if education_level_id:
        query = query.filter(Grade.education_level_id == education_level_id)
    elif education_level_slug:
        query = query.join(EducationLevel).filter(EducationLevel.slug == education_level_slug)
    grade_rows = query.order_by(Grade.display_order, Grade.grade_number).all()

    subj_query = db.query(Subject.grade_id, func.count(Subject.id))
    if stream_id:
        subj_query = subj_query.filter(Subject.stream_id == stream_id)
    subj_counts = dict(subj_query.group_by(Subject.grade_id).all())

    return [
        GradeResponse(
            id=g.id,
            education_level_id=g.education_level_id,
            slug=g.slug,
            name=g.name,
            grade_number=g.grade_number,
            description=g.description,
            display_order=g.display_order,
            subjects_count=int(subj_counts.get(g.id, 0)),
        )
        for g in grade_rows
    ]


@router.get("/subjects", response_model=List[SubjectResponse])
def list_subjects(
    education_level_id: Optional[int] = None,
    grade_id: Optional[int] = None,
    stream_id: Optional[int] = None,
    curriculum_edition: Optional[str] = None,
    include_unavailable: bool = False,
    search: Optional[str] = None,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    query = db.query(Subject).options(joinedload(Subject.grade), joinedload(Subject.stream))
    if not include_unavailable:
        query = query.filter(Subject.is_available == True)
    if education_level_id:
        query = query.filter(Subject.education_level_id == education_level_id)
    if grade_id:
        query = query.filter(Subject.grade_id == grade_id)
    if stream_id:
        query = query.filter(Subject.stream_id == stream_id)
    if curriculum_edition and curriculum_edition.strip():
        query = query.filter(Subject.curriculum_edition == curriculum_edition.strip())
    if search and search.strip():
        term = f"%{search.strip()}%"
        query = query.filter(or_(Subject.name.ilike(term), Subject.code.ilike(term)))

    rows = query.order_by(Subject.display_order, Subject.name).all()
    if not rows:
        return []
    subj_ids = [s.id for s in rows]
    res_counts = dict(
        db.query(Resource.subject_id, func.count(Resource.id))
        .filter(Resource.subject_id.in_(subj_ids), Resource.is_published == True)
        .group_by(Resource.subject_id)
        .all()
    )
    textbook_subjects = {
        r[0]
        for r in db.query(Resource.subject_id)
        .join(ResourceCategory, Resource.category_id == ResourceCategory.id)
        .filter(
            Resource.subject_id.in_(subj_ids),
            Resource.is_published == True,
            ResourceCategory.slug.in_(TEXTBOOK_CATEGORY_SLUGS),
        )
        .distinct()
        .all()
    }

    return [
        SubjectResponse(
            id=s.id,
            education_level_id=s.education_level_id,
            grade_id=s.grade_id,
            stream_id=s.stream_id,
            legacy_curriculum_subject_id=s.legacy_curriculum_subject_id,
            code=s.code,
            name=s.name,
            description=s.description,
            curriculum_edition=s.curriculum_edition or "2023 MoE Edition",
            is_optional=bool(s.is_optional),
            is_available=bool(s.is_available),
            icon=s.icon,
            color_hex=s.color_hex,
            display_order=s.display_order,
            is_official=s.is_official,
            grade_name=s.grade.name if s.grade else None,
            stream_name=s.stream.name if s.stream else None,
            resources_count=int(res_counts.get(s.id, 0)),
            has_textbook=s.id in textbook_subjects,
        )
        for s in rows
    ]


@router.get("/editions", response_model=List[str])
def list_curriculum_editions(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    rows = db.query(Subject.curriculum_edition).distinct().order_by(Subject.curriculum_edition).all()
    return [r[0] for r in rows if r[0]]


# ==========================================
# UNIVERSITY / COLLEGE HIERARCHY ENDPOINTS
# ==========================================

@router.get("/universities/institutions", response_model=List[LibraryInstitutionResponse])
def list_university_institutions(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    insts = (
        db.query(Institution)
        .filter(Institution.institution_type != "National Ministry")
        .order_by(Institution.name)
        .all()
    )
    fac_counts = dict(
        db.query(Faculty.institution_id, func.count(Faculty.id))
        .group_by(Faculty.institution_id)
        .all()
    )
    return [
        LibraryInstitutionResponse(
            id=i.id,
            name=i.name,
            code=i.code,
            institution_type=i.institution_type,
            city=i.city,
            country=i.country,
            website=i.website,
            is_verified=bool(i.is_verified),
            faculties_count=int(fac_counts.get(i.id, 0)),
        )
        for i in insts
    ]


@router.get("/universities/faculties", response_model=List[FacultyResponse])
def list_faculties(
    institution_id: int,
    program_type: Optional[str] = None,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    query = db.query(Faculty).filter(Faculty.institution_id == institution_id)
    if program_type:
        fac_ids = [
            row[0]
            for row in db.query(Department.faculty_id)
            .filter(
                Department.institution_id == institution_id,
                Department.program_type == program_type,
            )
            .distinct()
            .all()
        ]
        if fac_ids:
            query = query.filter(Faculty.id.in_(fac_ids))
        else:
            return []
    rows = query.order_by(Faculty.display_order, Faculty.name).all()
    dept_query = db.query(Department.faculty_id, func.count(Department.id))
    if program_type:
        dept_query = dept_query.filter(Department.program_type == program_type)
    dept_counts = dict(dept_query.group_by(Department.faculty_id).all())
    return [
        FacultyResponse(
            id=f.id,
            institution_id=f.institution_id,
            name=f.name,
            code=f.code,
            description=f.description,
            display_order=f.display_order,
            departments_count=int(dept_counts.get(f.id, 0)),
        )
        for f in rows
    ]


@router.get("/universities/departments", response_model=List[DepartmentResponse])
def list_departments(
    institution_id: Optional[int] = None,
    faculty_id: Optional[int] = None,
    program_type: Optional[str] = None,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    query = db.query(Department)
    if institution_id:
        query = query.filter(Department.institution_id == institution_id)
    if faculty_id:
        query = query.filter(Department.faculty_id == faculty_id)
    if program_type:
        query = query.filter(Department.program_type == program_type)
    rows = query.order_by(Department.name).all()
    course_counts = dict(
        db.query(Course.department_id, func.count(Course.id))
        .group_by(Course.department_id)
        .all()
    )
    return [
        DepartmentResponse(
            id=d.id,
            institution_id=d.institution_id,
            faculty_id=d.faculty_id,
            program_type=d.program_type,
            name=d.name,
            code=d.code,
            degree_awarded=d.degree_awarded,
            duration_years=d.duration_years,
            description=d.description,
            courses_count=int(course_counts.get(d.id, 0)),
        )
        for d in rows
    ]


@router.get("/universities/years", response_model=List[AcademicYearResponse])
def list_academic_years(
    department_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    return (
        db.query(AcademicYear)
        .filter(AcademicYear.department_id == department_id)
        .order_by(AcademicYear.year_number)
        .all()
    )


@router.get("/universities/semesters", response_model=List[SemesterResponse])
def list_semesters(
    academic_year_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    return (
        db.query(Semester)
        .filter(Semester.academic_year_id == academic_year_id)
        .order_by(Semester.semester_number)
        .all()
    )


@router.get("/universities/courses", response_model=List[LibraryCourseResponse])
def list_library_courses(
    department_id: Optional[int] = None,
    academic_year_id: Optional[int] = None,
    semester_id: Optional[int] = None,
    search: Optional[str] = None,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    query = db.query(Course)
    if department_id:
        query = query.filter(Course.department_id == department_id)
    if academic_year_id:
        query = query.filter(Course.academic_year_id == academic_year_id)
    if semester_id:
        query = query.filter(Course.semester_id == semester_id)
    if search and search.strip():
        term = f"%{search.strip()}%"
        query = query.filter(or_(Course.title.ilike(term), Course.code.ilike(term)))
    rows = query.order_by(Course.code).all()
    if not rows:
        return []
    course_ids = [c.id for c in rows]
    res_counts = dict(
        db.query(Resource.course_id, func.count(Resource.id))
        .filter(Resource.course_id.in_(course_ids), Resource.is_published == True)
        .group_by(Resource.course_id)
        .all()
    )
    return [
        LibraryCourseResponse(
            id=c.id,
            department_id=c.department_id,
            academic_year_id=c.academic_year_id,
            semester_id=c.semester_id,
            legacy_university_course_id=c.legacy_university_course_id,
            code=c.code,
            title=c.title,
            credit_hours=c.credit_hours,
            description=c.description,
            prerequisites=c.prerequisites,
            is_common_course=bool(c.is_common_course),
            resources_count=int(res_counts.get(c.id, 0)),
        )
        for c in rows
    ]


# ==========================================
# RESOURCE CATEGORIES, LISTING, SEARCH & VIEWER
# ==========================================

@router.get("/categories", response_model=List[ResourceCategoryResponse])
def list_resource_categories(
    scope: Optional[str] = None,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    query = db.query(ResourceCategory)
    if scope in ("school", "university"):
        query = query.filter(ResourceCategory.scope.in_([scope, "both"]))
    return query.order_by(ResourceCategory.display_order).all()


@router.get("/sources", response_model=List[ResourceSourceResponse])
def list_resource_sources(
    source_type: Optional[str] = None,
    include_inactive: bool = False,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    query = db.query(ResourceSource)
    if not include_inactive:
        query = query.filter(ResourceSource.is_active == True)
    if source_type and source_type.strip() and source_type != "all":
        query = query.filter(ResourceSource.source_type == source_type.strip())
    rows = query.order_by(ResourceSource.display_order, ResourceSource.id).all()
    counts = dict(
        db.query(Resource.source_id, func.count(Resource.id))
        .filter(Resource.is_published == True, Resource.source_id.isnot(None))
        .group_by(Resource.source_id)
        .all()
    )
    return [
        ResourceSourceResponse(
            id=s.id,
            slug=s.slug,
            name=s.name,
            source_type=s.source_type,
            collection_url=s.collection_url,
            owner_organization=s.owner_organization,
            license_summary=s.license_summary,
            access_conditions=s.access_conditions,
            verification_status=s.verification_status,
            http_status_code=s.http_status_code,
            last_verified_at=s.last_verified_at,
            description=s.description,
            is_official=bool(s.is_official),
            is_active=bool(s.is_active),
            display_order=s.display_order,
            resources_count=int(counts.get(s.id, 0) or 0),
            created_at=s.created_at,
        )
        for s in rows
    ]


@router.get("/disciplines", response_model=List[DisciplineSummaryResponse])
def list_online_disciplines(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    counts = dict(
        db.query(Resource.discipline, func.count(Resource.id))
        .filter(Resource.is_published == True, Resource.discipline.isnot(None))
        .group_by(Resource.discipline)
        .all()
    )
    return [
        DisciplineSummaryResponse(
            slug=slugify_segment(name),
            name=name,
            resources_count=int(counts.get(name, 0) or 0),
        )
        for name in ONLINE_RESOURCE_DISCIPLINES
    ]


@router.get("/resources", response_model=PaginatedResourceResponse)
def list_resources(
    education_level_id: Optional[int] = None,
    grade_id: Optional[int] = None,
    stream_id: Optional[int] = None,
    subject_id: Optional[int] = None,
    institution_id: Optional[int] = None,
    faculty_id: Optional[int] = None,
    department_id: Optional[int] = None,
    academic_year_id: Optional[int] = None,
    semester_id: Optional[int] = None,
    course_id: Optional[int] = None,
    category_slug: Optional[str] = None,
    resource_kind: Optional[str] = None,
    resource_type: Optional[str] = None,
    discipline: Optional[str] = None,
    language: Optional[str] = None,
    source_id: Optional[int] = None,
    search: Optional[str] = None,
    bookmarked_only: bool = False,
    favorites_only: bool = False,
    in_progress_only: bool = False,
    sort: str = Query(default="recent"),
    limit: int = Query(default=20, ge=1, le=100),
    offset: int = Query(default=0, ge=0),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    query = (
        db.query(Resource)
        .options(
            joinedload(Resource.category),
            joinedload(Resource.resource_source),
            joinedload(Resource.education_level),
            joinedload(Resource.grade),
            joinedload(Resource.stream),
            joinedload(Resource.subject),
            joinedload(Resource.institution),
            joinedload(Resource.course),
        )
        .filter(Resource.is_published == True)
    )

    if education_level_id:
        query = query.filter(Resource.education_level_id == education_level_id)
    if grade_id:
        query = query.filter(Resource.grade_id == grade_id)
    if stream_id:
        query = query.filter(Resource.stream_id == stream_id)
    if subject_id:
        query = query.filter(Resource.subject_id == subject_id)
    if institution_id:
        query = query.filter(Resource.institution_id == institution_id)
    if faculty_id:
        query = query.filter(Resource.faculty_id == faculty_id)
    if department_id:
        query = query.filter(Resource.department_id == department_id)
    if academic_year_id:
        query = query.filter(Resource.academic_year_id == academic_year_id)
    if semester_id:
        query = query.filter(Resource.semester_id == semester_id)
    if course_id:
        query = query.filter(Resource.course_id == course_id)
    if category_slug and category_slug != "all":
        query = query.join(ResourceCategory).filter(ResourceCategory.slug == category_slug)
    if resource_kind:
        query = query.filter(Resource.resource_kind == resource_kind)
    if resource_type and resource_type.strip().upper() != "ALL":
        query = query.filter(Resource.resource_type == resource_type.strip().upper())
    if discipline and discipline.strip():
        query = query.filter(func.lower(Resource.discipline) == discipline.strip().lower())
    if language and language.strip() and language.strip().lower() != "all":
        query = query.filter(Resource.language.ilike(f"%{language.strip()}%"))
    if source_id:
        query = query.filter(Resource.source_id == source_id)

    if search and search.strip():
        term = f"%{search.strip()}%"
        query = (
            query.outerjoin(Subject, Resource.subject_id == Subject.id)
            .outerjoin(Course, Resource.course_id == Course.id)
            .outerjoin(Grade, Resource.grade_id == Grade.id)
            .filter(
                or_(
                    Resource.title.ilike(term),
                    Resource.author.ilike(term),
                    Resource.description.ilike(term),
                    Resource.edition.ilike(term),
                    Resource.source.ilike(term),
                    Resource.discipline.ilike(term),
                    Subject.name.ilike(term),
                    Course.title.ilike(term),
                    Course.code.ilike(term),
                    Grade.name.ilike(term),
                )
            )
        )

    if bookmarked_only or favorites_only:
        bm_q = db.query(Bookmark.resource_id).filter(Bookmark.user_id == current_user.id)
        if favorites_only:
            bm_q = bm_q.filter(Bookmark.is_favorite == True)
        saved_ids = {r[0] for r in bm_q.distinct().all()}
        saved_ids.update(
            r[0]
            for r in db.query(Favorite.resource_id)
            .filter(Favorite.user_id == current_user.id, Favorite.resource_id.isnot(None))
            .all()
        )
        if not saved_ids:
            return PaginatedResourceResponse(items=[], total=0, limit=limit, offset=offset, has_more=False)
        query = query.filter(Resource.id.in_(saved_ids))

    if in_progress_only:
        prog_ids = [
            r[0]
            for r in db.query(ReadingProgress.resource_id)
            .filter(ReadingProgress.user_id == current_user.id)
            .all()
        ]
        if not prog_ids:
            return PaginatedResourceResponse(items=[], total=0, limit=limit, offset=offset, has_more=False)
        query = query.filter(Resource.id.in_(prog_ids))

    total = query.count()
    order_clauses = (
        (Resource.title.asc(), Resource.id.desc())
        if sort == "title"
        else (
            (Resource.download_count.desc(), Resource.id.desc())
            if sort == "popular"
            else (Resource.created_at.desc(), Resource.id.desc())
        )
    )
    items = query.order_by(*order_clauses).offset(offset).limit(limit).all()
    bm_map, fav_ids, prog_map = _user_resource_maps(db, current_user.id, [i.id for i in items])
    serialized = [_serialize_resource(item, bookmark_map=bm_map, favorite_ids=fav_ids, progress_map=prog_map) for item in items]

    return PaginatedResourceResponse(
        items=serialized,
        total=total,
        limit=limit,
        offset=offset,
        has_more=(offset + len(items)) < total,
    )


@router.get("/search", response_model=UnifiedLibrarySearchResponse)
def unified_library_search(
    q: str = Query(..., min_length=1, max_length=120),
    limit: int = Query(default=12, ge=1, le=50),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    term = f"%{q.strip()}%"
    res_page = list_resources(
        search=q.strip(),
        sort="recent",
        bookmarked_only=False,
        favorites_only=False,
        in_progress_only=False,
        limit=limit,
        offset=0,
        db=db,
        current_user=current_user,
    )

    subjs = (
        db.query(Subject)
        .options(joinedload(Subject.grade), joinedload(Subject.stream))
        .filter(Subject.is_available == True, or_(Subject.name.ilike(term), Subject.code.ilike(term)))
        .order_by(Subject.display_order, Subject.name)
        .limit(limit)
        .all()
    )
    subj_resp = [
        SubjectResponse(
            id=s.id,
            education_level_id=s.education_level_id,
            grade_id=s.grade_id,
            stream_id=s.stream_id,
            legacy_curriculum_subject_id=s.legacy_curriculum_subject_id,
            code=s.code,
            name=s.name,
            description=s.description,
            curriculum_edition=s.curriculum_edition or "2023 MoE Edition",
            is_optional=bool(s.is_optional),
            is_available=bool(s.is_available),
            icon=s.icon,
            color_hex=s.color_hex,
            display_order=s.display_order,
            is_official=s.is_official,
            grade_name=s.grade.name if s.grade else None,
            stream_name=s.stream.name if s.stream else None,
            resources_count=0,
            has_textbook=False,
        )
        for s in subjs
    ]

    courses = (
        db.query(Course)
        .filter(or_(Course.title.ilike(term), Course.code.ilike(term), Course.description.ilike(term)))
        .order_by(Course.code)
        .limit(limit)
        .all()
    )
    course_resp = [
        LibraryCourseResponse(
            id=c.id,
            department_id=c.department_id,
            academic_year_id=c.academic_year_id,
            semester_id=c.semester_id,
            legacy_university_course_id=c.legacy_university_course_id,
            code=c.code,
            title=c.title,
            credit_hours=c.credit_hours,
            description=c.description,
            prerequisites=c.prerequisites,
            is_common_course=bool(c.is_common_course),
            resources_count=0,
        )
        for c in courses
    ]

    apps = list_edu_apps(
        category_slug=None,
        search=q.strip(),
        favorites_only=False,
        recent_only=False,
        grade_id=None,
        stream_id=None,
        subject_id=None,
        db=db,
        current_user=current_user,
    )[:limit]
    sources = [
        s
        for s in list_resource_sources(db=db, current_user=current_user)
        if q.strip().lower() in s.name.lower()
        or q.strip().lower() in (s.description or "").lower()
        or q.strip().lower() in (s.owner_organization or "").lower()
    ][:limit]

    return UnifiedLibrarySearchResponse(
        query=q.strip(),
        total_resources=res_page.total,
        resources=res_page.items,
        subjects=subj_resp,
        courses=course_resp,
        apps=apps,
        sources=sources,
    )


@router.get("/resources/{resource_id}", response_model=LibraryResourceResponse)
def get_resource_detail(
    resource_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    res = (
        db.query(Resource)
        .options(
            joinedload(Resource.category),
            joinedload(Resource.resource_source),
            joinedload(Resource.education_level),
            joinedload(Resource.grade),
            joinedload(Resource.stream),
            joinedload(Resource.subject),
            joinedload(Resource.institution),
            joinedload(Resource.course),
        )
        .filter(Resource.id == resource_id)
        .first()
    )
    if not res:
        raise HTTPException(status_code=404, detail="Library resource not found")
    if not res.is_published and current_user.role not in ("admin", "teacher"):
        raise HTTPException(status_code=404, detail="Library resource not found")
    bm_map, fav_ids, prog_map = _user_resource_maps(db, current_user.id, [res.id])
    return _serialize_resource(res, bookmark_map=bm_map, favorite_ids=fav_ids, progress_map=prog_map)


@router.get("/resources/{resource_id}/file")
def stream_or_download_resource_file(
    resource_id: int,
    download: bool = Query(default=False),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    res = db.query(Resource).filter(Resource.id == resource_id).first()
    if not res:
        raise HTTPException(status_code=404, detail="Library resource not found")
    if not res.is_published and current_user.role not in ("admin", "teacher"):
        raise HTTPException(status_code=404, detail="Library resource not found")
    if download and not res.is_download_permitted:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Offline download is not permitted for this resource.",
        )
    abs_path = resolve_storage_path(res.stored_file_path)
    if not abs_path or not os.path.isfile(abs_path):
        raise HTTPException(status_code=404, detail="Stored PDF file not found on server")

    if download:
        res.download_count = int(res.download_count or 0) + 1
        db.commit()

    filename = res.original_filename or f"smartlearn_resource_{res.id}.pdf"
    disposition = "attachment" if download else "inline"
    return FileResponse(
        abs_path,
        media_type=res.mime_type or "application/pdf",
        headers={"Content-Disposition": f'{disposition}; filename="{filename}"'},
    )


@router.get("/resources/{resource_id}/thumbnail")
def get_resource_thumbnail(
    resource_id: int,
    db: Session = Depends(get_db),
):
    res = db.query(Resource).filter(Resource.id == resource_id).first()
    if not res or not res.is_published:
        raise HTTPException(status_code=404, detail="Thumbnail not found")
    abs_path = resolve_storage_path(res.thumbnail_path)
    if not abs_path or not os.path.isfile(abs_path):
        raise HTTPException(status_code=404, detail="Thumbnail not found")
    return FileResponse(abs_path, media_type="image/png")


@router.get("/resources/{resource_id}/pages/{page_number}", response_model=ResourcePageTextResponse)
def get_resource_page_text(
    resource_id: int,
    page_number: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    res = db.query(Resource).filter(Resource.id == resource_id).first()
    if not res or (not res.is_published and current_user.role not in ("admin", "teacher")):
        raise HTTPException(status_code=404, detail="Library resource not found")

    total = max(1, int(res.pages_count or 1))
    clamped_page = max(1, min(page_number, total))
    extracted: Dict[str, str] = {}
    if res.extracted_text_json:
        try:
            raw_parsed = json.loads(res.extracted_text_json)
            if isinstance(raw_parsed, dict):
                extracted = raw_parsed
        except Exception:
            extracted = {}

    raw_page_txt = (extracted.get(str(clamped_page)) or "").strip()
    has_pdf_file = bool(res.stored_file_path)
    has_extracted = bool(raw_page_txt)
    is_scanned = has_pdf_file and res.resource_kind == "pdf" and not has_extracted

    if has_extracted:
        text_content = raw_page_txt
        notice = None
    elif is_scanned:
        text_content = ""
        notice = (
            "No selectable text was extracted for this page. "
            "This appears to be a scanned or image-based PDF without OCR."
        )
    else:
        text_content = res.description or (
            f"{res.title}\n"
            f"Author / Source: {res.author}"
            + (f" ({res.source})" if res.source else "")
        )
        notice = None

    return ResourcePageTextResponse(
        resource_id=res.id,
        page_number=clamped_page,
        total_pages=total,
        text_content=text_content,
        has_pdf_file=has_pdf_file,
        has_extracted_text=has_extracted,
        is_scanned_without_ocr=is_scanned,
        extraction_notice=notice,
    )


@router.get("/resources/{resource_id}/search", response_model=ResourceTextSearchResponse)
def search_inside_resource(
    resource_id: int,
    q: str = Query(..., min_length=1, max_length=120),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    res = db.query(Resource).filter(Resource.id == resource_id).first()
    if not res or (not res.is_published and current_user.role not in ("admin", "teacher")):
        raise HTTPException(status_code=404, detail="Library resource not found")

    extracted: Dict[str, str] = {}
    if res.extracted_text_json:
        try:
            raw_parsed = json.loads(res.extracted_text_json)
            if isinstance(raw_parsed, dict):
                extracted = {str(k): str(v) for k, v in raw_parsed.items() if str(v).strip()}
        except Exception:
            extracted = {}

    has_any_text = len(extracted) > 0
    is_scanned = bool(res.stored_file_path and res.resource_kind == "pdf" and not has_any_text)
    query_lower = q.strip().lower()
    hits: List[ResourceTextSearchHit] = []

    if has_any_text:
        for k in sorted(extracted.keys(), key=lambda x: int(x) if x.isdigit() else 999999):
            page_txt = extracted[k]
            pos = page_txt.lower().find(query_lower)
            if pos != -1:
                start = max(0, pos - 45)
                end = min(len(page_txt), pos + len(query_lower) + 115)
                snippet = page_txt[start:end].replace("\n", " ").strip()
                if start > 0:
                    snippet = f"...{snippet}"
                if end < len(page_txt):
                    snippet = f"{snippet}..."
                hits.append(
                    ResourceTextSearchHit(
                        page_number=int(k) if k.isdigit() else 1,
                        snippet=snippet,
                    )
                )
                if len(hits) >= 40:
                    break

    return ResourceTextSearchResponse(
        resource_id=res.id,
        query=q.strip(),
        has_extracted_text=has_any_text,
        is_scanned_without_ocr=is_scanned,
        hits=hits,
    )


@router.post("/resources/{resource_id}/ask-ai", response_model=AskResourceAiResponse)
def ask_ai_about_resource(
    resource_id: int,
    req: AskResourceAiRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    res = db.query(Resource).filter(Resource.id == resource_id).first()
    if not res or (not res.is_published and current_user.role not in ("admin", "teacher")):
        raise HTTPException(status_code=404, detail="Library resource not found")

    context_parts = [
        f"Title: {res.title}",
        f"Author: {res.author}",
    ]
    if res.subject:
        context_parts.append(f"Subject: {res.subject.name}")
    if res.course:
        context_parts.append(f"Course: {res.course.code} {res.course.title}")
    if res.license:
        context_parts.append(f"License: {res.license}")
    if res.description:
        context_parts.append(f"Summary: {res.description}")

    used_extracted_text = False
    extracted_excerpt = ""
    has_pdf_file = bool(res.stored_file_path and res.resource_kind == "pdf")

    if res.extracted_text_json:
        try:
            pages = json.loads(res.extracted_text_json)
            if isinstance(pages, dict):
                if req.page_number and (pages.get(str(req.page_number)) or "").strip():
                    extracted_excerpt = str(pages[str(req.page_number)]).strip()
                    context_parts.append(f"[Authorized Extracted Text — Page {req.page_number}]: {extracted_excerpt}")
                    used_extracted_text = True
                elif not req.page_number and pages:
                    keys = sorted([k for k, v in pages.items() if str(v).strip()], key=lambda k: int(k) if k.isdigit() else 0)[:3]
                    if keys:
                        for k in keys:
                            context_parts.append(f"[Authorized Extracted Text — Page {k}]: {pages[k]}")
                        used_extracted_text = True
        except Exception:
            pass

    is_scanned_without_ocr = has_pdf_file and not used_extracted_text
    if is_scanned_without_ocr:
        context_parts.append(
            "[OCR Notice]: No selectable text was extracted for the requested page (likely a scanned image PDF without OCR)."
        )

    system_prompt = (
        "You are SmartLearn AI Tutor helping an Ethiopian student understand an authorized library learning resource. "
        "CRITICAL GROUNDING RULE: Base your response strictly on the authorized extracted page text and metadata provided below. "
        "Do NOT invent page citations, quotes, or claim that scanned/image pages contain extracted text when OCR text is absent. "
        "If no extracted text exists for the requested page, tell the student honestly that OCR text is unavailable for that scanned page and offer conceptual help on the stated topic metadata only."
    )
    user_prompt = (
        f"Authorized Resource Context:\n{chr(10).join(context_parts)}\n\n"
        f"Student Question: {req.question}"
    )

    try:
        ai_provider = get_ai_provider(req.provider or "openrouter")
        answer = ai_provider.generate_response(
            req.model or "openai/gpt-4o",
            [
                {"role": "system", "content": system_prompt},
                {"role": "user", "content": user_prompt},
            ],
        )
    except Exception:
        if is_scanned_without_ocr:
            answer = (
                f"**{res.title}** (Page {req.page_number or 1}) does not contain extracted text — "
                f"it appears to be a scanned page without OCR. I cannot cite verbatim text from this page.\n\n"
                + (f"Known metadata summary: {res.description}" if res.description else "")
            )
        else:
            excerpt = extracted_excerpt[:360] if extracted_excerpt else (context_parts[-1][:360] if context_parts else "")
            answer = (
                f"Based on **{res.title}** (by {res.author})"
                + (f" — Page {req.page_number}" if req.page_number else "")
                + f":\n\nStudy response for: \"{req.question}\".\n"
                + (f"Authorized excerpt: {excerpt}" if excerpt else "")
            )

    return AskResourceAiResponse(
        answer=answer,
        resource_id=res.id,
        resource_title=res.title,
        page_number=req.page_number,
        used_extracted_text=used_extracted_text,
        is_scanned_without_ocr=is_scanned_without_ocr,
    )


# ==========================================
# BOOKMARKS & READING PROGRESS
# ==========================================

@router.get("/bookmarks", response_model=List[BookmarkItemResponse])
def list_my_bookmarks(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    rows = (
        db.query(Bookmark)
        .options(joinedload(Bookmark.resource).joinedload(Resource.category))
        .filter(Bookmark.user_id == current_user.id)
        .order_by(Bookmark.created_at.desc())
        .all()
    )
    res_ids = [b.resource_id for b in rows if b.resource]
    bm_map, fav_ids, prog_map = _user_resource_maps(db, current_user.id, res_ids)
    return [
        BookmarkItemResponse(
            id=b.id,
            resource_id=b.resource_id,
            page_number=b.page_number,
            is_favorite=b.is_favorite,
            note=b.note,
            created_at=b.created_at,
            resource=_serialize_resource(b.resource, bookmark_map=bm_map, favorite_ids=fav_ids, progress_map=prog_map)
            if b.resource
            else None,
        )
        for b in rows
    ]


@router.post("/resources/{resource_id}/favorite", response_model=LibraryResourceResponse)
def toggle_resource_favorite(
    resource_id: int,
    req: FavoriteToggleRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    res = db.query(Resource).filter(Resource.id == resource_id).first()
    if not res:
        raise HTTPException(status_code=404, detail="Library resource not found")

    fav = (
        db.query(Favorite)
        .filter(Favorite.user_id == current_user.id, Favorite.resource_id == resource_id)
        .first()
    )
    if req.is_favorite and not fav:
        db.add(Favorite(user_id=current_user.id, resource_id=resource_id))
    elif not req.is_favorite and fav:
        db.delete(fav)

    db.query(Bookmark).filter(
        Bookmark.user_id == current_user.id,
        Bookmark.resource_id == resource_id,
    ).update({"is_favorite": req.is_favorite}, synchronize_session=False)

    db.commit()
    bm_map, fav_ids, prog_map = _user_resource_maps(db, current_user.id, [resource_id])
    return _serialize_resource(res, bookmark_map=bm_map, favorite_ids=fav_ids, progress_map=prog_map)


@router.post("/resources/{resource_id}/bookmarks", response_model=BookmarkItemResponse, status_code=status.HTTP_201_CREATED)
def upsert_bookmark(
    resource_id: int,
    req: BookmarkCreateRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    res = db.query(Resource).filter(Resource.id == resource_id).first()
    if not res:
        raise HTTPException(status_code=404, detail="Library resource not found")

    existing = (
        db.query(Bookmark)
        .filter(
            Bookmark.user_id == current_user.id,
            Bookmark.resource_id == resource_id,
            Bookmark.page_number == req.page_number,
        )
        .first()
    )
    if existing:
        existing.is_favorite = req.is_favorite
        if req.note is not None:
            existing.note = req.note
        db.commit()
        db.refresh(existing)
        bm = existing
    else:
        bm = Bookmark(
            user_id=current_user.id,
            resource_id=resource_id,
            page_number=req.page_number,
            is_favorite=req.is_favorite,
            note=req.note,
        )
        db.add(bm)
        db.commit()
        db.refresh(bm)

    if req.is_favorite:
        if not db.query(Favorite).filter(Favorite.user_id == current_user.id, Favorite.resource_id == resource_id).first():
            db.add(Favorite(user_id=current_user.id, resource_id=resource_id))
            db.commit()

    bm_map, fav_ids, prog_map = _user_resource_maps(db, current_user.id, [resource_id])
    return BookmarkItemResponse(
        id=bm.id,
        resource_id=bm.resource_id,
        page_number=bm.page_number,
        is_favorite=bm.is_favorite,
        note=bm.note,
        created_at=bm.created_at,
        resource=_serialize_resource(res, bookmark_map=bm_map, favorite_ids=fav_ids, progress_map=prog_map),
    )


@router.delete("/resources/{resource_id}/bookmarks")
def remove_bookmark(
    resource_id: int,
    page_number: Optional[int] = Query(default=None),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    query = db.query(Bookmark).filter(
        Bookmark.user_id == current_user.id,
        Bookmark.resource_id == resource_id,
    )
    if page_number is not None:
        query = query.filter(Bookmark.page_number == page_number)
    deleted = query.delete(synchronize_session=False)
    if page_number is None:
        db.query(Favorite).filter(
            Favorite.user_id == current_user.id,
            Favorite.resource_id == resource_id,
        ).delete(synchronize_session=False)
    db.commit()
    return {"removed": int(deleted)}


@router.post("/resources/{resource_id}/progress", response_model=ReadingProgressResponse)
def update_reading_progress(
    resource_id: int,
    req: ReadingProgressRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    res = db.query(Resource).filter(Resource.id == resource_id).first()
    if not res:
        raise HTTPException(status_code=404, detail="Library resource not found")

    total = max(req.total_pages, int(res.pages_count or 1), 1)
    clamped_page = max(1, min(req.current_page, total))
    pct = round((clamped_page / total) * 100.0, 1)
    completed = bool(req.is_completed) if req.is_completed is not None else (clamped_page >= total)
    now = datetime.now(timezone.utc)

    prog = (
        db.query(ReadingProgress)
        .filter(ReadingProgress.user_id == current_user.id, ReadingProgress.resource_id == resource_id)
        .first()
    )
    if not prog:
        prog = ReadingProgress(
            user_id=current_user.id,
            resource_id=resource_id,
            current_page=clamped_page,
            total_pages=total,
            progress_percentage=pct,
            is_completed=completed,
            last_opened_at=now,
        )
        db.add(prog)
    else:
        prog.current_page = clamped_page
        prog.total_pages = total
        prog.progress_percentage = pct
        prog.is_completed = completed
        prog.last_opened_at = now
    db.commit()
    db.refresh(prog)

    return ReadingProgressResponse(
        resource_id=res.id,
        current_page=prog.current_page,
        total_pages=prog.total_pages,
        progress_percentage=prog.progress_percentage,
        is_completed=prog.is_completed,
        last_opened_at=prog.last_opened_at,
    )


@router.get("/reading-history", response_model=List[LibraryResourceResponse])
def get_reading_history(
    limit: int = Query(default=10, ge=1, le=50),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    records = (
        db.query(ReadingProgress)
        .options(
            joinedload(ReadingProgress.resource).joinedload(Resource.category),
            joinedload(ReadingProgress.resource).joinedload(Resource.resource_source),
            joinedload(ReadingProgress.resource).joinedload(Resource.subject),
            joinedload(ReadingProgress.resource).joinedload(Resource.course),
        )
        .filter(ReadingProgress.user_id == current_user.id)
        .order_by(ReadingProgress.last_opened_at.desc())
        .limit(limit)
        .all()
    )
    items = [r.resource for r in records if r.resource and r.resource.is_published]
    bm_map, fav_ids, prog_map = _user_resource_maps(db, current_user.id, [i.id for i in items])
    return [_serialize_resource(i, bookmark_map=bm_map, favorite_ids=fav_ids, progress_map=prog_map) for i in items]


# ==========================================
# ADMIN HIERARCHY & RESOURCE MANAGEMENT
# ==========================================

@router.post("/admin/institutions", response_model=LibraryInstitutionResponse, status_code=status.HTTP_201_CREATED)
def admin_create_institution(
    req: LibraryInstitutionCreate,
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    existing = db.query(Institution).filter(
        or_(func.lower(Institution.name) == req.name.strip().lower(), func.lower(Institution.code) == req.code.strip().lower())
    ).first()
    if existing:
        raise HTTPException(status_code=409, detail="Institution with this name or code already exists.")
    inst = Institution(
        name=req.name.strip(),
        code=req.code.strip().upper(),
        institution_type=req.institution_type.strip(),
        city=req.city.strip(),
        country=req.country.strip(),
        website=validate_safe_external_url(req.website),
        is_verified=True,
    )
    db.add(inst)
    db.commit()
    db.refresh(inst)
    return LibraryInstitutionResponse(
        id=inst.id,
        name=inst.name,
        code=inst.code,
        institution_type=inst.institution_type,
        city=inst.city,
        country=inst.country,
        website=inst.website,
        is_verified=bool(inst.is_verified),
        faculties_count=0,
    )


@router.post("/admin/faculties", response_model=FacultyResponse, status_code=status.HTTP_201_CREATED)
def admin_create_faculty(
    req: FacultyCreate,
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    if not db.query(Institution).filter(Institution.id == req.institution_id).first():
        raise HTTPException(status_code=404, detail="Institution not found")
    existing = db.query(Faculty).filter(
        Faculty.institution_id == req.institution_id,
        func.lower(Faculty.name) == req.name.strip().lower(),
    ).first()
    if existing:
        return FacultyResponse(
            id=existing.id,
            institution_id=existing.institution_id,
            name=existing.name,
            code=existing.code,
            description=existing.description,
            display_order=existing.display_order,
            departments_count=len(existing.departments),
        )
    fac = Faculty(
        institution_id=req.institution_id,
        name=req.name.strip(),
        code=(req.code or req.name[:8]).strip().upper(),
        description=req.description,
    )
    db.add(fac)
    db.commit()
    db.refresh(fac)
    return FacultyResponse(
        id=fac.id,
        institution_id=fac.institution_id,
        name=fac.name,
        code=fac.code,
        description=fac.description,
        display_order=fac.display_order,
        departments_count=0,
    )


@router.post("/admin/departments", response_model=DepartmentResponse, status_code=status.HTTP_201_CREATED)
def admin_create_department(
    req: DepartmentCreate,
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    fac = db.query(Faculty).filter(Faculty.id == req.faculty_id).first()
    if not fac:
        raise HTTPException(status_code=404, detail="Faculty not found")
    dept = Department(
        institution_id=fac.institution_id,
        faculty_id=fac.id,
        program_type=req.program_type.strip(),
        name=req.name.strip(),
        code=(req.code or req.name[:6]).strip().upper(),
        degree_awarded=req.degree_awarded.strip(),
        duration_years=req.duration_years,
        description=req.description,
    )
    db.add(dept)
    db.flush()
    for yr in range(1, req.duration_years + 1):
        y_obj = AcademicYear(
            department_id=dept.id,
            year_number=yr,
            name="Freshman / Year 1" if yr == 1 else f"Year {yr}",
            display_order=yr,
        )
        db.add(y_obj)
        db.flush()
        db.add(Semester(academic_year_id=y_obj.id, semester_number=1, name="Semester I", display_order=1))
        db.add(Semester(academic_year_id=y_obj.id, semester_number=2, name="Semester II", display_order=2))
    db.commit()
    db.refresh(dept)
    return DepartmentResponse(
        id=dept.id,
        institution_id=dept.institution_id,
        faculty_id=dept.faculty_id,
        program_type=dept.program_type,
        name=dept.name,
        code=dept.code,
        degree_awarded=dept.degree_awarded,
        duration_years=dept.duration_years,
        description=dept.description,
        courses_count=0,
    )


@router.post("/admin/years", response_model=AcademicYearResponse, status_code=status.HTTP_201_CREATED)
def admin_create_year(
    req: AcademicYearCreate,
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    if not db.query(Department).filter(Department.id == req.department_id).first():
        raise HTTPException(status_code=404, detail="Department not found")
    yr = AcademicYear(
        department_id=req.department_id,
        year_number=req.year_number,
        name=req.name.strip(),
        display_order=req.year_number,
    )
    db.add(yr)
    db.commit()
    db.refresh(yr)
    return yr


@router.post("/admin/semesters", response_model=SemesterResponse, status_code=status.HTTP_201_CREATED)
def admin_create_semester(
    req: SemesterCreate,
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    if not db.query(AcademicYear).filter(AcademicYear.id == req.academic_year_id).first():
        raise HTTPException(status_code=404, detail="Academic year not found")
    sem = Semester(
        academic_year_id=req.academic_year_id,
        semester_number=req.semester_number,
        name=req.name.strip(),
        display_order=req.semester_number,
    )
    db.add(sem)
    db.commit()
    db.refresh(sem)
    return sem


@router.post("/admin/courses", response_model=LibraryCourseResponse, status_code=status.HTTP_201_CREATED)
def admin_create_course(
    req: LibraryCourseCreate,
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    if not db.query(Semester).filter(Semester.id == req.semester_id).first():
        raise HTTPException(status_code=404, detail="Semester not found")
    course = Course(
        department_id=req.department_id,
        academic_year_id=req.academic_year_id,
        semester_id=req.semester_id,
        code=req.code.strip(),
        title=req.title.strip(),
        credit_hours=req.credit_hours,
        description=req.description,
        prerequisites=req.prerequisites,
        is_common_course=req.is_common_course,
    )
    db.add(course)
    db.commit()
    db.refresh(course)
    return LibraryCourseResponse(
        id=course.id,
        department_id=course.department_id,
        academic_year_id=course.academic_year_id,
        semester_id=course.semester_id,
        legacy_university_course_id=course.legacy_university_course_id,
        code=course.code,
        title=course.title,
        credit_hours=course.credit_hours,
        description=course.description,
        prerequisites=course.prerequisites,
        is_common_course=bool(course.is_common_course),
        resources_count=0,
    )


@router.get("/admin/sources", response_model=List[ResourceSourceResponse])
def admin_list_resource_sources(
    db: Session = Depends(get_db),
    actor: User = Depends(get_current_active_teacher_or_admin),
):
    return list_resource_sources(include_inactive=True, db=db, current_user=actor)


@router.post("/admin/sources", response_model=ResourceSourceResponse, status_code=status.HTTP_201_CREATED)
def admin_create_resource_source(
    req: ResourceSourceCreate,
    db: Session = Depends(get_db),
    actor: User = Depends(get_current_active_teacher_or_admin),
):
    safe_url = validate_safe_external_url(req.collection_url, block_private_ips=True)
    slug = slugify_segment(req.slug or req.name, "source")
    if db.query(ResourceSource).filter(ResourceSource.slug == slug).first():
        slug = f"{slug}_{int(datetime.now(timezone.utc).timestamp()) % 10000}"

    src = ResourceSource(
        slug=slug,
        name=req.name.strip(),
        source_type=req.source_type.strip(),
        collection_url=safe_url,
        owner_organization=req.owner_organization.strip() if req.owner_organization else None,
        license_summary=req.license_summary.strip(),
        access_conditions=req.access_conditions,
        verification_status=req.verification_status.strip(),
        last_verified_at=datetime.now(timezone.utc),
        description=req.description,
        is_official=req.is_official,
        is_active=req.is_active,
        display_order=req.display_order,
    )
    db.add(src)
    db.commit()
    db.refresh(src)
    return ResourceSourceResponse(
        id=src.id,
        slug=src.slug,
        name=src.name,
        source_type=src.source_type,
        collection_url=src.collection_url,
        owner_organization=src.owner_organization,
        license_summary=src.license_summary,
        access_conditions=src.access_conditions,
        verification_status=src.verification_status,
        http_status_code=src.http_status_code,
        last_verified_at=src.last_verified_at,
        description=src.description,
        is_official=bool(src.is_official),
        is_active=bool(src.is_active),
        display_order=src.display_order,
        resources_count=0,
        created_at=src.created_at,
    )


@router.patch("/admin/sources/{source_id}", response_model=ResourceSourceResponse)
def admin_update_resource_source(
    source_id: int,
    req: ResourceSourceUpdate,
    db: Session = Depends(get_db),
    actor: User = Depends(get_current_active_teacher_or_admin),
):
    src = db.query(ResourceSource).filter(ResourceSource.id == source_id).first()
    if not src:
        raise HTTPException(status_code=404, detail="Resource source not found")
    if req.name is not None:
        src.name = req.name.strip()
    if req.source_type is not None:
        src.source_type = req.source_type.strip()
    if req.collection_url is not None:
        src.collection_url = validate_safe_external_url(req.collection_url, block_private_ips=True)
    if req.owner_organization is not None:
        src.owner_organization = req.owner_organization.strip() or None
    if req.license_summary is not None:
        src.license_summary = req.license_summary.strip()
    if req.access_conditions is not None:
        src.access_conditions = req.access_conditions
    if req.verification_status is not None:
        src.verification_status = req.verification_status.strip()
    if req.description is not None:
        src.description = req.description
    if req.is_official is not None:
        src.is_official = req.is_official
    if req.is_active is not None:
        src.is_active = req.is_active
    if req.display_order is not None:
        src.display_order = req.display_order
    src.updated_at = datetime.now(timezone.utc)
    db.commit()
    db.refresh(src)
    count = db.query(Resource).filter(Resource.source_id == src.id, Resource.is_published == True).count()
    return ResourceSourceResponse(
        id=src.id,
        slug=src.slug,
        name=src.name,
        source_type=src.source_type,
        collection_url=src.collection_url,
        owner_organization=src.owner_organization,
        license_summary=src.license_summary,
        access_conditions=src.access_conditions,
        verification_status=src.verification_status,
        http_status_code=src.http_status_code,
        last_verified_at=src.last_verified_at,
        description=src.description,
        is_official=bool(src.is_official),
        is_active=bool(src.is_active),
        display_order=src.display_order,
        resources_count=count,
        created_at=src.created_at,
    )


@router.delete("/admin/sources/{source_id}")
def admin_delete_resource_source(
    source_id: int,
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    src = db.query(ResourceSource).filter(ResourceSource.id == source_id).first()
    if not src:
        raise HTTPException(status_code=404, detail="Resource source not found")
    db.delete(src)
    db.commit()
    return {"deleted": True, "id": source_id}


@router.get("/admin/resources", response_model=PaginatedResourceResponse)
def admin_list_all_resources(
    search: Optional[str] = None,
    subject_id: Optional[int] = None,
    course_id: Optional[int] = None,
    is_published: Optional[bool] = None,
    limit: int = Query(default=40, ge=1, le=100),
    offset: int = Query(default=0, ge=0),
    db: Session = Depends(get_db),
    actor: User = Depends(get_current_active_teacher_or_admin),
):
    query = db.query(Resource).options(
        joinedload(Resource.category),
        joinedload(Resource.resource_source),
        joinedload(Resource.education_level),
        joinedload(Resource.grade),
        joinedload(Resource.stream),
        joinedload(Resource.subject),
        joinedload(Resource.institution),
        joinedload(Resource.course),
    )
    if search and search.strip():
        term = f"%{search.strip()}%"
        query = query.filter(or_(Resource.title.ilike(term), Resource.author.ilike(term)))
    if subject_id:
        query = query.filter(Resource.subject_id == subject_id)
    if course_id:
        query = query.filter(Resource.course_id == course_id)
    if is_published is not None:
        query = query.filter(Resource.is_published == is_published)

    total = query.count()
    items = query.order_by(Resource.created_at.desc()).offset(offset).limit(limit).all()
    return PaginatedResourceResponse(
        items=[_serialize_resource(i) for i in items],
        total=total,
        limit=limit,
        offset=offset,
        has_more=(offset + len(items)) < total,
    )


def _populate_context_fields(
    db: Session,
    *,
    category_id: int,
    subject_id: Optional[int],
    course_id: Optional[int],
    grade_id: Optional[int],
    stream_id: Optional[int],
):
    category = db.query(ResourceCategory).filter(ResourceCategory.id == category_id).first()
    if not category:
        raise HTTPException(status_code=404, detail="Resource category not found")

    subj = (
        db.query(Subject)
        .options(joinedload(Subject.grade), joinedload(Subject.stream))
        .filter(Subject.id == subject_id)
        .first()
        if subject_id
        else None
    )
    if subject_id and not subj:
        raise HTTPException(status_code=404, detail="Target subject not found")

    course = (
        db.query(Course)
        .options(joinedload(Course.department).joinedload(Department.institution))
        .filter(Course.id == course_id)
        .first()
        if course_id
        else None
    )
    if course_id and not course:
        raise HTTPException(status_code=404, detail="Target course not found")

    resolved_edu_level_id = None
    resolved_grade_id = grade_id
    resolved_stream_id = stream_id
    resolved_inst_id = None
    resolved_fac_id = None
    resolved_dept_id = None
    resolved_year_id = None
    resolved_sem_id = None
    accent_hex = "#2563EB"
    badge = category.name
    subtitle = ""

    if subj:
        resolved_edu_level_id = subj.education_level_id
        resolved_grade_id = subj.grade_id
        # Strictly follow workflow: Grade 9-10 subjects have stream_id == None; Grade 11-12 keep stream_id
        resolved_stream_id = subj.stream_id
        accent_hex = subj.color_hex or accent_hex
        g_name = subj.grade.name if subj.grade else ""
        s_name = subj.stream.name if subj.stream else ""
        subtitle = " • ".join(p for p in (g_name, s_name, subj.name) if p)
        logical_folder = build_logical_folder(
            grade_name=g_name or None,
            grade_slug=subj.grade.slug if subj.grade else None,
            stream_name=s_name or None,
            stream_slug=subj.stream.slug if subj.stream else None,
            subject_name=subj.name,
            subject_code=subj.code,
            category_slug=category.slug,
        )
    elif course:
        dept = course.department
        uni_lvl = db.query(EducationLevel).filter(EducationLevel.slug == "university").first()
        resolved_edu_level_id = uni_lvl.id if uni_lvl else None
        resolved_dept_id = course.department_id
        resolved_year_id = course.academic_year_id
        resolved_sem_id = course.semester_id
        resolved_fac_id = dept.faculty_id if dept else None
        resolved_inst_id = dept.institution_id if dept else None
        subtitle = f"{course.code} • {course.title}"
        logical_folder = build_logical_folder(
            institution_code=dept.institution.code if dept and dept.institution else None,
            department_name=dept.name if dept else None,
            course_code=course.code,
            category_slug=category.slug,
        )
    else:
        logical_folder = build_logical_folder(category_slug=category.slug)

    return {
        "category": category,
        "subj": subj,
        "course": course,
        "education_level_id": resolved_edu_level_id,
        "grade_id": resolved_grade_id,
        "stream_id": resolved_stream_id,
        "institution_id": resolved_inst_id,
        "faculty_id": resolved_fac_id,
        "department_id": resolved_dept_id,
        "academic_year_id": resolved_year_id,
        "semester_id": resolved_sem_id,
        "accent_hex": accent_hex,
        "badge": badge,
        "subtitle": subtitle,
        "logical_folder": logical_folder,
    }


def _find_duplicate_resource(
    db: Session,
    *,
    content_hash: Optional[str] = None,
    external_url: Optional[str] = None,
    title: Optional[str] = None,
    subject_id: Optional[int] = None,
    course_id: Optional[int] = None,
) -> Optional[Resource]:
    if content_hash:
        q = db.query(Resource).filter(Resource.content_hash == content_hash)
        if subject_id:
            q = q.filter(Resource.subject_id == subject_id)
        elif course_id:
            q = q.filter(Resource.course_id == course_id)
        dup = q.first()
        if dup:
            return dup

    if external_url:
        q = db.query(Resource).filter(func.lower(Resource.external_url) == external_url.strip().lower())
        if subject_id:
            q = q.filter(Resource.subject_id == subject_id)
        elif course_id:
            q = q.filter(Resource.course_id == course_id)
        dup = q.first()
        if dup:
            return dup

    if title and (subject_id or course_id):
        q = db.query(Resource).filter(func.lower(Resource.title) == title.strip().lower())
        if subject_id:
            q = q.filter(Resource.subject_id == subject_id)
        if course_id:
            q = q.filter(Resource.course_id == course_id)
        dup = q.first()
        if dup:
            return dup

    return None


@router.post("/admin/subjects", response_model=SubjectResponse, status_code=status.HTTP_201_CREATED)
def admin_create_subject(
    req: SubjectCreate,
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    edu = db.query(EducationLevel).filter(EducationLevel.id == req.education_level_id).first()
    grade = db.query(Grade).filter(Grade.id == req.grade_id).first()
    if not edu or not grade:
        raise HTTPException(status_code=404, detail="Education level or grade not found")

    # Enforce rule: High School (Grade 9-10) must not carry stream splits
    stream_id = None if edu.slug == "high_school" else req.stream_id
    if edu.slug == "preparatory" and not stream_id:
        raise HTTPException(status_code=400, detail="Preparatory Grade 11-12 subjects require a stream.")

    existing = (
        db.query(Subject)
        .filter(
            Subject.grade_id == grade.id,
            Subject.stream_id == stream_id,
            func.lower(Subject.code) == req.code.strip().lower(),
        )
        .first()
    )
    if existing:
        raise HTTPException(status_code=409, detail="A subject with this code already exists in this grade.")

    subj = Subject(
        education_level_id=edu.id,
        grade_id=grade.id,
        stream_id=stream_id,
        code=req.code.strip().upper(),
        name=req.name.strip(),
        description=req.description,
        curriculum_edition=req.curriculum_edition.strip(),
        is_optional=req.is_optional,
        is_available=req.is_available,
        icon=req.icon,
        color_hex=req.color_hex,
        is_official=req.is_official,
    )
    db.add(subj)
    db.commit()
    db.refresh(subj)
    return SubjectResponse(
        id=subj.id,
        education_level_id=subj.education_level_id,
        grade_id=subj.grade_id,
        stream_id=subj.stream_id,
        code=subj.code,
        name=subj.name,
        description=subj.description,
        curriculum_edition=subj.curriculum_edition,
        is_optional=bool(subj.is_optional),
        is_available=bool(subj.is_available),
        icon=subj.icon,
        color_hex=subj.color_hex,
        display_order=subj.display_order,
        is_official=subj.is_official,
        grade_name=grade.name,
        stream_name=subj.stream.name if subj.stream else None,
        resources_count=0,
        has_textbook=False,
    )


@router.patch("/admin/subjects/{subject_id}", response_model=SubjectResponse)
def admin_update_subject_config(
    subject_id: int,
    req: SubjectConfigUpdate,
    db: Session = Depends(get_db),
    admin: User = Depends(get_current_active_admin),
):
    subj = (
        db.query(Subject)
        .options(joinedload(Subject.grade), joinedload(Subject.stream))
        .filter(Subject.id == subject_id)
        .first()
    )
    if not subj:
        raise HTTPException(status_code=404, detail="Subject not found")
    if req.curriculum_edition is not None:
        subj.curriculum_edition = req.curriculum_edition.strip() or subj.curriculum_edition
    if req.is_optional is not None:
        subj.is_optional = req.is_optional
    if req.is_available is not None:
        subj.is_available = req.is_available
    if req.description is not None:
        subj.description = req.description
    db.commit()
    db.refresh(subj)
    res_count = db.query(Resource).filter(Resource.subject_id == subj.id, Resource.is_published == True).count()
    return SubjectResponse(
        id=subj.id,
        education_level_id=subj.education_level_id,
        grade_id=subj.grade_id,
        stream_id=subj.stream_id,
        code=subj.code,
        name=subj.name,
        description=subj.description,
        curriculum_edition=subj.curriculum_edition,
        is_optional=bool(subj.is_optional),
        is_available=bool(subj.is_available),
        icon=subj.icon,
        color_hex=subj.color_hex,
        display_order=subj.display_order,
        is_official=subj.is_official,
        grade_name=subj.grade.name if subj.grade else None,
        stream_name=subj.stream.name if subj.stream else None,
        resources_count=res_count,
        has_textbook=False,
    )


@router.post("/admin/resources", response_model=LibraryResourceResponse, status_code=status.HTTP_201_CREATED)
def admin_create_link_resource(
    req: LibraryResourceCreate,
    db: Session = Depends(get_db),
    actor: User = Depends(get_current_active_teacher_or_admin),
):
    ctx = _populate_context_fields(
        db,
        category_id=req.category_id,
        subject_id=req.subject_id,
        course_id=req.course_id,
        grade_id=req.grade_id,
        stream_id=req.stream_id,
    )
    src_obj = None
    if req.source_id is not None:
        src_obj = db.query(ResourceSource).filter(ResourceSource.id == req.source_id).first()
        if not src_obj:
            raise HTTPException(status_code=404, detail="Referenced resource source not found")

    safe_url = validate_safe_external_url(req.external_url, block_private_ips=True)
    if req.resource_kind in ("url", "video", "website") and not safe_url:
        raise HTTPException(status_code=400, detail="A valid http:// or https:// URL is required.")

    if not req.allow_duplicate:
        dup = _find_duplicate_resource(
            db,
            external_url=safe_url,
            title=req.title,
            subject_id=req.subject_id,
            course_id=req.course_id,
        )
        if dup:
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail=f'Duplicate resource detected: "{dup.title}" is already cataloged for this target.',
            )

    thumb_path = generate_cover_thumbnail(
        resource_key=f"link_{req.category_id}",
        title=req.title,
        subtitle=ctx["subtitle"] or req.author,
        badge=ctx["badge"],
        pages_count=req.pages_count,
        resource_kind=req.resource_kind,
        accent_hex=ctx["accent_hex"],
    )

    resolved_type = canonical_resource_type(
        req.resource_kind,
        ctx["category"].slug if ctx["category"] else None,
        req.resource_type,
    )

    res = Resource(
        title=req.title.strip(),
        author=req.author.strip() or "Unknown",
        edition=req.edition,
        language=req.language,
        source=(req.source or (src_obj.name if src_obj else None)),
        source_id=src_obj.id if src_obj else None,
        license=(req.license.strip() if req.license else (src_obj.license_summary if src_obj else None)),
        discipline=req.discipline.strip() if req.discipline else None,
        publication_year=req.publication_year,
        description=req.description,
        category_id=req.category_id,
        education_level_id=req.education_level_id or ctx["education_level_id"],
        grade_id=ctx["grade_id"],
        stream_id=ctx["stream_id"],
        subject_id=req.subject_id,
        institution_id=req.institution_id or ctx["institution_id"],
        faculty_id=req.faculty_id or ctx["faculty_id"],
        department_id=req.department_id or ctx["department_id"],
        academic_year_id=req.academic_year_id or ctx["academic_year_id"],
        semester_id=req.semester_id or ctx["semester_id"],
        course_id=req.course_id,
        resource_kind=req.resource_kind,
        resource_type=resolved_type,
        thumbnail_path=thumb_path,
        external_url=safe_url,
        pages_count=req.pages_count,
        is_download_permitted=req.is_download_permitted,
        is_published=req.is_published,
        is_authorized=req.is_authorized,
        is_sample=req.is_sample,
        verification_status=req.verification_status,
        uploader_id=actor.id,
    )
    db.add(res)
    db.commit()
    db.refresh(res)
    return _serialize_resource(res)


@router.post("/admin/resources/import-url", response_model=LibraryResourceResponse, status_code=status.HTTP_201_CREATED)
def admin_import_authorized_pdf_url(
    req: AdminUrlImportRequest,
    db: Session = Depends(get_db),
    actor: User = Depends(get_current_active_teacher_or_admin),
):
    ctx = _populate_context_fields(
        db,
        category_id=req.category_id,
        subject_id=req.subject_id,
        course_id=req.course_id,
        grade_id=req.grade_id,
        stream_id=req.stream_id,
    )
    src_obj = None
    if req.source_id is not None:
        src_obj = db.query(ResourceSource).filter(ResourceSource.id == req.source_id).first()
        if not src_obj:
            raise HTTPException(status_code=404, detail="Referenced resource source not found")

    pre = safe_fetch_remote_document(req.url)
    digest = pre[5]
    if not req.allow_duplicate:
        dup = _find_duplicate_resource(
            db,
            content_hash=digest,
            external_url=req.url,
            title=req.title,
            subject_id=req.subject_id,
            course_id=req.course_id,
        )
        if dup:
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail=f'Duplicate document detected: "{dup.title}" is already imported.',
            )

    processed = process_and_save_document(
        upload=None,
        logical_folder=ctx["logical_folder"],
        title=req.title.strip(),
        subtitle=ctx["subtitle"] or req.author,
        badge=ctx["badge"],
        accent_hex=ctx["accent_hex"],
        pre_read=pre,
    )
    resolved_type = canonical_resource_type(
        processed.resource_kind,
        ctx["category"].slug if ctx["category"] else None,
        req.resource_type,
    )

    res = Resource(
        title=req.title.strip(),
        author=req.author.strip() or "Unknown",
        edition=req.edition,
        language=req.language,
        source=req.source or (src_obj.name if src_obj else "Authorized Remote URL Import"),
        source_id=src_obj.id if src_obj else None,
        license=(req.license.strip() if req.license else (src_obj.license_summary if src_obj else None)),
        discipline=req.discipline.strip() if req.discipline else None,
        publication_year=req.publication_year,
        description=req.description,
        category_id=req.category_id,
        education_level_id=ctx["education_level_id"],
        grade_id=ctx["grade_id"],
        stream_id=ctx["stream_id"],
        subject_id=req.subject_id,
        institution_id=ctx["institution_id"],
        faculty_id=ctx["faculty_id"],
        department_id=ctx["department_id"],
        academic_year_id=ctx["academic_year_id"],
        semester_id=ctx["semester_id"],
        course_id=req.course_id,
        resource_kind=processed.resource_kind,
        resource_type=resolved_type,
        stored_file_path=processed.rel_file_path,
        original_filename=processed.original_filename,
        mime_type=processed.mime_type,
        file_size_bytes=processed.file_size_bytes,
        pages_count=processed.pages_count,
        content_hash=processed.content_hash,
        thumbnail_path=processed.rel_thumb_path,
        external_url=req.url.strip(),
        extracted_text_json=processed.extracted_text_json,
        is_download_permitted=req.is_download_permitted,
        is_published=req.is_published,
        is_authorized=True,
        is_sample=False,
        verification_status="Authorized URL Import",
        uploader_id=actor.id,
    )
    db.add(res)
    db.commit()
    db.refresh(res)
    return _serialize_resource(res)


@router.post("/admin/resources/upload", response_model=LibraryResourceResponse, status_code=status.HTTP_201_CREATED)
def admin_upload_document_resource(
    file: UploadFile = File(...),
    title: str = Form(...),
    author: str = Form("Unknown"),
    edition: Optional[str] = Form(None),
    language: str = Form("en"),
    source: Optional[str] = Form(None),
    source_id: Optional[int] = Form(None),
    license: Optional[str] = Form(None),
    discipline: Optional[str] = Form(None),
    resource_type: Optional[str] = Form(None),
    publication_year: Optional[int] = Form(None),
    description: Optional[str] = Form(None),
    category_id: int = Form(...),
    grade_id: Optional[int] = Form(None),
    stream_id: Optional[int] = Form(None),
    subject_id: Optional[int] = Form(None),
    course_id: Optional[int] = Form(None),
    is_download_permitted: bool = Form(True),
    is_published: bool = Form(True),
    allow_duplicate: bool = Form(False),
    db: Session = Depends(get_db),
    actor: User = Depends(get_current_active_teacher_or_admin),
):
    ctx = _populate_context_fields(
        db,
        category_id=category_id,
        subject_id=subject_id,
        course_id=course_id,
        grade_id=grade_id,
        stream_id=stream_id,
    )
    src_obj = db.query(ResourceSource).filter(ResourceSource.id == source_id).first() if source_id else None
    pre = inspect_upload_hash_and_type(file)
    digest = pre[5]
    if not allow_duplicate:
        dup = _find_duplicate_resource(
            db,
            content_hash=digest,
            title=title,
            subject_id=subject_id,
            course_id=course_id,
        )
        if dup:
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail=f'Duplicate document detected: "{dup.title}" is already imported.',
            )

    processed = process_and_save_document(
        upload=file,
        logical_folder=ctx["logical_folder"],
        title=title.strip(),
        subtitle=ctx["subtitle"] or author,
        badge=ctx["badge"],
        accent_hex=ctx["accent_hex"],
        pre_read=pre,
    )
    resolved_type = canonical_resource_type(
        processed.resource_kind,
        ctx["category"].slug if ctx["category"] else None,
        resource_type,
    )

    res = Resource(
        title=title.strip(),
        author=author.strip() or "Unknown",
        edition=edition,
        language=language,
        source=source or (src_obj.name if src_obj else "Authorized Curriculum Import"),
        source_id=src_obj.id if src_obj else None,
        license=(license.strip() if license else (src_obj.license_summary if src_obj else None)),
        discipline=discipline.strip() if discipline else None,
        publication_year=publication_year,
        description=description,
        category_id=category_id,
        education_level_id=ctx["education_level_id"],
        grade_id=ctx["grade_id"],
        stream_id=ctx["stream_id"],
        subject_id=subject_id,
        institution_id=ctx["institution_id"],
        faculty_id=ctx["faculty_id"],
        department_id=ctx["department_id"],
        academic_year_id=ctx["academic_year_id"],
        semester_id=ctx["semester_id"],
        course_id=course_id,
        resource_kind=processed.resource_kind,
        resource_type=resolved_type,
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
        is_sample=False,
        verification_status="Authorized Import",
        uploader_id=actor.id,
    )
    db.add(res)
    db.commit()
    db.refresh(res)
    return _serialize_resource(res)


@router.post("/admin/resources/bulk-upload", response_model=BulkUploadResponse, status_code=status.HTTP_201_CREATED)
def admin_bulk_upload_documents(
    files: List[UploadFile] = File(...),
    category_id: int = Form(...),
    grade_id: Optional[int] = Form(None),
    stream_id: Optional[int] = Form(None),
    subject_id: Optional[int] = Form(None),
    course_id: Optional[int] = Form(None),
    author: str = Form("Ethiopian Ministry of Education"),
    edition: Optional[str] = Form(None),
    language: str = Form("en"),
    source: Optional[str] = Form("Authorized Device Export / Import"),
    source_id: Optional[int] = Form(None),
    license: Optional[str] = Form(None),
    discipline: Optional[str] = Form(None),
    is_download_permitted: bool = Form(True),
    is_published: bool = Form(True),
    allow_duplicate: bool = Form(False),
    titles_json: Optional[str] = Form(None),
    db: Session = Depends(get_db),
    actor: User = Depends(get_current_active_teacher_or_admin),
):
    ctx = _populate_context_fields(
        db,
        category_id=category_id,
        subject_id=subject_id,
        course_id=course_id,
        grade_id=grade_id,
        stream_id=stream_id,
    )
    src_obj = db.query(ResourceSource).filter(ResourceSource.id == source_id).first() if source_id else None

    custom_titles: List[str] = []
    if titles_json:
        try:
            parsed = json.loads(titles_json)
            if isinstance(parsed, list):
                custom_titles = [str(t).strip() for t in parsed]
        except Exception:
            pass

    results: List[BulkUploadItemResult] = []
    uploaded_count = 0
    duplicate_count = 0
    failed_count = 0

    for idx, upload in enumerate(files):
        fname = upload.filename or f"document_{idx + 1}.pdf"
        derived_title = (
            custom_titles[idx]
            if idx < len(custom_titles) and custom_titles[idx]
            else fname.rsplit(".", 1)[0].replace("_", " ").replace("-", " ").strip()
        )
        try:
            pre = inspect_upload_hash_and_type(upload)
            digest = pre[5]
            if not allow_duplicate:
                dup = _find_duplicate_resource(
                    db,
                    content_hash=digest,
                    title=derived_title,
                    subject_id=subject_id,
                    course_id=course_id,
                )
                if dup:
                    duplicate_count += 1
                    results.append(
                        BulkUploadItemResult(
                            filename=fname,
                            is_duplicate=True,
                            error=f'Duplicate skipped (matches existing "{dup.title}").',
                        )
                    )
                    continue

            processed = process_and_save_document(
                upload=upload,
                logical_folder=ctx["logical_folder"],
                title=derived_title,
                subtitle=ctx["subtitle"] or author,
                badge=ctx["badge"],
                accent_hex=ctx["accent_hex"],
                pre_read=pre,
            )
            resolved_type = canonical_resource_type(
                processed.resource_kind,
                ctx["category"].slug if ctx["category"] else None,
            )
            res = Resource(
                title=derived_title,
                author=author.strip() or "Unknown",
                edition=edition,
                language=language,
                source=source or (src_obj.name if src_obj else None),
                source_id=src_obj.id if src_obj else None,
                license=(license.strip() if license else (src_obj.license_summary if src_obj else None)),
                discipline=discipline.strip() if discipline else None,
                category_id=category_id,
                education_level_id=ctx["education_level_id"],
                grade_id=ctx["grade_id"],
                stream_id=ctx["stream_id"],
                subject_id=subject_id,
                institution_id=ctx["institution_id"],
                faculty_id=ctx["faculty_id"],
                department_id=ctx["department_id"],
                academic_year_id=ctx["academic_year_id"],
                semester_id=ctx["semester_id"],
                course_id=course_id,
                resource_kind=processed.resource_kind,
                resource_type=resolved_type,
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
                is_sample=False,
                verification_status="Authorized Import",
                uploader_id=actor.id,
            )
            db.add(res)
            db.commit()
            db.refresh(res)
            uploaded_count += 1
            results.append(BulkUploadItemResult(filename=fname, resource=_serialize_resource(res)))
        except HTTPException as exc:
            db.rollback()
            failed_count += 1
            results.append(BulkUploadItemResult(filename=fname, error=str(exc.detail)))
        except Exception as exc:
            db.rollback()
            failed_count += 1
            results.append(BulkUploadItemResult(filename=fname, error=str(exc)))

    if uploaded_count == 0 and duplicate_count == 0 and failed_count > 0:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=results[0].error or "No valid documents were uploaded.",
        )

    return BulkUploadResponse(
        uploaded_count=uploaded_count,
        duplicate_count=duplicate_count,
        failed_count=failed_count,
        results=results,
    )


@router.post("/admin/resources/{resource_id}/file", response_model=LibraryResourceResponse)
def admin_replace_document_file(
    resource_id: int,
    file: UploadFile = File(...),
    db: Session = Depends(get_db),
    actor: User = Depends(get_current_active_teacher_or_admin),
):
    res = db.query(Resource).filter(Resource.id == resource_id).first()
    if not res:
        raise HTTPException(status_code=404, detail="Library resource not found")

    ctx = _populate_context_fields(
        db,
        category_id=res.category_id,
        subject_id=res.subject_id,
        course_id=res.course_id,
        grade_id=res.grade_id,
        stream_id=res.stream_id,
    )
    old_file = res.stored_file_path
    old_thumb = res.thumbnail_path

    processed = process_and_save_document(
        upload=file,
        logical_folder=ctx["logical_folder"],
        title=res.title,
        subtitle=ctx["subtitle"] or res.author,
        badge=ctx["badge"],
        accent_hex=ctx["accent_hex"],
    )

    res.stored_file_path = processed.rel_file_path
    res.original_filename = processed.original_filename
    res.mime_type = processed.mime_type
    res.file_size_bytes = processed.file_size_bytes
    res.pages_count = processed.pages_count
    res.content_hash = processed.content_hash
    res.thumbnail_path = processed.rel_thumb_path
    res.extracted_text_json = processed.extracted_text_json
    res.resource_kind = processed.resource_kind
    res.resource_type = canonical_resource_type(
        processed.resource_kind,
        res.category.slug if res.category else None,
    )
    res.updated_at = datetime.now(timezone.utc)
    db.commit()
    db.refresh(res)

    remove_storage_file(old_file)
    remove_storage_file(old_thumb)
    return _serialize_resource(res)


@router.patch("/admin/resources/{resource_id}", response_model=LibraryResourceResponse)
def admin_update_resource(
    resource_id: int,
    req: LibraryResourceUpdate,
    db: Session = Depends(get_db),
    actor: User = Depends(get_current_active_teacher_or_admin),
):
    res = db.query(Resource).filter(Resource.id == resource_id).first()
    if not res:
        raise HTTPException(status_code=404, detail="Library resource not found")

    if req.title is not None:
        res.title = req.title.strip()
    if req.author is not None:
        res.author = req.author.strip()
    if req.edition is not None:
        res.edition = req.edition.strip() or None
    if req.language is not None:
        res.language = req.language.strip()
    if req.source is not None:
        res.source = req.source.strip() or None
    if req.source_id is not None:
        src_obj = db.query(ResourceSource).filter(ResourceSource.id == req.source_id).first()
        if not src_obj:
            raise HTTPException(status_code=404, detail="Referenced resource source not found")
        res.source_id = src_obj.id
    if req.license is not None:
        res.license = req.license.strip() or None
    if req.discipline is not None:
        res.discipline = req.discipline.strip() or None
    if req.resource_type is not None:
        res.resource_type = canonical_resource_type(
            res.resource_kind,
            res.category.slug if res.category else None,
            req.resource_type,
        )
    if req.publication_year is not None:
        res.publication_year = req.publication_year
    if req.description is not None:
        res.description = req.description
    if req.category_id is not None:
        cat_row = db.query(ResourceCategory).filter(ResourceCategory.id == req.category_id).first()
        if not cat_row:
            raise HTTPException(status_code=404, detail="Category not found")
        res.category_id = req.category_id
        if req.resource_type is None:
            res.resource_type = canonical_resource_type(res.resource_kind, cat_row.slug)
    if req.subject_id is not None:
        subj = db.query(Subject).filter(Subject.id == req.subject_id).first()
        if not subj:
            raise HTTPException(status_code=404, detail="Subject not found")
        res.subject_id = subj.id
        res.grade_id = subj.grade_id
        res.stream_id = subj.stream_id
        res.education_level_id = subj.education_level_id
    if req.course_id is not None:
        course = db.query(Course).filter(Course.id == req.course_id).first()
        if not course:
            raise HTTPException(status_code=404, detail="Course not found")
        res.course_id = course.id
        res.department_id = course.department_id
        res.academic_year_id = course.academic_year_id
        res.semester_id = course.semester_id
    if req.external_url is not None:
        res.external_url = validate_safe_external_url(req.external_url, block_private_ips=True)
    if req.is_download_permitted is not None:
        res.is_download_permitted = req.is_download_permitted
    if req.is_published is not None:
        res.is_published = req.is_published
    if req.verification_status is not None:
        res.verification_status = req.verification_status

    res.updated_at = datetime.now(timezone.utc)
    db.commit()
    db.refresh(res)
    return _serialize_resource(res)


@router.delete("/admin/resources/{resource_id}")
def admin_delete_resource(
    resource_id: int,
    db: Session = Depends(get_db),
    actor: User = Depends(get_current_active_teacher_or_admin),
):
    res = db.query(Resource).filter(Resource.id == resource_id).first()
    if not res:
        raise HTTPException(status_code=404, detail="Library resource not found")
    old_pdf = res.stored_file_path
    old_thumb = res.thumbnail_path
    db.delete(res)
    db.commit()
    remove_storage_file(old_pdf)
    remove_storage_file(old_thumb)
    return {"deleted": True, "id": resource_id}


# ==============================================================================
# EDUCATION APP STORE & GOOGLE PLAY LEARNING CATALOG ENDPOINTS
# ==============================================================================

_ANDROID_PACKAGE_RE = re.compile(r"^[a-zA-Z][a-zA-Z0-9_]*(\.[a-zA-Z0-9_]+)+$")


def _normalize_package_and_play_url(package_name: str, play_store_url: Optional[str]) -> tuple[str, str]:
    pkg = (package_name or "").strip()
    if not _ANDROID_PACKAGE_RE.match(pkg):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Invalid Android package name format (expected reverse-domain identifier like com.example.app).",
        )
    canonical_url = f"https://play.google.com/store/apps/details?id={pkg}"
    raw_url = (play_store_url or "").strip()
    if not raw_url:
        return pkg, canonical_url
    validated = validate_safe_external_url(raw_url)
    if not validated or "play.google.com/store/apps/details" not in validated or f"id={pkg}" not in validated:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Play Store URL must match https://play.google.com/store/apps/details?id={pkg}",
        )
    return pkg, validated


def _serialize_edu_app(
    app_obj: EducationalApp,
    *,
    user_state: Optional[EducationalAppUserState] = None,
) -> EducationalAppResponse:
    links_resp: List[EducationalAppCurriculumLinkResponse] = []
    for lk in app_obj.curriculum_links or []:
        links_resp.append(
            EducationalAppCurriculumLinkResponse(
                id=lk.id,
                grade_id=lk.grade_id,
                grade_number=lk.grade.grade_number if lk.grade else None,
                grade_name=lk.grade.name if lk.grade else None,
                stream_id=lk.stream_id,
                stream_name=lk.stream.name if lk.stream else None,
                subject_id=lk.subject_id,
                subject_name=lk.subject.name if lk.subject else None,
            )
        )
    return EducationalAppResponse(
        id=app_obj.id,
        name=app_obj.name,
        developer=app_obj.developer,
        description=app_obj.description,
        category=app_obj.category,
        category_slug=app_obj.category_slug,
        icon_url=app_obj.icon_url,
        icon_name=app_obj.icon_name or "apps",
        accent_color=app_obj.accent_color or "#2563EB",
        android_package_name=app_obj.android_package_name,
        play_store_url=app_obj.play_store_url,
        ios_app_store_url=app_obj.ios_app_store_url,
        web_alternative_url=app_obj.web_alternative_url,
        supports_grade_9=bool(app_obj.supports_grade_9),
        supports_grade_10=bool(app_obj.supports_grade_10),
        supports_grade_11=bool(app_obj.supports_grade_11),
        supports_grade_12=bool(app_obj.supports_grade_12),
        supports_natural_science=bool(app_obj.supports_natural_science),
        supports_social_science=bool(app_obj.supports_social_science),
        disclaimer_note=app_obj.disclaimer_note,
        published=bool(app_obj.published),
        display_order=app_obj.display_order or 1,
        is_favorite=bool(user_state.is_favorite) if user_state else False,
        last_opened_at=user_state.last_opened_at if user_state else None,
        open_count=int(user_state.open_count or 0) if user_state else 0,
        curriculum_links=links_resp,
        created_at=app_obj.created_at,
        updated_at=app_obj.updated_at,
    )


def _apply_app_curriculum_links(
    db: Session,
    app_obj: EducationalApp,
    links: List[EducationalAppCurriculumLinkInput],
) -> None:
    db.query(EducationalAppCurriculumLink).filter(
        EducationalAppCurriculumLink.app_id == app_obj.id
    ).delete(synchronize_session=False)
    db.flush()

    for item in links:
        grade_obj = db.query(Grade).filter(Grade.id == item.grade_id).first() if item.grade_id else None
        subj_obj = db.query(Subject).filter(Subject.id == item.subject_id).first() if item.subject_id else None
        if item.subject_id and not subj_obj:
            raise HTTPException(status_code=404, detail=f"Subject {item.subject_id} not found")
        if item.grade_id and not grade_obj:
            raise HTTPException(status_code=404, detail=f"Grade {item.grade_id} not found")
        if subj_obj and not grade_obj:
            grade_obj = db.query(Grade).filter(Grade.id == subj_obj.grade_id).first()

        # Grade 9-10 has NO stream selection; only Grade 11-12 supports Natural/Social Science streams
        effective_stream_id: Optional[int] = None
        if grade_obj and grade_obj.grade_number in (11, 12):
            candidate_stream_id = item.stream_id or (subj_obj.stream_id if subj_obj else None)
            if candidate_stream_id:
                st_obj = db.query(Stream).filter(Stream.id == candidate_stream_id).first()
                if not st_obj:
                    raise HTTPException(status_code=404, detail=f"Stream {candidate_stream_id} not found")
                effective_stream_id = st_obj.id
                if st_obj.slug == "natural_science":
                    app_obj.supports_natural_science = True
                elif st_obj.slug == "social_science":
                    app_obj.supports_social_science = True

        if grade_obj:
            if grade_obj.grade_number == 9:
                app_obj.supports_grade_9 = True
            elif grade_obj.grade_number == 10:
                app_obj.supports_grade_10 = True
            elif grade_obj.grade_number == 11:
                app_obj.supports_grade_11 = True
            elif grade_obj.grade_number == 12:
                app_obj.supports_grade_12 = True

        db.add(
            EducationalAppCurriculumLink(
                app_id=app_obj.id,
                grade_id=grade_obj.id if grade_obj else None,
                stream_id=effective_stream_id,
                subject_id=subj_obj.id if subj_obj else None,
            )
        )


@router.get("/apps/categories", response_model=List[AppCategoryResponse])
def list_edu_app_categories(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    cats = db.query(AppStoreCategory).order_by(AppStoreCategory.display_order, AppStoreCategory.id).all()
    counts = dict(
        db.query(EducationalApp.category_slug, func.count(EducationalApp.id))
        .filter(EducationalApp.published == True)
        .group_by(EducationalApp.category_slug)
        .all()
    )
    return [
        AppCategoryResponse(
            id=c.id,
            slug=c.slug,
            name=c.name,
            subtitle=c.subtitle,
            icon=c.icon,
            accent_color=c.accent_color,
            display_order=c.display_order,
            app_count=int(counts.get(c.slug, 0) or 0),
        )
        for c in cats
    ]


@router.get("/apps", response_model=List[EducationalAppResponse])
def list_edu_apps(
    category_slug: Optional[str] = Query(default=None),
    search: Optional[str] = Query(default=None),
    favorites_only: bool = Query(default=False),
    recent_only: bool = Query(default=False),
    grade_id: Optional[int] = Query(default=None),
    stream_id: Optional[int] = Query(default=None),
    subject_id: Optional[int] = Query(default=None),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    q = (
        db.query(EducationalApp)
        .options(
            joinedload(EducationalApp.curriculum_links).joinedload(EducationalAppCurriculumLink.grade),
            joinedload(EducationalApp.curriculum_links).joinedload(EducationalAppCurriculumLink.stream),
            joinedload(EducationalApp.curriculum_links).joinedload(EducationalAppCurriculumLink.subject),
        )
        .filter(EducationalApp.published == True)
    )

    if category_slug and category_slug.strip().lower() not in ("", "all"):
        q = q.filter(EducationalApp.category_slug == category_slug.strip().lower())

    if search and search.strip():
        pat = f"%{search.strip()}%"
        q = q.filter(
            or_(
                EducationalApp.name.ilike(pat),
                EducationalApp.description.ilike(pat),
                EducationalApp.developer.ilike(pat),
                EducationalApp.category.ilike(pat),
                EducationalApp.android_package_name.ilike(pat),
            )
        )

    apps = q.order_by(EducationalApp.display_order, EducationalApp.id).all()

    # Load per-user state map
    states = {
        st.app_id: st
        for st in db.query(EducationalAppUserState)
        .filter(EducationalAppUserState.user_id == current_user.id)
        .all()
    }

    # Resolve optional Grade/Stream objects cleanly
    grade_obj = db.query(Grade).filter(Grade.id == grade_id).first() if grade_id else None
    stream_obj = db.query(Stream).filter(Stream.id == stream_id).first() if stream_id else None

    filtered: List[EducationalApp] = []
    for app_obj in apps:
        st = states.get(app_obj.id)
        if favorites_only and (not st or not st.is_favorite):
            continue
        if recent_only and (not st or not st.last_opened_at):
            continue

        if grade_obj is not None:
            g_num = grade_obj.grade_number
            has_grade_flag = (
                (g_num == 9 and app_obj.supports_grade_9)
                or (g_num == 10 and app_obj.supports_grade_10)
                or (g_num == 11 and app_obj.supports_grade_11)
                or (g_num == 12 and app_obj.supports_grade_12)
            )
            has_grade_link = any(lk.grade_id == grade_obj.id for lk in (app_obj.curriculum_links or []))
            if not has_grade_flag and not has_grade_link:
                continue

            # Grade 9-10 ignores stream; Grade 11-12 applies Natural / Social Science stream filter
            if g_num in (11, 12) and stream_obj is not None:
                has_stream_flag = (
                    (stream_obj.slug == "natural_science" and app_obj.supports_natural_science)
                    or (stream_obj.slug == "social_science" and app_obj.supports_social_science)
                )
                has_stream_link = any(
                    lk.grade_id == grade_obj.id and (lk.stream_id == stream_obj.id or lk.stream_id is None)
                    for lk in (app_obj.curriculum_links or [])
                )
                if not has_stream_flag and not has_stream_link:
                    continue
        elif stream_obj is not None:
            has_stream_flag = (
                (stream_obj.slug == "natural_science" and app_obj.supports_natural_science)
                or (stream_obj.slug == "social_science" and app_obj.supports_social_science)
            )
            if not has_stream_flag and not any(lk.stream_id == stream_obj.id for lk in (app_obj.curriculum_links or [])):
                continue

        if subject_id is not None:
            if not any(lk.subject_id == subject_id for lk in (app_obj.curriculum_links or [])):
                continue

        filtered.append(app_obj)

    if recent_only:
        filtered.sort(
            key=lambda a: (
                states[a.id].last_opened_at.timestamp() if states.get(a.id) and states[a.id].last_opened_at else 0.0
            ),
            reverse=True,
        )

    return [_serialize_edu_app(a, user_state=states.get(a.id)) for a in filtered]


@router.get("/apps/{app_id}", response_model=EducationalAppResponse)
def get_edu_app_detail(
    app_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    app_obj = (
        db.query(EducationalApp)
        .options(
            joinedload(EducationalApp.curriculum_links).joinedload(EducationalAppCurriculumLink.grade),
            joinedload(EducationalApp.curriculum_links).joinedload(EducationalAppCurriculumLink.stream),
            joinedload(EducationalApp.curriculum_links).joinedload(EducationalAppCurriculumLink.subject),
        )
        .filter(EducationalApp.id == app_id)
        .first()
    )
    if not app_obj or (not app_obj.published and current_user.role != "admin"):
        raise HTTPException(status_code=404, detail="Educational app not found")

    st = (
        db.query(EducationalAppUserState)
        .filter(
            EducationalAppUserState.user_id == current_user.id,
            EducationalAppUserState.app_id == app_id,
        )
        .first()
    )
    return _serialize_edu_app(app_obj, user_state=st)


@router.post("/apps/{app_id}/favorite", response_model=EducationalAppResponse)
def set_edu_app_favorite(
    app_id: int,
    req: AppFavoriteRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    app_obj = db.query(EducationalApp).filter(EducationalApp.id == app_id, EducationalApp.published == True).first()
    if not app_obj:
        raise HTTPException(status_code=404, detail="Educational app not found")

    st = (
        db.query(EducationalAppUserState)
        .filter(
            EducationalAppUserState.user_id == current_user.id,
            EducationalAppUserState.app_id == app_id,
        )
        .first()
    )
    if not st:
        st = EducationalAppUserState(
            user_id=current_user.id,
            app_id=app_id,
            is_favorite=req.is_favorite,
        )
        db.add(st)
    else:
        st.is_favorite = req.is_favorite

    fav_row = (
        db.query(Favorite)
        .filter(Favorite.user_id == current_user.id, Favorite.app_id == app_id)
        .first()
    )
    if req.is_favorite and not fav_row:
        db.add(Favorite(user_id=current_user.id, app_id=app_id))
    elif not req.is_favorite and fav_row:
        db.delete(fav_row)

    db.commit()
    db.refresh(st)
    db.refresh(app_obj)
    return _serialize_edu_app(app_obj, user_state=st)


@router.post("/apps/{app_id}/opened", response_model=EducationalAppResponse)
def record_edu_app_opened(
    app_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    app_obj = db.query(EducationalApp).filter(EducationalApp.id == app_id, EducationalApp.published == True).first()
    if not app_obj:
        raise HTTPException(status_code=404, detail="Educational app not found")

    st = (
        db.query(EducationalAppUserState)
        .filter(
            EducationalAppUserState.user_id == current_user.id,
            EducationalAppUserState.app_id == app_id,
        )
        .first()
    )
    now_utc = datetime.now(timezone.utc)
    if not st:
        st = EducationalAppUserState(
            user_id=current_user.id,
            app_id=app_id,
            is_favorite=False,
            last_opened_at=now_utc,
            open_count=1,
        )
        db.add(st)
    else:
        st.last_opened_at = now_utc
        st.open_count = int(st.open_count or 0) + 1
    db.commit()
    db.refresh(st)
    db.refresh(app_obj)
    return _serialize_edu_app(app_obj, user_state=st)


@router.get("/admin/apps", response_model=List[EducationalAppResponse])
def admin_list_edu_apps(
    db: Session = Depends(get_db),
    admin_user: User = Depends(get_current_active_admin),
):
    apps = (
        db.query(EducationalApp)
        .options(
            joinedload(EducationalApp.curriculum_links).joinedload(EducationalAppCurriculumLink.grade),
            joinedload(EducationalApp.curriculum_links).joinedload(EducationalAppCurriculumLink.stream),
            joinedload(EducationalApp.curriculum_links).joinedload(EducationalAppCurriculumLink.subject),
        )
        .order_by(EducationalApp.category_slug, EducationalApp.display_order, EducationalApp.id)
        .all()
    )
    return [_serialize_edu_app(a) for a in apps]


@router.post("/admin/apps", response_model=EducationalAppResponse, status_code=status.HTTP_201_CREATED)
def admin_create_edu_app(
    req: EducationalAppCreate,
    db: Session = Depends(get_db),
    admin_user: User = Depends(get_current_active_admin),
):
    cat_obj = db.query(AppStoreCategory).filter(AppStoreCategory.slug == req.category_slug.strip()).first()
    if not cat_obj:
        raise HTTPException(status_code=404, detail="App category not found")

    pkg, play_url = _normalize_package_and_play_url(req.android_package_name, req.play_store_url)
    if db.query(EducationalApp).filter(EducationalApp.android_package_name == pkg).first():
        raise HTTPException(status_code=409, detail=f"Package '{pkg}' already exists in catalog.")

    icon_url = validate_safe_external_url(req.icon_url)
    ios_url = validate_safe_external_url(req.ios_app_store_url)
    web_url = validate_safe_external_url(req.web_alternative_url)

    app_obj = EducationalApp(
        name=req.name.strip(),
        developer=req.developer.strip() if req.developer else None,
        description=req.description.strip(),
        category=(req.category or cat_obj.name).strip(),
        category_slug=cat_obj.slug,
        icon_url=icon_url,
        icon_name=req.icon_name.strip() or cat_obj.icon,
        accent_color=req.accent_color.strip() or cat_obj.accent_color,
        android_package_name=pkg,
        play_store_url=play_url,
        ios_app_store_url=ios_url,
        web_alternative_url=web_url,
        supports_grade_9=req.supports_grade_9,
        supports_grade_10=req.supports_grade_10,
        supports_grade_11=req.supports_grade_11,
        supports_grade_12=req.supports_grade_12,
        supports_natural_science=req.supports_natural_science,
        supports_social_science=req.supports_social_science,
        disclaimer_note=req.disclaimer_note.strip() if req.disclaimer_note else None,
        published=req.published,
        display_order=req.display_order,
        created_by=admin_user.id,
    )
    db.add(app_obj)
    db.flush()

    if req.curriculum_links:
        _apply_app_curriculum_links(db, app_obj, req.curriculum_links)

    db.commit()
    db.refresh(app_obj)
    return _serialize_edu_app(app_obj)


@router.patch("/admin/apps/{app_id}", response_model=EducationalAppResponse)
def admin_update_edu_app(
    app_id: int,
    req: EducationalAppUpdate,
    db: Session = Depends(get_db),
    admin_user: User = Depends(get_current_active_admin),
):
    app_obj = db.query(EducationalApp).filter(EducationalApp.id == app_id).first()
    if not app_obj:
        raise HTTPException(status_code=404, detail="Educational app not found")

    if req.category_slug is not None:
        cat_obj = db.query(AppStoreCategory).filter(AppStoreCategory.slug == req.category_slug.strip()).first()
        if not cat_obj:
            raise HTTPException(status_code=404, detail="App category not found")
        app_obj.category_slug = cat_obj.slug
        app_obj.category = (req.category or cat_obj.name).strip()
    elif req.category is not None:
        app_obj.category = req.category.strip()

    if req.android_package_name is not None or req.play_store_url is not None:
        next_pkg = req.android_package_name if req.android_package_name is not None else app_obj.android_package_name
        pkg, play_url = _normalize_package_and_play_url(next_pkg, req.play_store_url)
        dup = (
            db.query(EducationalApp)
            .filter(EducationalApp.android_package_name == pkg, EducationalApp.id != app_id)
            .first()
        )
        if dup:
            raise HTTPException(status_code=409, detail=f"Package '{pkg}' is already assigned to another app.")
        app_obj.android_package_name = pkg
        app_obj.play_store_url = play_url

    if req.name is not None:
        app_obj.name = req.name.strip()
    if req.developer is not None:
        app_obj.developer = req.developer.strip() or None
    if req.description is not None:
        app_obj.description = req.description.strip()
    if req.icon_url is not None:
        app_obj.icon_url = validate_safe_external_url(req.icon_url)
    if req.icon_name is not None:
        app_obj.icon_name = req.icon_name.strip()
    if req.accent_color is not None:
        app_obj.accent_color = req.accent_color.strip()
    if req.ios_app_store_url is not None:
        app_obj.ios_app_store_url = validate_safe_external_url(req.ios_app_store_url)
    if req.web_alternative_url is not None:
        app_obj.web_alternative_url = validate_safe_external_url(req.web_alternative_url)
    if req.supports_grade_9 is not None:
        app_obj.supports_grade_9 = req.supports_grade_9
    if req.supports_grade_10 is not None:
        app_obj.supports_grade_10 = req.supports_grade_10
    if req.supports_grade_11 is not None:
        app_obj.supports_grade_11 = req.supports_grade_11
    if req.supports_grade_12 is not None:
        app_obj.supports_grade_12 = req.supports_grade_12
    if req.supports_natural_science is not None:
        app_obj.supports_natural_science = req.supports_natural_science
    if req.supports_social_science is not None:
        app_obj.supports_social_science = req.supports_social_science
    if req.disclaimer_note is not None:
        app_obj.disclaimer_note = req.disclaimer_note.strip() or None
    if req.published is not None:
        app_obj.published = req.published
    if req.display_order is not None:
        app_obj.display_order = req.display_order
    if req.curriculum_links is not None:
        _apply_app_curriculum_links(db, app_obj, req.curriculum_links)

    app_obj.updated_at = datetime.now(timezone.utc)
    db.commit()
    db.refresh(app_obj)
    return _serialize_edu_app(app_obj)


@router.delete("/admin/apps/{app_id}")
def admin_delete_edu_app(
    app_id: int,
    db: Session = Depends(get_db),
    admin_user: User = Depends(get_current_active_admin),
):
    app_obj = db.query(EducationalApp).filter(EducationalApp.id == app_id).first()
    if not app_obj:
        raise HTTPException(status_code=404, detail="Educational app not found")
    db.delete(app_obj)
    db.commit()
    return {"deleted": True, "id": app_id}
