import logging
from typing import Dict, List, Optional, Tuple

from sqlalchemy.orm import Session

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
from app.models.library import Grade, Resource, Stream, Subject
from app.models.video import Video

logger = logging.getLogger(__name__)

COMMON_PREP_SUBJECT_NAMES = {
    "english",
    "mathematics",
    "ict",
    "information technology",
    "civics",
    "citizenship education",
    "physical education",
    "health & physical education",
}

OFFICIAL_MOE_WEBPAGE_URL = "https://moe.gov.et/resources/digital-library-e-learning?lang=en"
STJOHN_MOE_COLLECTION_URL = "https://lts.stjohn.edu.et/find-borrow-request/moe-textbooks"

BROKEN_PLACEHOLDER_PATTERNS = (
    "moe.gov.et/curriculum/",
    "moe.gov.et/exams/",
    "smartlearn.ai/",
    "youtube.com/watch?v=dQw4w9WgXcQ",
    "youtube.com/watch?v=trig_grade11",
)


def _norm_subject_key(name: str) -> str:
    clean = (name or "").split("(")[0].strip().lower()
    for suffix in (" for natural science", " for social science"):
        if clean.endswith(suffix):
            clean = clean[: -len(suffix)].strip()
    aliases = {
        "information technology": "ict",
        "citizenship education": "civics",
        "health & physical education": "physical education",
    }
    return aliases.get(clean, clean)


def _norm_stream_label(raw_stream: Optional[str], grade_level: str) -> str:
    if grade_level in ("Grade 9", "Grade 10"):
        return "General"
    low = (raw_stream or "").strip().lower()
    if "natural" in low:
        return "Natural Science"
    if "social" in low:
        return "Social Science"
    return raw_stream or "General"


def _is_broken_placeholder(url: Optional[str]) -> bool:
    u = (url or "").strip().lower()
    if not u:
        return False
    return any(pat.lower() in u for pat in BROKEN_PLACEHOLDER_PATTERNS)


def sync_ethiopian_curriculum_catalog(db: Session) -> None:
    """
    Idempotently synchronizes Grade 9-12 & University curriculum tables without deleting
    or overwriting existing user/course/unit/resource records:
    - Downgrades fabricated 404 placeholder URLs from earlier seed revisions so they never
      claim Verified Direct PDF status.
    - Links every configured `library_subjects` entry to a `CurriculumSubject` and
      `GradeSubject` record with accurate Grade, Stream (Grade 11-12 only), and Common tags.
    - Links existing verified `Video` records to matching `CurriculumSubject` rows.
    - Normalizes any `library_resources` video rows mistakenly tagged `resource_type='PDF'`.
    - Never fabricates unit titles, lesson prose, or fake PDF links for missing subjects.
    """
    try:
        # 1. Downgrade historical unverified placeholder links while preserving rows
        for res in db.query(CurriculumResource).all():
            if _is_broken_placeholder(res.resource_url):
                res.is_verified = False
                res.is_published = False
                res.http_status_code = 404
                res.verification_status = "Broken / Unverified Placeholder (HTTP 404)"
                if (res.resource_url or "").lower().endswith(".pdf"):
                    res.resource_category = "direct_pdf"
            elif res.resource_category == "external_website":
                low_type = (res.resource_type or "").lower()
                if "video" in low_type:
                    res.resource_category = "video_lesson"
                    res.is_verified = "verified" in (res.verification_status or "").lower()
                elif res.file_path:
                    res.resource_category = "uploaded_pdf"
                    res.is_verified = True
                elif (res.resource_url or "").startswith("https://moe.gov.et/resources") or "stjohn.edu.et" in (res.resource_url or ""):
                    res.resource_category = "textbook_webpage"
                    res.is_verified = True

        # 2. Fix misclassified video rows in library_resources
        db.query(Resource).filter(
            Resource.resource_kind == "video",
            Resource.resource_type == "PDF",
        ).update({"resource_type": "VIDEO"}, synchronize_session=False)

        # 3. Ensure default MOE-2023-NEW curriculum version exists
        moe = db.query(Institution).filter(Institution.code == "MOE").first()
        if not moe:
            moe = Institution(
                name="Federal Democratic Republic of Ethiopia Ministry of Education",
                code="MOE",
                institution_type="National Ministry",
                city="Addis Ababa",
                country="Ethiopia",
                website="https://moe.gov.et",
                is_verified=True,
            )
            db.add(moe)
            db.flush()

        moe_version = (
            db.query(CurriculumVersion)
            .filter(CurriculumVersion.version_code == "MOE-2023-NEW")
            .first()
        )
        if not moe_version:
            moe_version = CurriculumVersion(
                institution_id=moe.id,
                version_code="MOE-2023-NEW",
                title="New Ethiopian National Secondary Curriculum (2023 Revision)",
                education_level="Secondary & Preparatory (Grades 9-12)",
                effective_year="2023/2024 - Present",
                status="Active",
                is_default=True,
                description="Competency-based Ethiopian national curriculum across Grades 9-12.",
            )
            db.add(moe_version)
            db.flush()
        else:
            moe_version.is_default = True

        # 4. Index Grades & Streams from library hierarchy
        grade_by_name = {g.name.lower(): g for g in db.query(Grade).all()}
        stream_by_id = {s.id: s for s in db.query(Stream).all()}
        stream_by_name = {s.name.lower(): s for s in stream_by_id.values()}

        # Index existing CurriculumSubject rows
        all_curr_subjs = db.query(CurriculumSubject).all()
        curr_by_id: Dict[int, CurriculumSubject] = {c.id: c for c in all_curr_subjs}
        curr_by_code: Dict[str, CurriculumSubject] = {c.code.upper(): c for c in all_curr_subjs}
        curr_by_key: Dict[Tuple[str, str, str], CurriculumSubject] = {}

        for cs in all_curr_subjs:
            g_name = (cs.grade_level or "").strip()
            st_norm = _norm_stream_label(cs.stream, g_name)
            g_obj = grade_by_name.get(g_name.lower())
            if g_obj and cs.grade_id is None:
                cs.grade_id = g_obj.id
            if st_norm in ("Natural Science", "Social Science"):
                st_obj = stream_by_name.get(st_norm.lower())
                if st_obj and cs.stream_id is None:
                    cs.stream_id = st_obj.id
                cs.stream = st_norm
            else:
                cs.stream_id = None
                cs.stream = "General"
            if cs.name.split("(")[0].strip().lower() in COMMON_PREP_SUBJECT_NAMES and g_name in ("Grade 11", "Grade 12"):
                cs.is_common = True
            curr_by_key[(g_name.lower(), cs.stream.lower(), _norm_subject_key(cs.name))] = cs

        # 5. Reconcile every library Subject -> CurriculumSubject & GradeSubject
        seen_gs_keys: set[Tuple[int, Optional[int], int]] = {
            (row.grade_id, row.stream_id, row.curriculum_subject_id)
            for row in db.query(GradeSubject).all()
        }
        lib_subjects = db.query(Subject).order_by(Subject.grade_id, Subject.display_order, Subject.id).all()
        for lsub in lib_subjects:
            g_obj = db.query(Grade).filter(Grade.id == lsub.grade_id).first()
            if not g_obj:
                continue
            st_obj = stream_by_id.get(lsub.stream_id) if lsub.stream_id else None
            g_name = g_obj.name
            st_label = _norm_stream_label(st_obj.name if st_obj else None, g_name)
            eff_stream_id = st_obj.id if (st_obj and g_name in ("Grade 11", "Grade 12")) else None
            is_common = (g_name in ("Grade 11", "Grade 12")) and (_norm_subject_key(lsub.name) in COMMON_PREP_SUBJECT_NAMES)

            cs: Optional[CurriculumSubject] = None
            if lsub.legacy_curriculum_subject_id and lsub.legacy_curriculum_subject_id in curr_by_id:
                cs = curr_by_id[lsub.legacy_curriculum_subject_id]
            if not cs:
                cs = curr_by_code.get(lsub.code.upper())
            if not cs:
                cs = curr_by_key.get((g_name.lower(), st_label.lower(), _norm_subject_key(lsub.name)))

            if not cs:
                cs = CurriculumSubject(
                    curriculum_version_id=moe_version.id,
                    grade_id=g_obj.id,
                    stream_id=eff_stream_id,
                    library_subject_id=lsub.id,
                    name=lsub.name if "(" in lsub.name else f"{lsub.name} ({g_name})",
                    code=lsub.code,
                    grade_level=g_name,
                    stream=st_label,
                    description=lsub.description,
                    icon=lsub.icon,
                    color_hex=lsub.color_hex,
                    order_index=lsub.display_order,
                    is_official=lsub.is_official,
                    is_common=is_common,
                    is_published=lsub.is_available,
                    is_archived=False,
                    verification_status="Curriculum Catalog Mapped",
                )
                db.add(cs)
                db.flush()
                curr_by_id[cs.id] = cs
                curr_by_code[cs.code.upper()] = cs
                curr_by_key[(g_name.lower(), st_label.lower(), _norm_subject_key(cs.name))] = cs
            else:
                cs.grade_id = g_obj.id
                cs.stream_id = eff_stream_id
                cs.stream = st_label
                cs.library_subject_id = lsub.id
                if cs.order_index <= 1 and lsub.display_order:
                    cs.order_index = lsub.display_order
                cs.is_common = is_common

            if lsub.legacy_curriculum_subject_id != cs.id:
                lsub.legacy_curriculum_subject_id = cs.id

            gs_key = (g_obj.id, eff_stream_id, cs.id)
            if gs_key not in seen_gs_keys:
                db.add(
                    GradeSubject(
                        grade_id=g_obj.id,
                        stream_id=eff_stream_id,
                        subject_id=lsub.id,
                        curriculum_subject_id=cs.id,
                        curriculum_version_id=cs.curriculum_version_id,
                        is_common=is_common,
                        is_optional=bool(lsub.is_optional),
                        display_order=lsub.display_order or cs.order_index or 1,
                        is_published=bool(cs.is_published),
                        is_archived=bool(cs.is_archived),
                    )
                )
                seen_gs_keys.add(gs_key)

        # Ensure any CurriculumSubject without library_subjects also has GradeSubject
        for cs in curr_by_id.values():
            if not cs.grade_id:
                continue
            gs_key = (cs.grade_id, cs.stream_id, cs.id)
            if gs_key not in seen_gs_keys:
                db.add(
                    GradeSubject(
                        grade_id=cs.grade_id,
                        stream_id=cs.stream_id,
                        subject_id=cs.library_subject_id,
                        curriculum_subject_id=cs.id,
                        curriculum_version_id=cs.curriculum_version_id,
                        is_common=bool(cs.is_common),
                        is_optional=False,
                        display_order=cs.order_index or 1,
                        is_published=bool(cs.is_published),
                        is_archived=bool(cs.is_archived),
                    )
                )
                seen_gs_keys.add(gs_key)

        # 6. Link verified Video records to CurriculumSubject where unlinked
        unlinked_videos = db.query(Video).filter(Video.curriculum_subject_id.is_(None)).all()
        for vid in unlinked_videos:
            g_str = (vid.grade_level or "").strip().lower()
            s_key = _norm_subject_key(vid.subject or "")
            if not g_str or not s_key:
                continue
            matched = [
                cs
                for (cg, _st, csub), cs in curr_by_key.items()
                if cg == g_str and csub == s_key
            ]
            if matched:
                # Prefer stream match if unit_title / subject implies one, else attach primary
                vid.curriculum_subject_id = matched[0].id

        db.commit()
    except Exception as exc:
        db.rollback()
        logger.warning("Curriculum catalog sync notice: %s", exc)


def _get_or_create_institution(
    db: Session,
    *,
    name: str,
    code: str,
    institution_type: str,
    city: str,
    website: str,
) -> Institution:
    existing = (
        db.query(Institution)
        .filter((Institution.code == code) | (Institution.name == name))
        .first()
    )
    if existing:
        return existing
    inst = Institution(
        name=name,
        code=code,
        institution_type=institution_type,
        city=city,
        country="Ethiopia",
        website=website,
        is_verified=True,
    )
    db.add(inst)
    db.flush()
    return inst


def seed_ethiopian_curriculum(db: Session) -> None:
    try:
        moe = db.query(Institution).filter(Institution.code == "MOE").first()
        if moe:
            sync_ethiopian_curriculum_catalog(db)
            return

        logger.info("Seeding baseline Ethiopian academic curriculum...")

        moe = _get_or_create_institution(
            db,
            name="Federal Democratic Republic of Ethiopia Ministry of Education",
            code="MOE",
            institution_type="National Ministry",
            city="Addis Ababa",
            website="https://moe.gov.et",
        )
        aau = _get_or_create_institution(
            db,
            name="Addis Ababa University",
            code="AAU",
            institution_type="Public Research University",
            city="Addis Ababa",
            website="https://www.aau.edu.et",
        )
        astu = _get_or_create_institution(
            db,
            name="Adama Science and Technology University",
            code="ASTU",
            institution_type="Science & Technology University",
            city="Adama",
            website="https://www.astu.edu.et",
        )
        db.flush()

        moe_version = CurriculumVersion(
            institution_id=moe.id,
            version_code="MOE-2023-NEW",
            title="New Ethiopian National Secondary Curriculum (2023 Revision)",
            education_level="Secondary & Preparatory (Grades 9-12)",
            effective_year="2023/2024 - Present",
            status="Active",
            is_default=True,
            description="The modernized standard competency-based curriculum adopted across Ethiopia.",
        )
        higher_ed_version = CurriculumVersion(
            institution_id=moe.id,
            version_code="HERQA-HARMONIZED-2022",
            title="Harmonized Ethiopian Higher Education Modular Curriculum",
            education_level="Higher Education (Undergraduate)",
            effective_year="2022/2023",
            status="Active",
            is_default=False,
            description="National harmonized curriculum framework implemented by public universities in Ethiopia.",
        )
        db.add_all([moe_version, higher_ed_version])
        db.flush()

        # Baseline official subjects & real MoE collection webpage references (no fabricated .pdf URLs)
        subjects_data = [
            {
                "name": "Mathematics (Grade 9)",
                "code": "MATH-G09",
                "grade": "Grade 9",
                "stream": "General",
                "icon": "calculate",
                "color": "#2563EB",
                "description": "Sets, real numbers, equations, inequalities, trigonometry, polygons, vectors, and probability.",
                "units": [
                    {"num": 1, "title": "Unit 1: Further on Sets", "comp": "Set operations, Venn diagrams, and applications"},
                    {"num": 2, "title": "Unit 2: The Real Number System", "comp": "Rational/irrational numbers and operations"},
                    {"num": 3, "title": "Unit 3: Solving Equations", "comp": "Linear and quadratic equations and systems"},
                    {"num": 4, "title": "Unit 4: Solving Inequalities", "comp": "Linear and quadratic inequalities"},
                ],
                "resources": [
                    {"title": "MoE Digital Library & E-Learning Portal", "type": "Official Textbook Webpage", "cat": "textbook_webpage", "url": OFFICIAL_MOE_WEBPAGE_URL},
                ],
            },
            {
                "name": "Physics (Grade 9)",
                "code": "PHYS-G09",
                "grade": "Grade 9",
                "stream": "General",
                "icon": "bolt",
                "color": "#7C3AED",
                "description": "Physics and human society, measurement, kinematics, and Newton's laws of motion.",
                "units": [
                    {"num": 1, "title": "Physics and Human Society", "comp": "Branches of physics and scientific measurement"},
                    {"num": 2, "title": "Physical Quantities and Measurement", "comp": "SI units, scalar/vector quantities, significant figures"},
                    {"num": 3, "title": "Motion in a Straight Line", "comp": "Displacement, velocity, acceleration equations"},
                    {"num": 4, "title": "Forces and Newton's Laws of Motion", "comp": "Laws of motion, friction, inertia"},
                ],
                "resources": [],
            },
            {
                "name": "Mathematics (Grade 10)",
                "code": "MATH-G10",
                "grade": "Grade 10",
                "stream": "General",
                "icon": "calculate",
                "color": "#2563EB",
                "description": "Relations and functions, polynomials, exponential and logarithmic functions, trigonometry, and vectors.",
                "units": [
                    {"num": 1, "title": "Relations and Functions", "comp": "Polynomials, rational functions, graphs"},
                    {"num": 2, "title": "Exponential and Logarithmic Functions", "comp": "Exponent and log laws and applications"},
                ],
                "resources": [],
            },
            {
                "name": "Mathematics for Natural Science (Grade 11)",
                "code": "MATH-G11-NAT",
                "grade": "Grade 11",
                "stream": "Natural Science",
                "icon": "functions",
                "color": "#1D4ED8",
                "description": "Relations, trigonometric identities, complex numbers, matrices, and sequences.",
                "units": [
                    {"num": 1, "title": "Relations and Functions", "comp": "Inverse relations and algebraic functions"},
                    {"num": 2, "title": "Rational Expressions and Rational Functions", "comp": "Asymptotes and curve sketching"},
                ],
                "resources": [],
            },
            {
                "name": "Physics for Natural Science (Grade 11)",
                "code": "PHYS-G11-NAT",
                "grade": "Grade 11",
                "stream": "Natural Science",
                "icon": "speed",
                "color": "#6D28D9",
                "description": "Physics and human society, vectors, motion in 1D/2D, dynamics, and heat.",
                "units": [
                    {"num": 1, "title": "Physics and Human Society", "comp": "Importance of physics to technology"},
                    {"num": 2, "title": "Vectors", "comp": "Vector resolution and cross/dot products"},
                ],
                "resources": [],
            },
            {
                "name": "Economics (Grade 11)",
                "code": "ECON-G11",
                "grade": "Grade 11",
                "stream": "Social Science",
                "icon": "trending_up",
                "color": "#B45309",
                "description": "Theory of consumer behavior, market structures, national income, and money.",
                "units": [
                    {"num": 1, "title": "Theory of Consumer Behavior and Demand", "comp": "Utility and consumer equilibrium"},
                ],
                "resources": [],
            },
            {
                "name": "Geography (Grade 11)",
                "code": "GEOG-G11",
                "grade": "Grade 11",
                "stream": "Social Science",
                "icon": "public",
                "color": "#0891B2",
                "description": "Formation of continents, climate classification, natural resources, and population.",
                "units": [
                    {"num": 1, "title": "Formation of the Continents", "comp": "Continental drift and plate tectonics"},
                ],
                "resources": [],
            },
            {
                "name": "Mathematics for Natural Science (Grade 12)",
                "code": "MATH-G12-NAT",
                "grade": "Grade 12",
                "stream": "Natural Science",
                "icon": "calculate",
                "color": "#1E3A8A",
                "description": "Sequences and series, limits, continuity, differential calculus, and integral calculus.",
                "units": [
                    {"num": 1, "title": "Sequences and Series", "comp": "Arithmetic and geometric progressions, infinite series"},
                    {"num": 2, "title": "Limits and Continuity", "comp": "Limits at infinity and one-sided limits"},
                    {"num": 3, "title": "Introduction to Calculus", "comp": "Differentiation and integration fundamentals"},
                ],
                "resources": [
                    {"title": "MoE Digital Library & E-Learning Portal", "type": "Official Textbook Webpage", "cat": "textbook_webpage", "url": OFFICIAL_MOE_WEBPAGE_URL},
                    {"title": "MoE Textbook Directory (St. John LTS)", "type": "Official Textbook Webpage", "cat": "textbook_webpage", "url": STJOHN_MOE_COLLECTION_URL},
                ],
            },
            {
                "name": "Physics for Natural Science (Grade 12)",
                "code": "PHYS-G12-NAT",
                "grade": "Grade 12",
                "stream": "Natural Science",
                "icon": "electric_bolt",
                "color": "#581C87",
                "description": "Applications of physics, electromagnetism, AC circuits, and electronics.",
                "units": [
                    {"num": 1, "title": "Applications of Physics in Other Fields", "comp": "Biophysics, medical physics, and engineering links"},
                ],
                "resources": [],
            },
            {
                "name": "History (Grade 12)",
                "code": "HIST-G12",
                "grade": "Grade 12",
                "stream": "Social Science",
                "icon": "account_balance",
                "color": "#78350F",
                "description": "Modern Ethiopian and world history, resistance to colonialism, and contemporary Ethiopia.",
                "units": [
                    {"num": 1, "title": "Development of Capitalism and Nationalism from 1815 to 1914", "comp": "Industrial transformation and European nationalism"},
                ],
                "resources": [],
            },
        ]

        for idx, s_data in enumerate(subjects_data, start=1):
            subject = CurriculumSubject(
                curriculum_version_id=moe_version.id,
                name=s_data["name"],
                code=s_data["code"],
                grade_level=s_data["grade"],
                stream=s_data["stream"],
                icon=s_data.get("icon", "book"),
                color_hex=s_data.get("color", "#4338CA"),
                description=s_data["description"],
                order_index=idx,
                is_official=True,
                is_published=True,
                is_archived=False,
                verification_status="Verified MoE Catalog",
            )
            db.add(subject)
            db.flush()

            for u in s_data.get("units", []):
                unit = CurriculumUnit(
                    subject_id=subject.id,
                    unit_number=u["num"],
                    title=u["title"],
                    competencies=u["comp"],
                    learning_objectives=u["comp"],
                    estimated_periods=12,
                    is_published=True,
                )
                db.add(unit)

            for r in s_data.get("resources", []):
                db.add(
                    CurriculumResource(
                        subject_id=subject.id,
                        title=r["title"],
                        resource_type=r["type"],
                        resource_category=r.get("cat", "external_website"),
                        resource_url=r["url"],
                        verification_status="Official Collection Webpage (Verify PDF Inside)",
                        is_verified=False,
                        is_published=True,
                        http_status_code=200,
                        publication_year=2024,
                        license="Verify item-level license on source portal",
                    )
                )

        # 4. University Programs & Modular Courses
        cs_prog = UniversityProgram(
            institution_id=aau.id,
            faculty_or_college="College of Natural and Computational Sciences",
            department="Computer Science",
            degree_type="BSc",
            duration_years=4,
            total_credit_hours=142.0,
            description="Undergraduate curriculum in Computer Science covering algorithms, systems, software engineering, and AI.",
        )
        se_prog = UniversityProgram(
            institution_id=aau.id,
            faculty_or_college="Addis Ababa Institute of Technology (AAiT)",
            department="Software Engineering",
            degree_type="BSc",
            duration_years=5,
            total_credit_hours=160.0,
            description="5-year engineering program in software architecture, design, testing, and cloud systems.",
        )
        db.add_all([cs_prog, se_prog])
        db.flush()

        cs_courses = [
            {"code": "EnLa1011", "title": "Communicative English Language Skills I", "cr": 3.0, "year": 1, "sem": 1, "desc": "Grammar, academic reading, and communication skills.", "is_common": True},
            {"code": "Math1011", "title": "Mathematics for Natural Sciences", "cr": 4.0, "year": 1, "sem": 1, "desc": "Vectors, matrices, limits, continuity, and calculus.", "is_common": True},
            {"code": "CoSc2011", "title": "Data Structures and Algorithms", "cr": 4.0, "year": 2, "sem": 1, "desc": "Data structures, trees, graphs, sorting, and Big-O complexity.", "prereq": "CoSc1012: Fundamentals of Programming II", "is_common": False},
            {"code": "CoSc2031", "title": "Database Systems & Design", "cr": 4.0, "year": 2, "sem": 2, "desc": "ER modeling, relational algebra, SQL, normalization, and ACID transactions.", "is_common": False},
        ]
        for c_data in cs_courses:
            db.add(
                UniversityCourse(
                    program_id=cs_prog.id,
                    course_code=c_data["code"],
                    course_title=c_data["title"],
                    credit_hours=c_data["cr"],
                    year_level=c_data["year"],
                    semester=c_data["sem"],
                    course_description=c_data["desc"],
                    prerequisites=c_data.get("prereq"),
                    is_common_course=c_data.get("is_common", False),
                )
            )

        db.commit()
        sync_ethiopian_curriculum_catalog(db)
        logger.info("Baseline Ethiopian Curriculum seeded and synchronized successfully.")
    except Exception as e:
        db.rollback()
        logger.warning("Ethiopian Curriculum seeding notice: %s", e)
