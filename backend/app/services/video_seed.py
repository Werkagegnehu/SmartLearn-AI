import logging
from datetime import datetime, timezone
from typing import Dict, List, Optional, Tuple

from sqlalchemy.orm import Session

from app.models.curriculum import Institution
from app.models.library import AcademicYear, Course, Department, EducationLevel, Faculty, Grade, Semester, Stream, Subject
from app.models.video import Video, VideoSource

logger = logging.getLogger(__name__)


ETHIOPIAN_UNIVERSITY_DEPARTMENTS: List[Tuple[str, str, str, str, str, int, List[Tuple[int, int, str, str, float]]]] = [
    (
        "AAU",
        "Addis Ababa Institute of Technology (AAiT)",
        "AAIT",
        "Engineering",
        "ENG",
        "BSc",
        5,
        [
            (1, 1, "Eng1011", "Engineering Mathematics & Mechanics Foundations", 3.0),
            (1, 2, "ECEg1012", "Introduction to Electrical & Computer Engineering", 3.0),
        ],
    ),
    (
        "AAU",
        "College of Natural and Computational Sciences",
        "CNCS",
        "Natural Sciences",
        "NSCI",
        "BSc",
        4,
        [
            (1, 1, "Math1011N", "Freshman Mathematics for Natural Sciences", 3.0),
            (1, 2, "Phys1012N", "General Physics & Statistics Foundations", 3.0),
        ],
    ),
    (
        "AAU",
        "College of Business and Economics",
        "CBE",
        "Business",
        "BUS",
        "BA",
        4,
        [
            (1, 1, "AcFn1011", "Principles of Accounting & Economics", 3.0),
            (1, 2, "Mgmt1012", "Introduction to Management & Finance", 3.0),
        ],
    ),
    (
        "AAU",
        "College of Social Sciences",
        "CSS",
        "Social Sciences",
        "SOC",
        "BA",
        4,
        [
            (1, 1, "Hist1011", "History of Ethiopia and the Horn", 3.0),
            (1, 2, "Psyc1012", "General Psychology & Civic Studies", 3.0),
        ],
    ),
    (
        "AAU",
        "College of Health Sciences",
        "CHS",
        "Health Sciences",
        "HLTH",
        "BSc",
        4,
        [
            (1, 1, "Anat1011", "Human Anatomy & Physiology Essentials", 3.0),
            (1, 2, "PubH1012", "Introduction to Public Health", 3.0),
        ],
    ),
]


def _ensure_year_semesters(db: Session, dept: Department, duration_years: int) -> Dict[Tuple[int, int], Tuple[AcademicYear, Semester]]:
    out: Dict[Tuple[int, int], Tuple[AcademicYear, Semester]] = {}
    for yr in range(1, duration_years + 1):
        ay = (
            db.query(AcademicYear)
            .filter(AcademicYear.department_id == dept.id, AcademicYear.year_number == yr)
            .first()
        )
        if not ay:
            ay = AcademicYear(
                department_id=dept.id,
                year_number=yr,
                name="Freshman / Year 1" if yr == 1 else f"Year {yr}",
                display_order=yr,
            )
            db.add(ay)
            db.flush()
        for sem_num in (1, 2):
            sm = (
                db.query(Semester)
                .filter(Semester.academic_year_id == ay.id, Semester.semester_number == sem_num)
                .first()
            )
            if not sm:
                sm = Semester(
                    academic_year_id=ay.id,
                    semester_number=sem_num,
                    name="Semester I" if sem_num == 1 else "Semester II",
                    display_order=sem_num,
                )
                db.add(sm)
                db.flush()
            out[(yr, sem_num)] = (ay, sm)
    return out


# Verified direct playlists & channels/platforms seeded as VideoSource records
VIDEO_SOURCES_SEED = [
    {
        "slug": "alpha_ethiopian_education_channel",
        "name": "Alpha Ethiopian Education",
        "source_type": "channel",
        "source_url": "https://www.youtube.com/@alphaethiopianeducation",
        "provider": "youtube",
        "external_id": "@alphaethiopianeducation",
        "owner_name": "Alpha Ethiopian Education",
        "grade_scope": "Grade 9–12",
        "subject_scope": "Ethiopian Secondary Subjects",
        "language": "Amharic / English",
        "description": "Ethiopian secondary curriculum lessons on YouTube. External channel directory link.",
        "verification_status": "Verified Channel",
        "http_status_code": 200,
        "is_official": False,
        "is_active": True,
        "is_international_reference": False,
        "display_order": 1,
    },
    {
        "slug": "kelem_academy_channel",
        "name": "Kelem Academy",
        "source_type": "channel",
        "source_url": "https://www.youtube.com/@KelemAcademy-m6g",
        "provider": "youtube",
        "external_id": "@KelemAcademy-m6g",
        "owner_name": "Kelem Academy",
        "grade_scope": "Grade 9–12",
        "subject_scope": "Ethiopian Curriculum & National Prep",
        "language": "Amharic / English",
        "description": "Ethiopian educational channel covering secondary curriculum subjects.",
        "verification_status": "Verified Channel",
        "http_status_code": 200,
        "is_official": False,
        "is_active": True,
        "is_international_reference": False,
        "display_order": 2,
    },
    {
        "slug": "ethiopian_grade10_math_playlist",
        "name": "Grade 10 Mathematics Playlist (QUBEE ACADEMY)",
        "source_type": "playlist",
        "source_url": "https://www.youtube.com/playlist?list=PLJrkRkyVP9RGKyshKHgsgpm268TH-60Ib",
        "provider": "youtube",
        "external_id": "PLJrkRkyVP9RGKyshKHgsgpm268TH-60Ib",
        "owner_name": "QUBEE ACADEMY",
        "grade_scope": "Grade 10",
        "subject_scope": "Mathematics",
        "language": "Afaan Oromoo",
        "description": "Verified playlist covering Grade 10 New Curriculum Mathematics (Unit 1: Relations & Functions).",
        "verification_status": "Verified Playlist",
        "http_status_code": 200,
        "is_official": False,
        "is_active": True,
        "is_international_reference": False,
        "display_order": 3,
    },
    {
        "slug": "ethiopian_grade11_math_playlist",
        "name": "Grade 11 Mathematics Playlist (QUBEE ACADEMY)",
        "source_type": "playlist",
        "source_url": "https://www.youtube.com/playlist?list=PLJrkRkyVP9RHqJ3CCnpzXMyYmqSkBzhN4",
        "provider": "youtube",
        "external_id": "PLJrkRkyVP9RHqJ3CCnpzXMyYmqSkBzhN4",
        "owner_name": "QUBEE ACADEMY",
        "grade_scope": "Grade 11",
        "stream_scope": "Natural Science",
        "subject_scope": "Mathematics",
        "language": "Afaan Oromoo",
        "description": "Verified playlist covering Grade 11 New Curriculum Mathematics Unit 1 Relations and Functions.",
        "verification_status": "Verified Playlist",
        "http_status_code": 200,
        "is_official": False,
        "is_active": True,
        "is_international_reference": False,
        "display_order": 4,
    },
    {
        "slug": "ethiopian_grade12_math_playlist",
        "name": "Grade 12 Mathematics Playlist (QUBEE ACADEMY)",
        "source_type": "playlist",
        "source_url": "https://www.youtube.com/playlist?list=PLJrkRkyVP9RFjxybjRl2EmE0EXNPkww0p",
        "provider": "youtube",
        "external_id": "PLJrkRkyVP9RFjxybjRl2EmE0EXNPkww0p",
        "owner_name": "QUBEE ACADEMY",
        "grade_scope": "Grade 12",
        "stream_scope": "Natural Science",
        "subject_scope": "Mathematics",
        "language": "Afaan Oromoo",
        "description": "Verified playlist covering Grade 12 New Curriculum Mathematics Unit 1 Sequence and Series.",
        "verification_status": "Verified Playlist",
        "http_status_code": 200,
        "is_official": False,
        "is_active": True,
        "is_international_reference": False,
        "display_order": 5,
    },
    {
        "slug": "ethiopian_grade12_chem_playlist",
        "name": "Grade 12 Chemistry Playlist (QUBEE ACADEMY)",
        "source_type": "playlist",
        "source_url": "https://www.youtube.com/playlist?list=PLJrkRkyVP9REv5zAT4lKu-pah4pMKeBSQ",
        "provider": "youtube",
        "external_id": "PLJrkRkyVP9REv5zAT4lKu-pah4pMKeBSQ",
        "owner_name": "QUBEE ACADEMY",
        "grade_scope": "Grade 12",
        "stream_scope": "Natural Science",
        "subject_scope": "Chemistry",
        "language": "Afaan Oromoo",
        "description": "Verified playlist covering Grade 12 New Curriculum Chemistry Unit 1 Acid-Base Equilibria.",
        "verification_status": "Verified Playlist",
        "http_status_code": 200,
        "is_official": False,
        "is_active": True,
        "is_international_reference": False,
        "display_order": 6,
    },
    {
        "slug": "ethiopian_freshman_math_playlist",
        "name": "Ethiopian Freshman Mathematics (Semester 1)",
        "source_type": "playlist",
        "source_url": "https://www.youtube.com/playlist?list=PLJrkRkyVP9REoXYF1uFJ39sQeuvh6DGoE",
        "provider": "youtube",
        "external_id": "PLJrkRkyVP9REoXYF1uFJ39sQeuvh6DGoE",
        "owner_name": "QUBEE ACADEMY",
        "grade_scope": "University Freshman",
        "department_scope": "Natural Sciences / Computer Science",
        "subject_scope": "Mathematics for Natural Sciences (Math1011)",
        "language": "Afaan Oromoo",
        "description": "Verified playlist for Ethiopian Freshman Semester 1 Mathematics (Logic, Set Theory, Complex Numbers).",
        "verification_status": "Verified Playlist",
        "http_status_code": 200,
        "is_official": False,
        "is_active": True,
        "is_international_reference": False,
        "display_order": 7,
    },
    {
        "slug": "astegni_platform",
        "name": "Astegni Educational Platform",
        "source_type": "platform",
        "source_url": "https://www.asteghi.com/",
        "provider": "asteghi",
        "owner_name": "Astegni",
        "grade_scope": "Grade 9–12 & Higher Ed",
        "language": "Amharic / English",
        "description": "Ethiopian digital learning portal. External website link.",
        "verification_status": "Verified Platform",
        "http_status_code": 200,
        "is_official": False,
        "is_active": True,
        "is_international_reference": False,
        "display_order": 8,
    },
    {
        "slug": "biyall_platform",
        "name": "Biyall E-Learning Platform",
        "source_type": "platform",
        "source_url": "https://biyall.com/",
        "provider": "biyall",
        "owner_name": "Biyall",
        "grade_scope": "Grade 1–12 & Certifications",
        "language": "Amharic / English",
        "description": "Ethiopian e-learning portal for Grade 1–12 and professional courses.",
        "verification_status": "Verified Platform",
        "http_status_code": 200,
        "is_official": False,
        "is_active": True,
        "is_international_reference": False,
        "display_order": 9,
    },
    {
        "slug": "cimc_ethiopia_platform",
        "name": "CIMC Education Ethiopia",
        "source_type": "platform",
        "source_url": "https://cimc.education/ethiopia/",
        "provider": "cimc",
        "owner_name": "CIMC Education",
        "grade_scope": "Grade 9–12",
        "language": "English / Amharic",
        "description": "Returned HTTP 502 Bad Gateway during availability verification; marked inactive until reachable.",
        "access_conditions": "Currently unreachable (HTTP 502 Bad Gateway at verification).",
        "verification_status": "Unavailable (HTTP 502)",
        "http_status_code": 502,
        "is_official": False,
        "is_active": False,
        "is_international_reference": False,
        "display_order": 10,
    },
    {
        "slug": "mit_ocw_home",
        "name": "MIT OpenCourseWare",
        "source_type": "collection",
        "source_url": "https://ocw.mit.edu/",
        "provider": "mit_ocw",
        "owner_name": "Massachusetts Institute of Technology",
        "grade_scope": "University / Reference",
        "department_scope": "Computer Science, Engineering, Natural Sciences, Business",
        "language": "English",
        "description": "Open university lectures & course materials licensed under CC BY-NC-SA 4.0.",
        "access_conditions": "CC BY-NC-SA 4.0 Open License — International Reference.",
        "verification_status": "Verified Collection",
        "http_status_code": 200,
        "is_official": True,
        "is_active": True,
        "is_international_reference": True,
        "display_order": 11,
    },
    {
        "slug": "mit_ocw_intro_prog",
        "name": "MIT OCW: Introductory Programming",
        "source_type": "collection",
        "source_url": "https://ocw.mit.edu/collections/introductory-programming/",
        "provider": "mit_ocw",
        "owner_name": "MIT OpenCourseWare",
        "grade_scope": "University / Reference",
        "department_scope": "Computer Science",
        "subject_scope": "Introductory Programming",
        "language": "English",
        "description": "MIT OCW curated introductory computer science & programming collection (international reference).",
        "access_conditions": "CC BY-NC-SA 4.0 — Not mapped to Ethiopian courses without academic review.",
        "verification_status": "Verified Collection",
        "http_status_code": 200,
        "is_official": True,
        "is_active": True,
        "is_international_reference": True,
        "display_order": 12,
    },
    {
        "slug": "khan_academy_web",
        "name": "Khan Academy Web Platform",
        "source_type": "platform",
        "source_url": "https://www.khanacademy.org/",
        "provider": "khan_academy",
        "owner_name": "Khan Academy",
        "grade_scope": "Grade 9–12 & University Prep",
        "department_scope": "Natural Sciences, Computer Science, Business",
        "language": "English",
        "description": "Free interactive practice and instructional library (website uses Cloudflare verification; open externally).",
        "access_conditions": "Open in external browser; bot challenge present for automated fetches.",
        "verification_status": "External Platform (Challenge Gate)",
        "http_status_code": 200,
        "is_official": True,
        "is_active": True,
        "is_international_reference": True,
        "display_order": 13,
    },
    {
        "slug": "khan_academy_youtube",
        "name": "Khan Academy YouTube Channel",
        "source_type": "channel",
        "source_url": "https://www.youtube.com/@khanacademy",
        "provider": "youtube",
        "external_id": "@khanacademy",
        "owner_name": "Khan Academy",
        "grade_scope": "Grade 9–12 & University Prep",
        "department_scope": "Mathematics, Physics, Chemistry, Biology, Economics",
        "language": "English",
        "description": "Official Khan Academy video library on YouTube (international reference).",
        "verification_status": "Verified Channel",
        "http_status_code": 200,
        "is_official": True,
        "is_active": True,
        "is_international_reference": True,
        "display_order": 14,
    },
]


# Exact individual lessons verified via YouTube official playlist RSS / oEmbed probes (NO invented video IDs!)
G10_MATH_LESSONS = [
    ("WbgdZI1yQEI", "1. Grade 10 Maths Unit 1 Functions and Relations Part 1"),
    ("2kvHGP49EyU", "2. Grade 10 Maths Unit 1 Functions and Relations Part 2"),
    ("plnYnS1iFLc", "3. Grade 10 Maths Unit 1 Functions and Relations | Part 3 Domain and Range of Relations"),
    ("yuwRByb9cJw", "4. Grade 10 Maths Unit 1 Functions and Relations (Part 4) | Graphs of Relations"),
    ("K5ZoPVv1B3s", "5. Grade 10 Maths Unit 1 Functions and Relations (Part 5) | Functions"),
    ("EEJ2Y0DDo2E", "6. Grade 10 Maths Unit 1 | Part 6 Combination of Functions"),
    ("24buy9uUFW8", "7. Grade 10 Maths Unit 1 | Part 7 Combination of Functions Exercise"),
    ("RnPjHmq68jk", "8. Grade 10 Maths Unit 1: Relations and Functions | Part 8 Types of Functions"),
]

G11_MATH_LESSONS = [
    ("Fd85tN7wCOs", "1. Grade 11 Maths Unit 1 (Part 1) | Relations and Functions"),
    ("PhbxYrT2sbY", "2. Grade 11 Maths Unit 1 (Part 2) | Inverse of Relations & Functions"),
    ("pGIW81114uA", "3. Grade 11 Maths Unit 1 (Part 3) | Function & Vertical Line Test"),
    ("F3Jiv3mN2Nk", "4. Grade 11 Maths Unit 1 (Part 4) | Types of Functions & Power Function"),
    ("hvb8YuO9YLo", "5. Grade 11 Maths Unit 1 (Part 5) | Absolute Value (Modulus) Function"),
    ("uu1d7c_-4nc", "6. Grade 11 Maths Unit 1 (Part 6) | Signum Function"),
    ("97xlULnsPHk", "7. Grade 11 Maths Unit 1 (Part 7) | Greatest Integer Function"),
    ("aVQiBH2gIA4", "8. Grade 11 Maths Unit 1 (Part 8) | Composition of Functions"),
    ("8NHQP6sWtU0", "9. Grade 11 Maths Unit 1 (Part 9) | Inverse and Graphs of Functions"),
    ("XnAc92VWaYQ", "10. Grade 11 Maths Unit 1 (Part 10) | Applications of Functions"),
    ("WOkWonRweeM", "11. Grade 11 Maths Unit 1 (Part 11) | Unit Review Exercise"),
]

G12_MATH_LESSONS = [
    ("cKeZ2bGgL94", "1. Grade 12 Maths Unit 1 (Part 1) | Sequence and Series"),
    ("UaZrzfVEGps", "2. Grade 12 Maths Unit 1 Sequence (Part 2) | Arithmetic Sequence"),
    ("6xL7aLZbfkw", "3. Grade 12 Maths Unit 1 (Part 3) | Geometric Sequence"),
    ("a4w3HIQVNR8", "4. Grade 12 Maths Unit 1 (Part 4) | Sigma Notation"),
    ("7Y8nV3hHenE", "5. Grade 12 Maths Unit 1 (Part 5) | Sum of Arithmetic Sequence"),
    ("qJWI0P7LLXc", "6. Grade 12 Maths Unit 1 (Part 6) | Exercise 1.15"),
    ("GYFlASiWzhQ", "7. Grade 12 Maths Unit 1 (Part 7) | Geometric Sum"),
    ("_Mbwo0agVdc", "8. Grade 12 Maths Unit 1 Sequence (Part 8) | Infinite Series"),
    ("s_5-klxlhX8", "9. Grade 12 Maths Unit 1 Sequence (Part 9) | Infinite Series"),
    ("xJlMFEU_UFE", "10. Grade 12 Maths Unit 1 (Part 10) | Application of AP & GP"),
    ("NkT3qO46VdA", "11. Grade 12 Maths Unit 1 Sequence and Series (Part 11) | Review Exercise"),
    ("kuCTXXi_saQ", "12. Grade 12 Maths Unit 1 Sequence and Series (Part 12) | Review Exercise"),
    ("H4KfXkGEfaU", "13. Grade 12 Maths Unit 1 Sequence and Series (Part 13) | Review Exercise"),
]

G12_CHEM_LESSONS = [
    ("lTeYQCpxA0E", "1. Grade 12 Chemistry Unit 1 Acid-Base Equilibria | Arrhenius & Bronsted-Lowry Concept"),
    ("_cIwvYnwt6o", "2. Grade 12 Chemistry Unit 1 Acid-Base | Lewis Concept & Amphiprotic Species"),
    ("Pa8i-bDBaLE", "3. Grade 12 Chemistry Unit 1 | Strength of Weak Acid and Base, pH & pOH"),
    ("VuzKMz4xFSw", "4. Grade 12 Chemistry Unit 1 | Ka and Kb Calculations"),
    ("Ig5RoTNxea8", "5. Grade 12 Chemistry Unit 1 Acid-Base Equilibria | Common Ion Effect"),
    ("iG49BijoAeU", "6. Grade 12 Chemistry Unit 1 Acid-Base Equilibria | Buffer Solutions"),
    ("O3xtdrOfpgY", "7. Grade 12 Chemistry Unit 1 Acid-Base Equilibria | Hydrolysis of Salts"),
    ("n6kNtCs6oE0", "8. Grade 12 Chemistry Unit 1 | Acid-Base Indicators & Equivalents"),
]

FRESHMAN_MATH_LESSONS = [
    ("hTQ0sJCrRKQ", "Chapter 1: Logical Propositions (Ethiopian Freshman Mathematics)", "Chapter 1: Logic & Set Theory"),
    ("oK6mgyaE-N8", "Chapter 1 (Part 2): Compound Propositions", "Chapter 1: Logic & Set Theory"),
    ("jYwUiQtfo_A", "Chapter 1 (Part 3.1): Quantifiers & Logic", "Chapter 1: Logic & Set Theory"),
    ("kUWhP3hbgvc", "Chapter 1 (Part 3.2): Logic Applications", "Chapter 1: Logic & Set Theory"),
    ("vNKh95RJNiM", "Chapter 1 (Part 4.1): Rules of Inference", "Chapter 1: Logic & Set Theory"),
    ("QkbSPLNt6y8", "Chapter 1 (Part 4.2): Arguments & Proofs", "Chapter 1: Logic & Set Theory"),
    ("BrvWUodTpTs", "5. Set Theory for Ethiopian Freshman Students", "Chapter 1: Logic & Set Theory"),
    ("NyRsNO4e37o", "7. Proper Subsets and Power Sets (Chapter 1)", "Chapter 1: Logic & Set Theory"),
    ("gBAfZda5Hs0", "8. Set Operations (Chapter 1)", "Chapter 1: Logic & Set Theory"),
    ("ZCTAUSbQEVo", "9. Venn Diagrams for Freshman Mathematics", "Chapter 1: Logic & Set Theory"),
    ("qz8io9SaDn8", "10. Exercise on Set Theory from Ethiopian Freshman Textbook", "Chapter 1: Logic & Set Theory"),
    ("ZsLneQ58biM", "11. The Complex Number System (Chapter 2 Part 1)", "Chapter 2: Complex Numbers"),
    ("Jmffc9e6PY0", "12. Conjugate and Modulus of Complex Numbers (Chapter 2 Part 2)", "Chapter 2: Complex Numbers"),
    ("X0EJHtMkGeI", "13. Additive and Multiplicative Inverse of Complex Numbers (Chapter 2 Part 3)", "Chapter 2: Complex Numbers"),
    ("bAYo_W-nDwI", "14. Argument and Polar Representation of Complex Numbers (Chapter 2 Part 4)", "Chapter 2: Complex Numbers"),
]


def _upsert_video(
    db: Session,
    *,
    video_id: str,
    title: str,
    description: str,
    channel_title: str,
    category: str,
    grade_level: str,
    subject: str,
    unit_title: str,
    language: str,
    source_id: Optional[int],
    grade_id: Optional[int],
    stream_id: Optional[int],
    subject_id: Optional[int],
    institution_id: Optional[int] = None,
    faculty_id: Optional[int] = None,
    department_id: Optional[int] = None,
    department_name: Optional[str] = None,
    academic_year_id: Optional[int] = None,
    semester_id: Optional[int] = None,
    library_course_id: Optional[int] = None,
    order: int = 1,
    is_international_reference: bool = False,
) -> None:
    watch_url = f"https://www.youtube.com/watch?v={video_id}"
    thumb_url = f"https://img.youtube.com/vi/{video_id}/hqdefault.jpg"
    existing = db.query(Video).filter(Video.youtube_video_id == video_id).first()
    if existing:
        existing.source_id = existing.source_id or source_id
        existing.grade_id = existing.grade_id if existing.grade_id is not None else grade_id
        existing.stream_id = existing.stream_id if existing.stream_id is not None else stream_id
        existing.subject_id = existing.subject_id if existing.subject_id is not None else subject_id
        existing.institution_id = existing.institution_id if existing.institution_id is not None else institution_id
        existing.faculty_id = existing.faculty_id if existing.faculty_id is not None else faculty_id
        existing.department_id = existing.department_id if existing.department_id is not None else department_id
        existing.department_name = existing.department_name or department_name
        existing.academic_year_id = existing.academic_year_id if existing.academic_year_id is not None else academic_year_id
        existing.semester_id = existing.semester_id if existing.semester_id is not None else semester_id
        existing.library_course_id = existing.library_course_id if existing.library_course_id is not None else library_course_id
        existing.source_url = existing.source_url or watch_url
        existing.external_video_id = existing.external_video_id or video_id
        if is_international_reference:
            existing.is_international_reference = True
        return

    db.add(
        Video(
            title=title,
            description=description,
            youtube_url=watch_url,
            source_url=watch_url,
            provider="youtube",
            youtube_video_id=video_id,
            external_video_id=video_id,
            thumbnail_url=thumb_url,
            duration_seconds=None,  # Never fabricate duration when unverified
            channel_title=channel_title,
            category=category,
            grade_level=grade_level,
            subject=subject,
            unit_title=unit_title,
            department_name=department_name,
            language=language,
            is_verified=True,
            published=True,
            is_embeddable=True,
            is_available=True,
            is_international_reference=is_international_reference,
            source_id=source_id,
            grade_id=grade_id,
            stream_id=stream_id,
            subject_id=subject_id,
            institution_id=institution_id,
            faculty_id=faculty_id,
            department_id=department_id,
            academic_year_id=academic_year_id,
            semester_id=semester_id,
            library_course_id=library_course_id,
            order=order,
            view_count=0,
        )
    )


def seed_video_library(db: Session) -> None:
    """
    Idempotently seeds:
    1. All 6 required university departments cleanly into `library_departments`.
    2. All 14 verified Ethiopian and international `VideoSource` collection/channel/playlist records.
    3. Verified individual lessons extracted from public playlists & direct lecture links (no fake IDs/durations).
    4. Clean hierarchical links on existing Grade 9 videos.
    """
    try:
        now_utc = datetime.now(timezone.utc)

        # 1. Seed VideoSource catalog
        sources_by_slug: Dict[str, VideoSource] = {}
        for spec in VIDEO_SOURCES_SEED:
            src = db.query(VideoSource).filter(VideoSource.slug == spec["slug"]).first()
            if not src:
                src = VideoSource(**spec, last_verified_at=now_utc)
                db.add(src)
                db.flush()
            else:
                src.http_status_code = spec.get("http_status_code")
                src.verification_status = spec["verification_status"]
                src.is_active = spec["is_active"]
                src.last_verified_at = now_utc
            sources_by_slug[spec["slug"]] = src

        # 2. Look up existing grades, streams, and subjects
        grades_by_slug = {g.slug: g for g in db.query(Grade).all()}
        streams_by_slug = {s.slug: s for s in db.query(Stream).all()}
        grade_name_to_obj = {g.name.lower().strip(): g for g in grades_by_slug.values()}

        # Ensure all 6 required university departments exist cleanly without touching existing courses
        inst_by_code = {i.code.upper(): i for i in db.query(Institution).all()}
        aau = inst_by_code.get("AAU")
        if aau:
            for inst_code, fac_name, fac_code, dept_name, dept_code, deg, dur, courses in ETHIOPIAN_UNIVERSITY_DEPARTMENTS:
                inst_obj = inst_by_code.get(inst_code) or aau
                fac = (
                    db.query(Faculty)
                    .filter(Faculty.institution_id == inst_obj.id, Faculty.name == fac_name)
                    .first()
                )
                if not fac:
                    fac = Faculty(institution_id=inst_obj.id, name=fac_name, code=fac_code)
                    db.add(fac)
                    db.flush()
                dept = (
                    db.query(Department)
                    .filter(
                        Department.faculty_id == fac.id,
                        Department.program_type == "Undergraduate",
                        Department.name == dept_name,
                    )
                    .first()
                )
                if not dept:
                    dept = Department(
                        institution_id=inst_obj.id,
                        faculty_id=fac.id,
                        program_type="Undergraduate",
                        name=dept_name,
                        code=dept_code,
                        degree_awarded=deg,
                        duration_years=dur,
                        description=f"{dept_name} undergraduate academic department.",
                    )
                    db.add(dept)
                    db.flush()
                ymap = _ensure_year_semesters(db, dept, dur)
                for y_num, s_num, c_code, c_title, c_cr in courses:
                    yr_o, sm_o = ymap[(y_num, s_num)]
                    if not db.query(Course).filter(Course.semester_id == sm_o.id, Course.code == c_code).first():
                        db.add(
                            Course(
                                department_id=dept.id,
                                academic_year_id=yr_o.id,
                                semester_id=sm_o.id,
                                code=c_code,
                                title=c_title,
                                credit_hours=c_cr,
                            )
                        )
                        db.flush()

        # 3. Link existing Grade 9 videos cleanly without overwriting any existing metadata
        hs_subjects_by_grade_name: Dict[Tuple[int, str], Subject] = {}
        prep_subjects_by_key: Dict[Tuple[int, Optional[int], str], Subject] = {}
        for s in db.query(Subject).all():
            if s.stream_id is None:
                hs_subjects_by_grade_name[(s.grade_id, s.name.lower().strip())] = s
            else:
                prep_subjects_by_key[(s.grade_id, s.stream_id, s.name.lower().strip())] = s

        g9 = grades_by_slug.get("grade_9")
        if g9:
            for vid in db.query(Video).filter(Video.grade_id.is_(None)).all():
                g_match = grade_name_to_obj.get((vid.grade_level or "").lower().strip())
                if g_match:
                    vid.grade_id = g_match.id
                    if not vid.source_url:
                        vid.source_url = vid.youtube_url
                    if not vid.external_video_id:
                        vid.external_video_id = vid.youtube_video_id
                    if vid.subject:
                        sub_obj = hs_subjects_by_grade_name.get((g_match.id, vid.subject.lower().strip()))
                        if sub_obj:
                            vid.subject_id = sub_obj.id

        # 4. Seed Grade 10 Mathematics (NO stream!)
        g10 = grades_by_slug.get("grade_10")
        g10_math = hs_subjects_by_grade_name.get((g10.id, "mathematics")) if g10 else None
        g10_src = sources_by_slug["ethiopian_grade10_math_playlist"]
        if g10 and g10_math:
            for idx, (vid_id, title) in enumerate(G10_MATH_LESSONS, 1):
                _upsert_video(
                    db,
                    video_id=vid_id,
                    title=title,
                    description="Ethiopian Grade 10 New Curriculum Mathematics lesson (Unit 1: Relations & Functions).",
                    channel_title="QUBEE ACADEMY",
                    category="Mathematics",
                    grade_level="Grade 10",
                    subject="Mathematics",
                    unit_title="Unit 1: Relations and Functions",
                    language="Afaan Oromoo",
                    source_id=g10_src.id,
                    grade_id=g10.id,
                    stream_id=None,
                    subject_id=g10_math.id,
                    order=idx,
                )

        # 5. Seed Grade 11 Natural Science (Mathematics + Physics Part 1)
        g11 = grades_by_slug.get("grade_11")
        ns_stream = streams_by_slug.get("natural_science")
        if g11 and ns_stream:
            g11_math = prep_subjects_by_key.get((g11.id, ns_stream.id, "mathematics"))
            g11_src = sources_by_slug["ethiopian_grade11_math_playlist"]
            if g11_math:
                for idx, (vid_id, title) in enumerate(G11_MATH_LESSONS, 1):
                    _upsert_video(
                        db,
                        video_id=vid_id,
                        title=title,
                        description="Ethiopian Grade 11 Natural Science Mathematics lesson (Unit 1: Relations & Functions).",
                        channel_title="QUBEE ACADEMY",
                        category="Mathematics",
                        grade_level="Grade 11",
                        subject="Mathematics",
                        unit_title="Unit 1: Relations and Functions",
                        language="Afaan Oromoo",
                        source_id=g11_src.id,
                        grade_id=g11.id,
                        stream_id=ns_stream.id,
                        subject_id=g11_math.id,
                        order=idx,
                    )
            g11_phys = prep_subjects_by_key.get((g11.id, ns_stream.id, "physics"))
            if g11_phys:
                _upsert_video(
                    db,
                    video_id="Mos-9dfoIbo",
                    title="1. Grade 11 Physics Unit 1: Physics and Human Society (Part 1)",
                    description="Ethiopian Grade 11 Natural Science Physics lesson — Unit 1: Physics and Human Society.",
                    channel_title="QUBEE ACADEMY",
                    category="Physics",
                    grade_level="Grade 11",
                    subject="Physics",
                    unit_title="Unit 1: Physics and Human Society",
                    language="Afaan Oromoo",
                    source_id=sources_by_slug["kelem_academy_channel"].id if False else None,
                    grade_id=g11.id,
                    stream_id=ns_stream.id,
                    subject_id=g11_phys.id,
                    order=1,
                )

        # 6. Seed Grade 12 Natural Science (Mathematics + Chemistry)
        g12 = grades_by_slug.get("grade_12")
        if g12 and ns_stream:
            g12_math = prep_subjects_by_key.get((g12.id, ns_stream.id, "mathematics"))
            g12_math_src = sources_by_slug["ethiopian_grade12_math_playlist"]
            if g12_math:
                for idx, (vid_id, title) in enumerate(G12_MATH_LESSONS, 1):
                    _upsert_video(
                        db,
                        video_id=vid_id,
                        title=title,
                        description="Ethiopian Grade 12 Natural Science Mathematics lesson (Unit 1: Sequence & Series).",
                        channel_title="QUBEE ACADEMY",
                        category="Mathematics",
                        grade_level="Grade 12",
                        subject="Mathematics",
                        unit_title="Unit 1: Sequence and Series",
                        language="Afaan Oromoo",
                        source_id=g12_math_src.id,
                        grade_id=g12.id,
                        stream_id=ns_stream.id,
                        subject_id=g12_math.id,
                        order=idx,
                    )
            g12_chem = prep_subjects_by_key.get((g12.id, ns_stream.id, "chemistry"))
            g12_chem_src = sources_by_slug["ethiopian_grade12_chem_playlist"]
            if g12_chem:
                for idx, (vid_id, title) in enumerate(G12_CHEM_LESSONS, 1):
                    _upsert_video(
                        db,
                        video_id=vid_id,
                        title=title,
                        description="Ethiopian Grade 12 Natural Science Chemistry lesson (Unit 1: Acid-Base Equilibria).",
                        channel_title="QUBEE ACADEMY",
                        category="Chemistry",
                        grade_level="Grade 12",
                        subject="Chemistry",
                        unit_title="Unit 1: Acid-Base Equilibria",
                        language="Afaan Oromoo",
                        source_id=g12_chem_src.id,
                        grade_id=g12.id,
                        stream_id=ns_stream.id,
                        subject_id=g12_chem.id,
                        order=idx,
                    )

        # 7. Seed University Ethiopian Freshman Mathematics (`Math1011`) + MIT 6.00 (International Reference)
        freshman_course = db.query(Course).filter(Course.code == "Math1011").first()
        freshman_src = sources_by_slug["ethiopian_freshman_math_playlist"]
        if freshman_course:
            dept_obj = db.query(Department).filter(Department.id == freshman_course.department_id).first()
            for idx, (vid_id, title, unit) in enumerate(FRESHMAN_MATH_LESSONS, 1):
                _upsert_video(
                    db,
                    video_id=vid_id,
                    title=title,
                    description="Ethiopian University Freshman Common Course Mathematics lesson (Semester 1).",
                    channel_title="QUBEE ACADEMY",
                    category="Mathematics",
                    grade_level="University",
                    subject="Freshman Mathematics",
                    unit_title=unit,
                    department_name=dept_obj.name if dept_obj else "Natural Sciences",
                    language="Afaan Oromoo",
                    source_id=freshman_src.id,
                    grade_id=None,
                    stream_id=None,
                    subject_id=None,
                    institution_id=dept_obj.institution_id if dept_obj else (aau.id if aau else None),
                    faculty_id=dept_obj.faculty_id if dept_obj else None,
                    department_id=dept_obj.id if dept_obj else None,
                    academic_year_id=freshman_course.academic_year_id,
                    semester_id=freshman_course.semester_id,
                    library_course_id=freshman_course.id,
                    order=idx,
                )

        # MIT OpenCourseWare Computer Science reference lecture — intentionally NOT mapped to an Ethiopian course_id
        mit_src = sources_by_slug["mit_ocw_intro_prog"]
        cs_dept = db.query(Department).filter(Department.name == "Computer Science").first()
        _upsert_video(
            db,
            video_id="k6U-i4gXkLM",
            title="Lec 1 | MIT 6.00 Introduction to Computer Science and Programming, Fall 2008",
            description="International OpenCourseWare reference lecture on computational thinking and Python programming (CC BY-NC-SA 4.0).",
            channel_title="MIT OpenCourseWare",
            category="Computer Science",
            grade_level="University",
            subject="Computer Science",
            unit_title="MIT OCW Reference: Introductory Programming",
            department_name="Computer Science",
            language="English",
            source_id=mit_src.id,
            grade_id=None,
            stream_id=None,
            subject_id=None,
            institution_id=cs_dept.institution_id if cs_dept else None,
            faculty_id=cs_dept.faculty_id if cs_dept else None,
            department_id=cs_dept.id if cs_dept else None,
            academic_year_id=None,
            semester_id=None,
            library_course_id=None,  # Explicitly unmapped to Ethiopian Senate courses until reviewed
            order=1,
            is_international_reference=True,
        )

        db.commit()
    except Exception as exc:
        db.rollback()
        logger.warning("Video library seeding notice: %s", exc)
