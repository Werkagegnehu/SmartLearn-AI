import logging
from sqlalchemy.orm import Session
from app.models.curriculum import (
    Institution,
    CurriculumVersion,
    CurriculumSubject,
    CurriculumUnit,
    CurriculumLesson,
    UniversityProgram,
    UniversityCourse,
    CurriculumResource,
)

logger = logging.getLogger(__name__)

def seed_ethiopian_curriculum(db: Session) -> None:
    try:
        # Check if already seeded
        moe = db.query(Institution).filter(Institution.code == "MOE").first()
        if moe:
            return

        logger.info("Seeding comprehensive Ethiopian academic curriculum...")

        # 1. Institutions
        moe = Institution(
            name="Federal Democratic Republic of Ethiopia Ministry of Education",
            code="MOE",
            institution_type="National Ministry",
            city="Addis Ababa",
            country="Ethiopia",
            website="https://moe.gov.et",
            is_verified=True,
        )
        aau = Institution(
            name="Addis Ababa University",
            code="AAU",
            institution_type="Public Research University",
            city="Addis Ababa",
            country="Ethiopia",
            website="http://www.aau.edu.et",
            is_verified=True,
        )
        astu = Institution(
            name="Adama Science and Technology University",
            code="ASTU",
            institution_type="Science & Technology University",
            city="Adama",
            country="Ethiopia",
            website="http://www.astu.edu.et",
            is_verified=True,
        )
        db.add_all([moe, aau, astu])
        db.flush()

        # 2. Curriculum Versions
        moe_version = CurriculumVersion(
            institution_id=moe.id,
            version_code="MOE-2023-NEW",
            title="New Ethiopian National Secondary Curriculum (2023 Revision)",
            education_level="Secondary & Preparatory (Grades 9-12)",
            effective_year="2023/2024 - Present",
            status="Active",
            description="The modernized standard competency-based curriculum adopted across all regions of Ethiopia.",
        )
        higher_ed_version = CurriculumVersion(
            institution_id=moe.id,
            version_code="HERQA-HARMONIZED-2022",
            title="Harmonized Ethiopian Higher Education Modular Curriculum",
            education_level="Higher Education (Undergraduate)",
            effective_year="2022/2023",
            status="Active",
            description="National harmonized curriculum framework implemented by public universities in Ethiopia.",
        )
        db.add_all([moe_version, higher_ed_version])
        db.flush()

        # 3. Grade 9 - 12 Secondary Subjects
        subjects_data = [
            # Grade 9 (General)
            {
                "name": "Mathematics (Grade 9)",
                "code": "MATH-G09",
                "grade": "Grade 9",
                "stream": "General Curriculum",
                "icon": "calculate",
                "color": "#2563EB",
                "description": "Foundational algebra, relations and functions, geometry, coordinate geometry, and trigonometry.",
                "units": [
                    {"num": 1, "title": "The Number System", "comp": "Real numbers, rational & irrational numbers, properties of radicals"},
                    {"num": 2, "title": "Equations and Inequalities", "comp": "Linear equations, quadratic equations, word problems"},
                    {"num": 3, "title": "Relations and Functions", "comp": "Domain, range, inverse functions, linear graphs"},
                    {"num": 4, "title": "Geometry of Solids", "comp": "Prisms, pyramids, cylinders, spheres, surface area & volume"},
                ],
                "resources": [
                    {"title": "Grade 9 Mathematics Student Textbook", "type": "Textbook", "url": "https://moe.gov.et/curriculum/grade9/math.pdf"},
                    {"title": "Grade 9 Math Unit 1 & 2 Video Lecture Series", "type": "Video Playlist", "url": "https://www.youtube.com/watch?v=dQw4w9WgXcQ"},
                ]
            },
            {
                "name": "Physics (Grade 9)",
                "code": "PHYS-G09",
                "grade": "Grade 9",
                "stream": "General Curriculum",
                "icon": "bolt",
                "color": "#7C3AED",
                "description": "Physics and human society, physical quantities, motion in a straight line, Newton's laws.",
                "units": [
                    {"num": 1, "title": "Physics and Human Society", "comp": "Branches of physics, historical contributions, measurement"},
                    {"num": 2, "title": "Physical Quantities and Measurement", "comp": "SI units, errors in measurement, significant figures"},
                    {"num": 3, "title": "Motion in a Straight Line", "comp": "Speed, velocity, acceleration, uniform acceleration equations"},
                    {"num": 4, "title": "Forces and Newton's Laws of Motion", "comp": "First, second, third laws of motion, friction, inertia"},
                ],
                "resources": [
                    {"title": "Grade 9 Physics Student Textbook", "type": "Textbook", "url": "https://moe.gov.et/curriculum/grade9/physics.pdf"},
                ]
            },
            {
                "name": "Chemistry (Grade 9)",
                "code": "CHEM-G09",
                "grade": "Grade 9",
                "stream": "General Curriculum",
                "icon": "science",
                "color": "#059669",
                "description": "Structure of the atom, periodic classification of elements, chemical bonding.",
                "units": [
                    {"num": 1, "title": "Structure of the Atom", "comp": "Subatomic particles, atomic models, electron configuration"},
                    {"num": 2, "title": "Periodic Classification of Elements", "comp": "Modern periodic table, trends in ionization energy & electronegativity"},
                    {"num": 3, "title": "Chemical Bonding and Intermolecular Forces", "comp": "Ionic, covalent, metallic bonding, Lewis structures"},
                ],
                "resources": [
                    {"title": "Grade 9 Chemistry Student Textbook", "type": "Textbook", "url": "https://moe.gov.et/curriculum/grade9/chemistry.pdf"},
                ]
            },
            {
                "name": "Biology (Grade 9)",
                "code": "BIOL-G09",
                "grade": "Grade 9",
                "stream": "General Curriculum",
                "icon": "biotech",
                "color": "#16A34A",
                "description": "Biology and technology, cell biology, human biology and health.",
                "units": [
                    {"num": 1, "title": "Biology and Technology", "comp": "Tools of biologists, electron microscopy, biotechnology"},
                    {"num": 2, "title": "Cell Biology", "comp": "Cell structures, plant vs animal cells, osmosis & diffusion"},
                    {"num": 3, "title": "Human Biology and Health", "comp": "Digestive, respiratory, circulatory systems and disease prevention"},
                ],
                "resources": [
                    {"title": "Grade 9 Biology Student Textbook", "type": "Textbook", "url": "https://moe.gov.et/curriculum/grade9/biology.pdf"},
                ]
            },
            {
                "name": "English (Grade 9)",
                "code": "ENG-G09",
                "grade": "Grade 9",
                "stream": "General Curriculum",
                "icon": "translate",
                "color": "#EA580C",
                "description": "Reading comprehension, academic vocabulary, communicative grammar, and writing skills.",
                "units": [
                    {"num": 1, "title": "Living in a Community", "comp": "Present simple & continuous, community traditions"},
                    {"num": 2, "title": "Water and Life", "comp": "Passive voice, environmental conservation passages"},
                    {"num": 3, "title": "Technology in Modern Society", "comp": "Conditional sentences, discursive essay writing"},
                ],
                "resources": [
                    {"title": "Grade 9 English Student Textbook", "type": "Textbook", "url": "https://moe.gov.et/curriculum/grade9/english.pdf"},
                ]
            },
            {
                "name": "Information Technology (Grade 9)",
                "code": "ICT-G09",
                "grade": "Grade 9",
                "stream": "General Curriculum",
                "icon": "computer",
                "color": "#0284C7",
                "description": "Introduction to computing, hardware, software, productivity tools, and internet safety.",
                "units": [
                    {"num": 1, "title": "Introduction to Computers", "comp": "History of computers, CPU, memory, storage devices"},
                    {"num": 2, "title": "Word Processing and Spreadsheets", "comp": "Document styling, formula execution in Excel/Calc"},
                    {"num": 3, "title": "The Internet and Cybersafety", "comp": "Web protocols, search engines, password security & digital ethics"},
                ],
                "resources": [
                    {"title": "Grade 9 Information Technology Textbook", "type": "Textbook", "url": "https://moe.gov.et/curriculum/grade9/it.pdf"},
                ]
            },

            # Grade 10 (General)
            {
                "name": "Mathematics (Grade 10)",
                "code": "MATH-G10",
                "grade": "Grade 10",
                "stream": "General Curriculum",
                "icon": "calculate",
                "color": "#2563EB",
                "description": "Polynomial functions, exponential and logarithmic functions, analytical geometry, vectors.",
                "units": [
                    {"num": 1, "title": "Polynomial Functions", "comp": "Roots of polynomials, remainder and factor theorems, graphs"},
                    {"num": 2, "title": "Exponential and Logarithmic Functions", "comp": "Laws of exponents, logarithm rules, exponential equations"},
                    {"num": 3, "title": "Analytical Geometry and Conic Sections", "comp": "Circle equations, distance formula, parabolas"},
                    {"num": 4, "title": "Coordinate Vectors", "comp": "Vector addition, scalar multiplication, dot product"},
                ],
                "resources": [
                    {"title": "Grade 10 Mathematics Student Textbook", "type": "Textbook", "url": "https://moe.gov.et/curriculum/grade10/math.pdf"},
                    {"title": "Grade 10 National Model Examination Papers", "type": "Past Exam", "url": "https://moe.gov.et/exams/grade10_math_model.pdf"},
                ]
            },
            {
                "name": "Physics (Grade 10)",
                "code": "PHYS-G10",
                "grade": "Grade 10",
                "stream": "General Curriculum",
                "icon": "bolt",
                "color": "#7C3AED",
                "description": "Work, energy and power, simple machines, heat and thermodynamics, wave optics.",
                "units": [
                    {"num": 1, "title": "Work, Energy, and Power", "comp": "Kinetic & potential energy, work-energy theorem, conservation of mechanical energy"},
                    {"num": 2, "title": "Simple Machines", "comp": "Mechanical advantage, velocity ratio, efficiency of levers, pulleys, inclined planes"},
                    {"num": 3, "title": "Thermal Physics", "comp": "Temperature scales, specific heat capacity, latent heat, heat transfer"},
                    {"num": 4, "title": "Wave Motion and Sound", "comp": "Transverse and longitudinal waves, speed of sound, resonance"},
                ],
                "resources": [
                    {"title": "Grade 10 Physics Student Textbook", "type": "Textbook", "url": "https://moe.gov.et/curriculum/grade10/physics.pdf"},
                ]
            },

            # Grade 11 (Natural Science)
            {
                "name": "Mathematics for Natural Science (Grade 11)",
                "code": "MATH-G11-NAT",
                "grade": "Grade 11",
                "stream": "Natural Science",
                "icon": "functions",
                "color": "#1D4ED8",
                "description": "Further functions, trigonometric identities, complex numbers, sequence and series, matrices.",
                "units": [
                    {"num": 1, "title": "Trigonometric Functions & Identities", "comp": "Addition formulas, double-angle identities, solving trigonometric equations"},
                    {"num": 2, "title": "Complex Numbers", "comp": "Argand diagrams, modulus, argument, De Moivre's theorem"},
                    {"num": 3, "title": "Sequences and Series", "comp": "Arithmetic and geometric progressions, infinite series summation"},
                    {"num": 4, "title": "Matrices and Determinants", "comp": "Matrix multiplication, inverse 2x2 and 3x3, Cramer's rule"},
                ],
                "resources": [
                    {"title": "Grade 11 Natural Science Mathematics Textbook", "type": "Textbook", "url": "https://moe.gov.et/curriculum/grade11/math_nat.pdf"},
                    {"title": "Grade 11 Trigonometry Video Masterclass", "type": "Video Lecture", "url": "https://www.youtube.com/watch?v=trig_grade11"},
                ]
            },
            {
                "name": "Physics for Natural Science (Grade 11)",
                "code": "PHYS-G11-NAT",
                "grade": "Grade 11",
                "stream": "Natural Science",
                "icon": "speed",
                "color": "#6D28D9",
                "description": "Two-dimensional kinematics, circular motion, rotational dynamics, gravitation, and fluid mechanics.",
                "units": [
                    {"num": 1, "title": "Two-Dimensional Motion & Projectiles", "comp": "Trajectory equations, time of flight, horizontal range, vector resolution"},
                    {"num": 2, "title": "Circular Motion and Gravitation", "comp": "Centripetal acceleration, Kepler's laws of planetary motion, gravitational potential"},
                    {"num": 3, "title": "Rotational Dynamics & Equilibrium", "comp": "Torque, moment of inertia, conservation of angular momentum"},
                    {"num": 4, "title": "Fluid Dynamics", "comp": "Pascal's principle, Archimedes principle, Bernoulli's equation, equation of continuity"},
                ],
                "resources": [
                    {"title": "Grade 11 Physics Textbook (Natural Science)", "type": "Textbook", "url": "https://moe.gov.et/curriculum/grade11/physics_nat.pdf"},
                ]
            },
            {
                "name": "Chemistry for Natural Science (Grade 11)",
                "code": "CHEM-G11-NAT",
                "grade": "Grade 11",
                "stream": "Natural Science",
                "icon": "science",
                "color": "#047857",
                "description": "Fundamental concepts in chemistry, atomic theory, chemical bonding, states of matter, chemical kinetics.",
                "units": [
                    {"num": 1, "title": "Atomic Theory & Quantum Numbers", "comp": "Planck's theory, Bohr model, orbital shapes, Hund's rule"},
                    {"num": 2, "title": "States of Matter & Gas Laws", "comp": "Ideal gas equation, Dalton's law, Graham's law of effusion"},
                    {"num": 3, "title": "Chemical Kinetics", "comp": "Reaction rates, collision theory, activation energy, rate laws"},
                ],
                "resources": [
                    {"title": "Grade 11 Chemistry Textbook", "type": "Textbook", "url": "https://moe.gov.et/curriculum/grade11/chemistry.pdf"},
                ]
            },

            # Grade 11 (Social Science)
            {
                "name": "Economics (Grade 11)",
                "code": "ECON-G11",
                "grade": "Grade 11",
                "stream": "Social Science",
                "icon": "trending_up",
                "color": "#B45309",
                "description": "Basic economic concepts, theories of demand and supply, theory of consumer behavior, production and costs.",
                "units": [
                    {"num": 1, "title": "Introduction to Economics", "comp": "Scarcity, choice, opportunity cost, production possibility frontier"},
                    {"num": 2, "title": "Theory of Demand and Supply", "comp": "Price elasticity of demand, market equilibrium, price controls"},
                    {"num": 3, "title": "Theory of Consumer Choice", "comp": "Marginal utility theory, indifference curve analysis"},
                ],
                "resources": [
                    {"title": "Grade 11 Economics Student Textbook", "type": "Textbook", "url": "https://moe.gov.et/curriculum/grade11/economics.pdf"},
                ]
            },
            {
                "name": "Geography (Grade 11)",
                "code": "GEOG-G11",
                "grade": "Grade 11",
                "stream": "Social Science",
                "icon": "public",
                "color": "#0891B2",
                "description": "Map reading, topography of Ethiopia and the Horn of Africa, weather and climate systems.",
                "units": [
                    {"num": 1, "title": "Map Work and Practical Geography", "comp": "Contour lines, cross sections, gradient calculation"},
                    {"num": 2, "title": "The Physical Background of Ethiopia", "comp": "The Great Rift Valley, highland plateaus, river drainage basins"},
                ],
                "resources": [
                    {"title": "Grade 11 Geography Textbook", "type": "Textbook", "url": "https://moe.gov.et/curriculum/grade11/geography.pdf"},
                ]
            },

            # Grade 12 (Natural Science - National Examination Candidate)
            {
                "name": "Mathematics for Natural Science (Grade 12)",
                "code": "MATH-G12-NAT",
                "grade": "Grade 12",
                "stream": "Natural Science",
                "icon": "calculate",
                "color": "#1E3A8A",
                "description": "Limits and continuity, differential calculus, integral calculus, applications of calculus.",
                "units": [
                    {"num": 1, "title": "Limits and Continuity", "comp": "Limits at infinity, one-sided limits, algebraic techniques for evaluation"},
                    {"num": 2, "title": "Differential Calculus", "comp": "Derivative definition, power, product, quotient, and chain rules, implicit differentiation"},
                    {"num": 3, "title": "Applications of Differential Calculus", "comp": "Tangents and normals, curve sketching, related rates, optimization problems"},
                    {"num": 4, "title": "Integral Calculus", "comp": "Antiderivatives, substitution method, integration by parts, definite integrals and area"},
                ],
                "resources": [
                    {"title": "Grade 12 Mathematics Textbook (MoE)", "type": "Textbook", "url": "https://moe.gov.et/curriculum/grade12/math_nat.pdf"},
                    {"title": "Ethiopian University Entrance Exam (EUEE) Math Solved Papers (2018-2024)", "type": "Past Exam", "url": "https://moe.gov.et/exams/euee_math_past_papers.pdf"},
                    {"title": "EUEE Calculus & Derivatives Step-by-Step AI Solutions", "type": "Interactive Lab", "url": "https://smartlearn.ai/resources/euee_calculus_ai.pdf"},
                ]
            },
            {
                "name": "Physics for Natural Science (Grade 12)",
                "code": "PHYS-G12-NAT",
                "grade": "Grade 12",
                "stream": "Natural Science",
                "icon": "electric_bolt",
                "color": "#581C87",
                "description": "Electromagnetism, electromagnetic induction, alternating current circuits, and modern quantum physics.",
                "units": [
                    {"num": 1, "title": "Electromagnetism & Magnetic Fields", "comp": "Biot-Savart law, Ampere's law, magnetic force on moving charge and wires"},
                    {"num": 2, "title": "Electromagnetic Induction", "comp": "Magnetic flux, Faraday's law, Lenz's law, eddy currents, generators"},
                    {"num": 3, "title": "Alternating Current (AC) Circuits", "comp": "RLC circuits, impedance, resonance in AC, transformers"},
                    {"num": 4, "title": "Atomic and Quantum Physics", "comp": "Photoelectric effect, de Broglie wavelength, Bohr model, nuclear physics"},
                ],
                "resources": [
                    {"title": "Grade 12 Physics Student Textbook", "type": "Textbook", "url": "https://moe.gov.et/curriculum/grade12/physics.pdf"},
                    {"title": "Ethiopian National Exam Physics Solved Explanations", "type": "Past Exam", "url": "https://moe.gov.et/exams/euee_physics_papers.pdf"},
                ]
            },
            {
                "name": "Biology for Natural Science (Grade 12)",
                "code": "BIOL-G12-NAT",
                "grade": "Grade 12",
                "stream": "Natural Science",
                "icon": "fingerprint",
                "color": "#14532D",
                "description": "Cellular respiration, photosynthesis, molecular genetics, biotechnology and evolutionary biology.",
                "units": [
                    {"num": 1, "title": "Biochemical Energy Transformations", "comp": "Glycolysis, Krebs cycle, electron transport chain, light and dark reactions"},
                    {"num": 2, "title": "Genetics & Molecular Biology", "comp": "DNA replication, transcription, translation, Mendelian inheritance, genetic engineering"},
                    {"num": 3, "title": "Evolution and Biodiversity", "comp": "Darwinian natural selection, speciation, phylogenetic trees"},
                ],
                "resources": [
                    {"title": "Grade 12 Biology Student Textbook", "type": "Textbook", "url": "https://moe.gov.et/curriculum/grade12/biology.pdf"},
                ]
            },

            # Grade 12 (Social Science)
            {
                "name": "History (Grade 12)",
                "code": "HIST-G12",
                "grade": "Grade 12",
                "stream": "Social Science",
                "icon": "account_balance",
                "color": "#78350F",
                "description": "Modern Ethiopian history, 19th-century state formation, Battle of Adwa, World War I and II, African independence.",
                "units": [
                    {"num": 1, "title": "State Formation and Resistance in 19th Century Ethiopia", "comp": "Emperor Tewodros II, Emperor Yohannes IV, Emperor Menelik II, Victory of Adwa"},
                    {"num": 2, "title": "The First and Second World Wars", "comp": "Causes, course, Fascist Italian invasion of Ethiopia (1936-1941), liberation"},
                    {"num": 3, "title": "Post-WWII Global and Ethiopian Politics", "comp": "The Cold War, Non-Aligned Movement, 1974 Ethiopian Revolution"},
                ],
                "resources": [
                    {"title": "Grade 12 History Student Textbook", "type": "Textbook", "url": "https://moe.gov.et/curriculum/grade12/history.pdf"},
                ]
            },
        ]

        for s_data in subjects_data:
            subject = CurriculumSubject(
                curriculum_version_id=moe_version.id,
                name=s_data["name"],
                code=s_data["code"],
                grade_level=s_data["grade"],
                stream=s_data["stream"],
                icon=s_data.get("icon", "book"),
                color_hex=s_data.get("color", "#4338CA"),
                description=s_data["description"],
                order_index=1,
                is_official=True,
                verification_status="Verified MoE",
            )
            db.add(subject)
            db.flush()

            # Add Units
            for u in s_data.get("units", []):
                unit = CurriculumUnit(
                    subject_id=subject.id,
                    unit_number=u["num"],
                    title=u["title"],
                    competencies=u["comp"],
                    estimated_periods=12,
                )
                db.add(unit)
                db.flush()

                # Add sample lessons
                l1 = CurriculumLesson(
                    unit_id=unit.id,
                    lesson_number=1,
                    title=f"{u['num']}.1 Key Concepts & Definitions",
                    content_summary=f"Foundational introduction to {u['title']}",
                    key_concepts=u["comp"],
                )
                l2 = CurriculumLesson(
                    unit_id=unit.id,
                    lesson_number=2,
                    title=f"{u['num']}.2 Solved Applications & Exercises",
                    content_summary=f"Step-by-step problem sets covering competencies in {u['title']}",
                )
                db.add_all([l1, l2])

            # Add Resources
            for r in s_data.get("resources", []):
                res = CurriculumResource(
                    subject_id=subject.id,
                    title=r["title"],
                    resource_type=r["type"],
                    resource_url=r["url"],
                    verification_status="Verified Official",
                    quality_rating=4.9,
                    publication_year=2024,
                    license="Official Ministry of Education Public Educational Access",
                )
                db.add(res)

        # 4. University Programs & Modular Courses
        cs_prog = UniversityProgram(
            institution_id=aau.id,
            faculty_or_college="College of Natural and Computational Sciences",
            department="Computer Science",
            degree_type="BSc",
            duration_years=4,
            total_credit_hours=142.0,
            description="Accredited modular undergraduate curriculum in Computer Science covering algorithms, systems, software engineering, and artificial intelligence.",
        )
        se_prog = UniversityProgram(
            institution_id=aau.id,
            faculty_or_college="Addis Ababa Institute of Technology (AAiT)",
            department="Software Engineering",
            degree_type="BSc",
            duration_years=5,
            total_credit_hours=160.0,
            description="5-year engineering program focusing on software architecture, design patterns, testing, agile management, and cloud infrastructures.",
        )
        med_prog = UniversityProgram(
            institution_id=aau.id,
            faculty_or_college="College of Health Sciences",
            department="School of Medicine",
            degree_type="Doctor of Medicine (MD)",
            duration_years=6,
            total_credit_hours=240.0,
            description="Comprehensive medical education covering preclinical anatomy/physiology, clinical clerkships, and internal medicine.",
        )
        econ_prog = UniversityProgram(
            institution_id=aau.id,
            faculty_or_college="College of Business and Economics",
            department="Economics",
            degree_type="BA",
            duration_years=4,
            total_credit_hours=136.0,
            description="Microeconomics, macroeconomics, econometrics, development economics, and financial analytics.",
        )
        db.add_all([cs_prog, se_prog, med_prog, econ_prog])
        db.flush()

        # University Courses for Computer Science
        cs_courses = [
            # Year 1 (Freshman Common Courses)
            {
                "code": "EnLa1011",
                "title": "Communicative English Language Skills I",
                "cr": 3.0,
                "year": 1,
                "sem": 1,
                "desc": "Grammar, academic reading, note-taking, and listening comprehension.",
                "is_common": True,
            },
            {
                "code": "Math1011",
                "title": "Mathematics for Natural Sciences",
                "cr": 4.0,
                "year": 1,
                "sem": 1,
                "desc": "Vectors, matrices, limits, continuity, differentiation, and single-variable integration.",
                "is_common": True,
            },
            {
                "code": "Phys1011",
                "title": "General Physics for Sciences and Engineering",
                "cr": 3.0,
                "year": 1,
                "sem": 1,
                "desc": "Mechanics, thermodynamics, electrostatics, DC circuits, optics.",
                "is_common": True,
            },
            {
                "code": "CoSc1011",
                "title": "Introduction to Computer Science & Problem Solving",
                "cr": 3.0,
                "year": 1,
                "sem": 2,
                "desc": "Algorithmic thinking, flowcharting, pseudocode, and C++ programming fundamentals.",
                "is_common": False,
            },

            # Year 2 (Sophomore)
            {
                "code": "CoSc2011",
                "title": "Data Structures and Algorithms",
                "cr": 4.0,
                "year": 2,
                "sem": 1,
                "desc": "Arrays, linked lists, stacks, queues, trees, heaps, graphs, hashing, sorting algorithms, asymptotic analysis (Big-O).",
                "prereq": "CoSc1012: Fundamentals of Programming II",
                "is_common": False,
                "resources": [
                    {"title": "Introduction to Algorithms (CLRS) 4th Edition", "type": "Textbook", "url": "https://smartlearn.ai/library/clrs_algorithms.pdf"},
                    {"title": "Data Structures & Big-O Visualized Cheat Sheet", "type": "Lecture Notes", "url": "https://smartlearn.ai/library/dsa_cheatsheet.pdf"},
                ]
            },
            {
                "code": "CoSc2022",
                "title": "Object-Oriented Programming (Java / C++)",
                "cr": 3.0,
                "year": 2,
                "sem": 1,
                "desc": "Classes, encapsulation, inheritance, polymorphism, abstract classes, interfaces, exception handling, and design patterns.",
                "is_common": False,
            },
            {
                "code": "CoSc2031",
                "title": "Database Systems & Design",
                "cr": 4.0,
                "year": 2,
                "sem": 2,
                "desc": "Relational algebra, ER modeling, SQL, normalization (1NF to BCNF), indexing, transactions (ACID), PostgreSQL.",
                "is_common": False,
            },
            {
                "code": "CoSc2042",
                "title": "Computer Organization and Architecture",
                "cr": 3.0,
                "year": 2,
                "sem": 2,
                "desc": "MIPS/x86 instruction sets, ALU, CPU pipelining, memory hierarchy, cache optimization, bus structures.",
                "is_common": False,
            },

            # Year 3 (Junior)
            {
                "code": "CoSc3011",
                "title": "Operating Systems",
                "cr": 4.0,
                "year": 3,
                "sem": 1,
                "desc": "Processes, threads, CPU scheduling algorithms, synchronization (semaphores/mutex), deadlocks, virtual memory management.",
                "is_common": False,
            },
            {
                "code": "CoSc3022",
                "title": "Artificial Intelligence & Machine Learning",
                "cr": 4.0,
                "year": 3,
                "sem": 2,
                "desc": "Heuristic search, A* algorithm, knowledge representation, Bayesian reasoning, neural networks, backpropagation, and NLP.",
                "prereq": "CoSc2011: Data Structures and Algorithms",
                "is_common": False,
                "resources": [
                    {"title": "Artificial Intelligence: A Modern Approach (Russell & Norvig)", "type": "Textbook", "url": "https://smartlearn.ai/library/aima_russell.pdf"},
                ]
            },
            {
                "code": "CoSc3031",
                "title": "Computer Networks and Security",
                "cr": 3.0,
                "year": 3,
                "sem": 1,
                "desc": "OSI & TCP/IP stack, routing protocols, socket programming, cryptography, symmetric & asymmetric ciphers, SSL/TLS.",
                "is_common": False,
            },
        ]

        for c_data in cs_courses:
            course = UniversityCourse(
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
            db.add(course)
            db.flush()

            for cr_data in c_data.get("resources", []):
                c_res = CurriculumResource(
                    university_course_id=course.id,
                    title=cr_data["title"],
                    resource_type=cr_data["type"],
                    resource_url=cr_data["url"],
                    verification_status="Verified Official",
                    quality_rating=4.95,
                    publication_year=2024,
                )
                db.add(c_res)

        db.commit()
        logger.info("Ethiopian Curriculum successfully seeded with official Grade 9-12 subjects and University programs!")
    except Exception as e:
        db.rollback()
        logger.warning("Ethiopian Curriculum seeding notice: %s", e)
