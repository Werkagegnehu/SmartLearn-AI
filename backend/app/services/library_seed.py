import logging
from typing import Dict, List, Optional, Tuple

from sqlalchemy.orm import Session

from app.models.curriculum import (
    CurriculumSubject,
    Institution,
    UniversityCourse,
    UniversityProgram,
)
from app.models.library import (
    AcademicYear,
    Course,
    Department,
    EducationLevel,
    Faculty,
    Grade,
    Resource,
    ResourceCategory,
    Semester,
    Stream,
    Subject,
)
from app.models.video import Video

logger = logging.getLogger(__name__)


def _year_label(year_num: int) -> str:
    return "Freshman / Year 1" if year_num == 1 else f"Year {year_num}"


def _ensure_year_semesters(db: Session, department: Department, years_count: int) -> Dict[Tuple[int, int], Tuple[AcademicYear, Semester]]:
    result: Dict[Tuple[int, int], Tuple[AcademicYear, Semester]] = {}
    for year_num in range(1, max(years_count, 1) + 1):
        year_obj = (
            db.query(AcademicYear)
            .filter(AcademicYear.department_id == department.id, AcademicYear.year_number == year_num)
            .first()
        )
        if not year_obj:
            year_obj = AcademicYear(
                department_id=department.id,
                year_number=year_num,
                name=_year_label(year_num),
                display_order=year_num,
            )
            db.add(year_obj)
            db.flush()
        for sem_num, sem_name in ((1, "Semester I"), (2, "Semester II")):
            sem_obj = (
                db.query(Semester)
                .filter(Semester.academic_year_id == year_obj.id, Semester.semester_number == sem_num)
                .first()
            )
            if not sem_obj:
                sem_obj = Semester(
                    academic_year_id=year_obj.id,
                    semester_number=sem_num,
                    name=sem_name,
                    display_order=sem_num,
                )
                db.add(sem_obj)
                db.flush()
            result[(year_num, sem_num)] = (year_obj, sem_obj)
    return result


def seed_hierarchical_library(db: Session) -> None:
    """
    Idempotently seeds normalized Ethiopian education levels, Grade 9-12 streams/grades/subjects,
    configurable university hierarchy, resource categories, and existing verified YouTube video links.

    Important integrity guarantee: NEVER fabricates Ethiopian textbooks, fake MoE PDF URLs,
    or unverified authors/editions. Subjects without imported authorized textbooks remain empty
    under textbook categories until uploaded or linked by an authorized admin/teacher.
    """
    try:
        # 1. Three Primary Education Levels (exact requested order: High School -> Preparatory -> University / College)
        level_specs = [
            {
                "slug": "high_school",
                "name": "High School — Grade 9–10",
                "short_name": "High School",
                "subtitle": "Grade 9 & 10 • General Secondary Curriculum",
                "description": "General Ethiopian Grade 9 and Grade 10 subjects with textbooks, notes, exams, and video lessons.",
                "icon": "school",
                "accent_color": "#2563EB",
                "display_order": 1,
            },
            {
                "slug": "preparatory",
                "name": "Preparatory — Grade 11–12",
                "short_name": "Preparatory",
                "subtitle": "Natural & Social Science • National EUEE Prep",
                "description": "Grade 11 and Grade 12 tracks divided into Natural Science and Social Science streams after grade selection.",
                "icon": "auto_awesome",
                "accent_color": "#7C3AED",
                "display_order": 2,
            },
            {
                "slug": "university",
                "name": "University / College",
                "short_name": "University / College",
                "subtitle": "Institutions • Faculties • Departments • Courses",
                "description": "Ethiopian Higher Education modular courses across Undergraduate, Postgraduate, and Diploma / TVET programs.",
                "icon": "account_balance",
                "accent_color": "#0891B2",
                "display_order": 3,
            },
        ]

        levels: Dict[str, EducationLevel] = {}
        for spec in level_specs:
            lvl = db.query(EducationLevel).filter(EducationLevel.slug == spec["slug"]).first()
            if not lvl:
                lvl = EducationLevel(**spec)
                db.add(lvl)
                db.flush()
            else:
                lvl.name = spec["name"]
                lvl.short_name = spec["short_name"]
                lvl.subtitle = spec["subtitle"]
                lvl.description = spec["description"]
                lvl.display_order = spec["display_order"]
            levels[spec["slug"]] = lvl

        # 2. Resource Categories (School & University)
        category_specs = [
            ("official_textbook", "Official Textbook", "school", "menu_book", 1),
            ("student_textbook", "Student Textbook", "school", "auto_stories", 2),
            ("teacher_guide", "Teacher Guide", "school", "cast_for_education", 3),
            ("course_textbook", "Course Textbooks", "university", "menu_book", 4),
            ("lecture_slides", "Lecture Slides", "university", "slideshow", 5),
            ("pdf_book", "PDF Books", "university", "picture_as_pdf", 6),
            ("reference_book", "Reference Books", "both", "library_books", 7),
            ("word_document", "Word Documents", "both", "article", 8),
            ("online_book", "Online Books", "both", "language", 9),
            ("educational_website", "Educational Websites", "both", "public", 10),
            ("research_paper", "Research Papers", "university", "science", 11),
            ("assignment", "Assignments", "university", "assignment", 12),
            ("revision_notes", "Revision Notes", "both", "edit_note", 13),
            ("past_exam", "Past Exams & Quizzes", "both", "quiz", 14),
            ("pdf_document", "PDF Documents", "school", "picture_as_pdf", 15),
            ("video_link", "Video Lessons", "both", "play_circle_filled", 16),
        ]
        categories: Dict[str, ResourceCategory] = {}
        for slug, name, scope, icon, order in category_specs:
            cat = db.query(ResourceCategory).filter(ResourceCategory.slug == slug).first()
            if not cat:
                cat = ResourceCategory(
                    slug=slug,
                    name=name,
                    scope=scope,
                    icon=icon,
                    display_order=order,
                )
                db.add(cat)
                db.flush()
            else:
                cat.name = name
                cat.scope = scope
                cat.display_order = order
            categories[slug] = cat

        # 3. Streams ONLY for Preparatory (Grade 11-12) — NEVER Grade 9-10!
        prep_lvl = levels["preparatory"]
        streams: Dict[str, Stream] = {}
        stream_defs = [
            (
                "natural_science",
                "Natural Science",
                "Biology, Chemistry, Physics, Technical Drawing, Mathematics, English, ICT, Civics & Physical Education.",
                "science",
                "#0284C7",
                1,
            ),
            (
                "social_science",
                "Social Science",
                "Geography, History, Economics, General Business, Mathematics, English, ICT, Civics & Physical Education.",
                "public",
                "#D97706",
                2,
            ),
        ]
        for s_slug, s_name, s_desc, s_icon, s_color, s_order in stream_defs:
            st = (
                db.query(Stream)
                .filter(Stream.education_level_id == prep_lvl.id, Stream.slug == s_slug)
                .first()
            )
            if not st:
                st = Stream(
                    education_level_id=prep_lvl.id,
                    slug=s_slug,
                    name=s_name,
                    description=s_desc,
                    icon=s_icon,
                    accent_color=s_color,
                    display_order=s_order,
                )
                db.add(st)
                db.flush()
            else:
                st.description = s_desc
            streams[s_slug] = st

        # 4. Grades (Grade 9, 10 under high_school; Grade 11, 12 under preparatory)
        grade_defs = [
            ("high_school", "grade_9", "Grade 9", 9, "First year of Ethiopian General Secondary Education", 1),
            ("high_school", "grade_10", "Grade 10", 10, "Second year of Ethiopian General Secondary Education", 2),
            ("preparatory", "grade_11", "Grade 11", 11, "First year of Ethiopian Preparatory School (Select stream next)", 1),
            ("preparatory", "grade_12", "Grade 12", 12, "Ethiopian University Entrance Examination (EUEE) Year", 2),
        ]
        grades: Dict[str, Grade] = {}
        for lvl_slug, g_slug, g_name, g_num, g_desc, g_order in grade_defs:
            lvl = levels[lvl_slug]
            g = (
                db.query(Grade)
                .filter(Grade.education_level_id == lvl.id, Grade.slug == g_slug)
                .first()
            )
            if not g:
                g = Grade(
                    education_level_id=lvl.id,
                    slug=g_slug,
                    name=g_name,
                    grade_number=g_num,
                    description=g_desc,
                    display_order=g_order,
                )
                db.add(g)
                db.flush()
            grades[g_slug] = g

        # Index legacy CurriculumSubject records for linking (optional cross-reference)
        legacy_subjects = db.query(CurriculumSubject).all()
        legacy_by_code = {s.code.upper(): s.id for s in legacy_subjects}

        # 5A. High School (Grade 9-10) General Subjects — NO stream_id!
        # Format: (g_slug, code, name, icon, color, desc, order, legacy_code, is_optional)
        hs_subjects: List[Tuple[str, str, str, str, str, str, int, Optional[str], bool]] = [
            # Grade 9 General Subjects
            ("grade_9", "ENG-G9", "English", "translate", "#EA580C", "Reading comprehension, grammar, vocabulary, and academic writing.", 1, "ENG-G09", False),
            ("grade_9", "MATH-G9", "Mathematics", "calculate", "#2563EB", "Number systems, equations, functions, geometry, and statistics.", 2, "MATH-G09", False),
            ("grade_9", "PHYS-G9", "Physics", "bolt", "#7C3AED", "Measurement, kinematics, forces, Newton's laws, work and energy.", 3, "PHYS-G09", False),
            ("grade_9", "CHEM-G9", "Chemistry", "science", "#059669", "Atomic structure, periodic classification, and chemical bonding.", 4, "CHEM-G09", False),
            ("grade_9", "BIOL-G9", "Biology", "biotech", "#16A34A", "Cell biology, human physiology, microorganisms, and ecology.", 5, "BIOL-G09", False),
            ("grade_9", "GEOG-G9", "Geography", "public", "#0891B2", "Physical geography of Ethiopia, climate, and map reading.", 6, "GEOG-G09", False),
            ("grade_9", "HIST-G9", "History", "account_balance", "#92400E", "Ancient civilizations, medieval Ethiopian history, and heritage.", 7, "HIST-G09", False),
            ("grade_9", "ECON-G9", "Economics", "trending_up", "#B45309", "Scarcity, economic systems, demand, supply, and markets.", 8, "ECON-G09", False),
            ("grade_9", "IT-G9", "Information Technology", "computer", "#0284C7", "Computing fundamentals, productivity tools, and digital literacy.", 9, "ICT-G09", False),
            ("grade_9", "CIT-G9", "Citizenship Education", "gavel", "#4F46E5", "Ethics, constitutional values, democracy, and civic responsibility.", 10, "CIT-G09", False),
            ("grade_9", "HPE-G9", "Health & Physical Education", "fitness_center", "#0EA5E9", "Physical fitness, nutrition, and sport fundamentals.", 11, "HPE-G09", False),
            ("grade_9", "AMH-G9", "Amharic", "menu_book", "#DC2626", "Amharic grammar, literature, composition, and comprehension.", 12, "AMH-G09", True),
            ("grade_9", "AFA-G9", "Afaan Oromoo", "menu_book", "#0D9488", "Afaan Oromoo grammar, literature, and communication skills.", 13, "AFA-G09", True),

            # Grade 10 General Subjects
            ("grade_10", "ENG-G10", "English", "translate", "#EA580C", "Academic English reading, grammar, and structured essays.", 1, None, False),
            ("grade_10", "MATH-G10", "Mathematics", "calculate", "#2563EB", "Polynomials, exponential/logarithmic functions, trigonometry, vectors.", 2, "MATH-G10", False),
            ("grade_10", "PHYS-G10", "Physics", "bolt", "#7C3AED", "Projectile motion, electricity, magnetism, waves, and optics.", 3, "PHYS-G10", False),
            ("grade_10", "CHEM-G10", "Chemistry", "science", "#059669", "Organic chemistry intro, acids, bases, salts, and electrochemistry.", 4, None, False),
            ("grade_10", "BIOL-G10", "Biology", "biotech", "#16A34A", "Biotechnology, genetics intro, plant biology, and conservation.", 5, None, False),
            ("grade_10", "GEOG-G10", "Geography", "public", "#0891B2", "Global climates, population studies, and economic geography of Africa.", 6, None, False),
            ("grade_10", "HIST-G10", "History", "account_balance", "#92400E", "Modern world history, colonial resistance in Africa, and Ethiopian history.", 7, None, False),
            ("grade_10", "ECON-G10", "Economics", "trending_up", "#B45309", "Production, market structures, money, banking, and development.", 8, None, False),
            ("grade_10", "IT-G10", "Information Technology", "computer", "#0284C7", "Databases, networking fundamentals, multimedia, and web intro.", 9, None, False),
            ("grade_10", "CIT-G10", "Citizenship Education", "gavel", "#4F46E5", "Rule of law, equality, civic engagement, and global citizenship.", 10, None, False),
            ("grade_10", "HPE-G10", "Health & Physical Education", "fitness_center", "#0EA5E9", "Physical conditioning, teamwork, and preventive health.", 11, None, False),
            ("grade_10", "AMH-G10", "Amharic", "menu_book", "#DC2626", "Advanced Amharic literature, syntax, and writing.", 12, None, True),
            ("grade_10", "AFA-G10", "Afaan Oromoo", "menu_book", "#0D9488", "Advanced Afaan Oromoo literature, composition, and rhetoric.", 13, None, True),
        ]

        subjects_by_grade_name: Dict[Tuple[str, str], List[Subject]] = {}
        hs_lvl = levels["high_school"]
        for g_slug, code, name, icon, color, desc, order, leg_code, is_opt in hs_subjects:
            grade_obj = grades[g_slug]
            subj = (
                db.query(Subject)
                .filter(
                    Subject.grade_id == grade_obj.id,
                    Subject.stream_id.is_(None),
                    (Subject.code == code) | (Subject.name == name),
                )
                .first()
            )
            if not subj:
                subj = Subject(
                    education_level_id=hs_lvl.id,
                    grade_id=grade_obj.id,
                    stream_id=None,
                    legacy_curriculum_subject_id=legacy_by_code.get(leg_code) if leg_code else None,
                    code=code,
                    name=name,
                    description=desc,
                    curriculum_edition="2023 MoE Edition",
                    is_optional=is_opt,
                    is_available=True,
                    icon=icon,
                    color_hex=color,
                    display_order=order,
                    is_official=True,
                )
                db.add(subj)
                db.flush()
            subjects_by_grade_name.setdefault((grade_obj.name.lower(), name.lower()), []).append(subj)

        # 5B. Preparatory (Grade 11-12) Stream Subjects
        # Format: (g_slug, stream_slug, code, name, icon, color, desc, order, legacy_code, is_optional)
        prep_subjects: List[Tuple[str, str, str, str, str, str, str, int, Optional[str], bool]] = [
            # Grade 11 - Natural Science
            ("grade_11", "natural_science", "BIOL-G11-NS", "Biology", "biotech", "#15803D", "Enzymes, cellular biology, bioenergetics, and human systems.", 1, None, False),
            ("grade_11", "natural_science", "CHEM-G11-NS", "Chemistry", "science", "#047857", "Atomic theory, chemical bonding, gas laws, kinetics, and equilibrium.", 2, "CHEM-G11-NAT", False),
            ("grade_11", "natural_science", "PHYS-G11-NS", "Physics", "speed", "#6D28D9", "2D kinematics, dynamics, circular motion, gravitation, and fluid mechanics.", 3, "PHYS-G11-NAT", False),
            ("grade_11", "natural_science", "TD-G11-NS", "Technical Drawing", "architecture", "#0369A1", "Orthographic projection, isometric drawing, and geometric constructions.", 4, None, False),
            ("grade_11", "natural_science", "AGRI-G11-NS", "Agriculture", "eco", "#15803D", "Crop production, animal husbandry, soil conservation, and sustainable agriculture.", 5, None, False),
            ("grade_11", "natural_science", "MATH-G11-NS", "Mathematics", "functions", "#1D4ED8", "Relations, trigonometric identities, matrices, vectors, and complex numbers.", 6, "MATH-G11-NAT", False),
            ("grade_11", "natural_science", "ENG-G11-NS", "English", "translate", "#EA580C", "Preparatory academic reading, discourse analysis, and research writing.", 7, None, False),
            ("grade_11", "natural_science", "ICT-G11-NS", "ICT", "computer", "#0284C7", "Information systems, data representation, and structured programming.", 8, None, False),
            ("grade_11", "natural_science", "CIV-G11-NS", "Civics", "gavel", "#4F46E5", "Governance, federalism, constitutionalism, and civic ethics.", 9, None, False),
            ("grade_11", "natural_science", "PE-G11-NS", "Physical Education", "fitness_center", "#0EA5E9", "Physical conditioning, athletics, and wellness.", 10, None, False),

            # Grade 11 - Social Science
            ("grade_11", "social_science", "GEOG-G11-SS", "Geography", "public", "#0891B2", "Map projection, topography of Ethiopia and the Horn, and climate dynamics.", 1, "GEOG-G11", False),
            ("grade_11", "social_science", "HIST-G11-SS", "History", "account_balance", "#78350F", "Early state formation, Ethiopian Aksumite/Zagwe eras, and world revolutions.", 2, None, False),
            ("grade_11", "social_science", "ECON-G11-SS", "Economics", "trending_up", "#B45309", "Microeconomic theory, demand & supply elasticity, consumer utility, costs.", 3, "ECON-G11", False),
            ("grade_11", "social_science", "GBUS-G11-SS", "General Business", "business_center", "#7C2D12", "Enterprise fundamentals, accounting intro, trade, and entrepreneurship.", 4, None, False),
            ("grade_11", "social_science", "MATH-G11-SS", "Mathematics", "functions", "#1D4ED8", "Relations, linear programming, matrices, and applied statistics.", 5, None, False),
            ("grade_11", "social_science", "ENG-G11-SS", "English", "translate", "#EA580C", "Preparatory academic reading, discourse analysis, and essay writing.", 6, None, False),
            ("grade_11", "social_science", "ICT-G11-SS", "ICT", "computer", "#0284C7", "Spreadsheets, information management, and digital communication.", 7, None, False),
            ("grade_11", "social_science", "CIV-G11-SS", "Civics", "gavel", "#4F46E5", "Governance, federalism, human rights, and civic ethics.", 8, None, False),
            ("grade_11", "social_science", "PE-G11-SS", "Physical Education", "fitness_center", "#0EA5E9", "Physical fitness, team sports, and wellness.", 9, None, False),

            # Grade 12 - Natural Science
            ("grade_12", "natural_science", "BIOL-G12-NS", "Biology", "fingerprint", "#14532D", "Cellular respiration, photosynthesis, molecular genetics, and evolution.", 1, "BIOL-G12-NAT", False),
            ("grade_12", "natural_science", "CHEM-G12-NS", "Chemistry", "science", "#065F46", "Solutions, acid-base equilibria, electrochemistry, polymers, and EUEE prep.", 2, None, False),
            ("grade_12", "natural_science", "PHYS-G12-NS", "Physics", "electric_bolt", "#581C87", "Electromagnetism, induction, AC circuits, optics, and quantum physics.", 3, "PHYS-G12-NAT", False),
            ("grade_12", "natural_science", "TD-G12-NS", "Technical Drawing", "architecture", "#0369A1", "Sectional views, auxiliary projections, and assembly drafting.", 4, None, False),
            ("grade_12", "natural_science", "AGRI-G12-NS", "Agriculture", "eco", "#15803D", "Crop protection, livestock nutrition, agroforestry, and agricultural agribusiness.", 5, None, False),
            ("grade_12", "natural_science", "MATH-G12-NS", "Mathematics", "calculate", "#1E3A8A", "Sequences, limits, continuity, differential & integral calculus, EUEE prep.", 6, "MATH-G12-NAT", False),
            ("grade_12", "natural_science", "ENG-G12-NS", "English", "translate", "#C2410C", "University-readiness reading comprehension, grammar, and EUEE prep.", 7, None, False),
            ("grade_12", "natural_science", "ICT-G12-NS", "ICT", "computer", "#0369A1", "Relational databases, web programming, and computer networks.", 8, None, False),
            ("grade_12", "natural_science", "CIV-G12-NS", "Civics", "gavel", "#4338CA", "Constitutionalism, justice, public policy, and ethical leadership.", 9, None, False),
            ("grade_12", "natural_science", "PE-G12-NS", "Physical Education", "fitness_center", "#0EA5E9", "Strength conditioning, sports biomechanics basics, and wellness.", 10, None, False),

            # Grade 12 - Social Science
            ("grade_12", "social_science", "GEOG-G12-SS", "Geography", "public", "#0E7490", "Cartography, geospatial analysis, natural resources, and development planning.", 1, None, False),
            ("grade_12", "social_science", "HIST-G12-SS", "History", "account_balance", "#78350F", "Modern Ethiopian history, Adwa, WWI/WWII, African liberation, EUEE prep.", 2, "HIST-G12", False),
            ("grade_12", "social_science", "ECON-G12-SS", "Economics", "trending_up", "#92400E", "Macroeconomics, national income, fiscal/monetary policy, Ethiopian economy.", 3, None, False),
            ("grade_12", "social_science", "GBUS-G12-SS", "General Business", "business_center", "#7C2D12", "Business finance, marketing principles, international trade, and management.", 4, None, False),
            ("grade_12", "social_science", "MATH-G12-SS", "Mathematics", "calculate", "#1E3A8A", "Probability, calculus essentials, linear programming, and financial math.", 5, None, False),
            ("grade_12", "social_science", "ENG-G12-SS", "English", "translate", "#C2410C", "University-readiness reading comprehension, grammar, and EUEE prep.", 6, None, False),
            ("grade_12", "social_science", "ICT-G12-SS", "ICT", "computer", "#0369A1", "Databases, business computing tools, and network security.", 7, None, False),
            ("grade_12", "social_science", "CIV-G12-SS", "Civics", "gavel", "#4338CA", "Constitutionalism, justice, public policy, and national development.", 8, None, False),
            ("grade_12", "social_science", "PE-G12-SS", "Physical Education", "fitness_center", "#0EA5E9", "Physical fitness, leadership in recreation, and wellness.", 9, None, False),
        ]

        for g_slug, st_slug, code, name, icon, color, desc, order, leg_code, is_opt in prep_subjects:
            grade_obj = grades[g_slug]
            stream_obj = streams[st_slug]
            subj = (
                db.query(Subject)
                .filter(
                    Subject.grade_id == grade_obj.id,
                    Subject.stream_id == stream_obj.id,
                    (Subject.code == code) | (Subject.name == name),
                )
                .first()
            )
            if not subj:
                # Re-map any earlier IT-G11-NS -> ICT-G11-NS etc. cleanly if present
                legacy_alias_name = "Information Technology" if name == "ICT" else ("Citizenship Education" if name == "Civics" else ("Health & Physical Education" if name == "Physical Education" else None))
                existing_alias = (
                    db.query(Subject)
                    .filter(
                        Subject.grade_id == grade_obj.id,
                        Subject.stream_id == stream_obj.id,
                        Subject.name == legacy_alias_name,
                    )
                    .first()
                    if legacy_alias_name
                    else None
                )
                if existing_alias:
                    existing_alias.name = name
                    existing_alias.code = code
                    existing_alias.display_order = order
                    subj = existing_alias
                else:
                    subj = Subject(
                        education_level_id=prep_lvl.id,
                        grade_id=grade_obj.id,
                        stream_id=stream_obj.id,
                        legacy_curriculum_subject_id=legacy_by_code.get(leg_code) if leg_code else None,
                        code=code,
                        name=name,
                        description=desc,
                        curriculum_edition="2023 MoE Edition",
                        is_optional=is_opt,
                        is_available=True,
                        icon=icon,
                        color_hex=color,
                        display_order=order,
                        is_official=True,
                    )
                    db.add(subj)
                    db.flush()
            subjects_by_grade_name.setdefault((grade_obj.name.lower(), name.lower()), []).append(subj)

        # 6. Configurable University / College Structure
        aau = db.query(Institution).filter(Institution.code == "AAU").first()
        if not aau:
            aau = Institution(
                name="Addis Ababa University",
                code="AAU",
                institution_type="Public Research University",
                city="Addis Ababa",
                country="Ethiopia",
                website="https://www.aau.edu.et",
                is_verified=True,
            )
            db.add(aau)
            db.flush()

        astu = db.query(Institution).filter(Institution.code == "ASTU").first()
        if not astu:
            astu = Institution(
                name="Adama Science and Technology University",
                code="ASTU",
                institution_type="Science & Technology University",
                city="Adama",
                country="Ethiopia",
                website="https://www.astu.edu.et",
                is_verified=True,
            )
            db.add(astu)
            db.flush()

        tvet_inst = db.query(Institution).filter(Institution.code == "FTC-TVET").first()
        if not tvet_inst:
            tvet_inst = Institution(
                name="Federal Technical & Vocational Education and Training Institute",
                code="FTC-TVET",
                institution_type="College / TVET Institute",
                city="Addis Ababa",
                country="Ethiopia",
                is_verified=True,
            )
            db.add(tvet_inst)
            db.flush()

        inst_by_id = {inst.id: inst for inst in db.query(Institution).all()}

        # Sync existing UniversityProgram + UniversityCourse into normalized Faculty / Department / Year / Semester / Course
        for prog in db.query(UniversityProgram).all():
            inst = inst_by_id.get(prog.institution_id) or aau
            faculty = (
                db.query(Faculty)
                .filter(Faculty.institution_id == inst.id, Faculty.name == prog.faculty_or_college)
                .first()
            )
            if not faculty:
                faculty = Faculty(
                    institution_id=inst.id,
                    name=prog.faculty_or_college,
                    code=prog.faculty_or_college[:8].upper().replace(" ", ""),
                    description=f"Academic faculty at {inst.name}",
                )
                db.add(faculty)
                db.flush()

            prog_type = "Postgraduate" if prog.degree_type.upper().startswith("M") or prog.degree_type.upper() == "PHD" else "Undergraduate"
            dept = (
                db.query(Department)
                .filter(
                    Department.faculty_id == faculty.id,
                    Department.program_type == prog_type,
                    Department.name == prog.department,
                )
                .first()
            )
            if not dept:
                dept = Department(
                    institution_id=inst.id,
                    faculty_id=faculty.id,
                    program_type=prog_type,
                    name=prog.department,
                    code=prog.department[:6].upper().replace(" ", ""),
                    degree_awarded=prog.degree_type,
                    duration_years=max(prog.duration_years or 4, 5),
                    description=prog.description,
                    legacy_program_id=prog.id,
                )
                db.add(dept)
                db.flush()

            year_sem_map = _ensure_year_semesters(db, dept, dept.duration_years)
            for uc in db.query(UniversityCourse).filter(UniversityCourse.program_id == prog.id).all():
                pair = year_sem_map.get((uc.year_level, uc.semester))
                if not pair:
                    pair = _ensure_year_semesters(db, dept, max(uc.year_level, dept.duration_years)).get((uc.year_level, uc.semester))
                if not pair:
                    continue
                yr_obj, sem_obj = pair
                existing_course = (
                    db.query(Course)
                    .filter(Course.semester_id == sem_obj.id, Course.code == uc.course_code)
                    .first()
                )
                if not existing_course:
                    db.add(
                        Course(
                            department_id=dept.id,
                            academic_year_id=yr_obj.id,
                            semester_id=sem_obj.id,
                            legacy_university_course_id=uc.id,
                            code=uc.course_code,
                            title=uc.course_title,
                            credit_hours=float(uc.credit_hours or 3.0),
                            description=uc.course_description,
                            prerequisites=uc.prerequisites,
                            is_common_course=bool(uc.is_common_course),
                        )
                    )
                    db.flush()

        # Ensure ASTU & FTC-TVET also have configurable Faculties / Departments (Undergraduate, Postgraduate, Diploma / TVET)
        extra_university_specs = [
            (
                astu,
                "School of Electrical Engineering and Computing",
                "SOEEC",
                "Undergraduate",
                "Software Engineering",
                "SE",
                "BSc",
                5,
                [(1, 1, "SEng1011", "Computing & Programming Fundamentals", 3.0), (2, 1, "SEng2011", "Software Requirements Engineering", 3.0)],
            ),
            (
                aau,
                "College of Natural and Computational Sciences",
                "CNCS",
                "Postgraduate",
                "Artificial Intelligence & Data Science",
                "AIDS",
                "MSc",
                2,
                [(1, 1, "AI701", "Advanced Machine Learning (Sample Catalog Entry)", 4.0)],
            ),
            (
                tvet_inst,
                "Information & Communication Technology Faculty",
                "ICT-TVET",
                "Diploma / TVET",
                "Database & Network Administration",
                "DNA-TVET",
                "Level I–IV Diploma",
                3,
                [(1, 1, "ICT101", "Hardware Maintenance & Network Fundamentals", 3.0)],
            ),
        ]
        for inst, fac_name, fac_code, p_type, dept_name, dept_code, deg, dur, course_tuples in extra_university_specs:
            fac = db.query(Faculty).filter(Faculty.institution_id == inst.id, Faculty.name == fac_name).first()
            if not fac:
                fac = Faculty(institution_id=inst.id, name=fac_name, code=fac_code)
                db.add(fac)
                db.flush()
            dept = (
                db.query(Department)
                .filter(Department.faculty_id == fac.id, Department.program_type == p_type, Department.name == dept_name)
                .first()
            )
            if not dept:
                dept = Department(
                    institution_id=inst.id,
                    faculty_id=fac.id,
                    program_type=p_type,
                    name=dept_name,
                    code=dept_code,
                    degree_awarded=deg,
                    duration_years=dur,
                    description=f"Configurable {p_type} department structure for {dept_name}.",
                )
                db.add(dept)
                db.flush()
            ymap = _ensure_year_semesters(db, dept, dur)
            for y_num, s_num, c_code, c_title, c_cr in course_tuples:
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

        # 7. Sync ONLY verified YouTube Video Lessons already stored in `videos` table
        # (NEVER fabricate textbook PDFs or placeholder links!)
        video_cat = categories["video_link"]
        existing_video_pairs = {
            (row[0], row[1])
            for row in db.query(Resource.external_url, Resource.subject_id)
            .filter(Resource.resource_kind == "video", Resource.external_url.isnot(None))
            .all()
        }
        verified_videos = db.query(Video).filter(Video.is_verified == True).all()
        for vid in verified_videos:
            if not vid.youtube_url:
                continue
            g_key = (vid.grade_level or "Grade 9").strip().lower()
            s_key = (vid.subject or "").strip().lower()
            matched_subjects = subjects_by_grade_name.get((g_key, s_key), [])
            for target_subj in matched_subjects:
                if (vid.youtube_url, target_subj.id) in existing_video_pairs:
                    continue
                db.add(
                    Resource(
                        title=vid.title,
                        author=vid.channel_title or "Ethiopian Educational Video",
                        language="en/am",
                        source="Verified YouTube Curriculum Lesson",
                        description=vid.description,
                        category_id=video_cat.id,
                        education_level_id=target_subj.education_level_id,
                        grade_id=target_subj.grade_id,
                        stream_id=target_subj.stream_id,
                        subject_id=target_subj.id,
                        resource_kind="video",
                        external_url=vid.youtube_url,
                        pages_count=1,
                        is_download_permitted=False,
                        is_published=True,
                        is_authorized=True,
                        is_sample=False,
                        verification_status="Verified Video",
                    )
                )
                existing_video_pairs.add((vid.youtube_url, target_subj.id))

        db.commit()
        from app.services.library_source_seed import seed_library_sources

        seed_library_sources(db)
    except Exception as exc:
        db.rollback()
        logger.warning("Hierarchical library seeding notice: %s", exc)
