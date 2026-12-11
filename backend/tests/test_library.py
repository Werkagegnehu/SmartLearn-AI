import io
from datetime import timedelta

import pytest
from docx import Document as DocxDocument
from fastapi.testclient import TestClient
from pptx import Presentation
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app.database.migrate_profile import ensure_profile_schema
from app.database.session import Base, get_db
from app.main import app
from app.models.user import User
from app.services.curriculum_seed import seed_ethiopian_curriculum
from app.services.library_app_seed import seed_educational_apps_catalog
from app.services.library_seed import seed_hierarchical_library
from app.services.security import create_access_token, get_password_hash

SQLALCHEMY_DATABASE_URL = "sqlite:///:memory:"

engine = create_engine(
    SQLALCHEMY_DATABASE_URL,
    connect_args={"check_same_thread": False},
    poolclass=StaticPool,
)
TestingSessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)
Base.metadata.create_all(bind=engine)
ensure_profile_schema(engine)


def _build_valid_two_page_pdf_bytes(title_text: str = "Grade 11 Physics Test") -> bytes:
    objects = [
        b"1 0 obj << /Type /Catalog /Pages 2 0 R >> endobj\n",
        b"2 0 obj << /Type /Pages /Kids [3 0 R 4 0 R] /Count 2 >> endobj\n",
        b"3 0 obj << /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Contents 5 0 R /Resources << /Font << /F1 7 0 R >> >> >> endobj\n",
        b"4 0 obj << /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Contents 6 0 R /Resources << /Font << /F1 7 0 R >> >> >> endobj\n",
        (f"5 0 obj << /Length {len(title_text) + 33} >> stream\nBT /F1 18 Tf 72 720 Td ({title_text}) Tj ET\nendstream endobj\n").encode("latin1"),
        b"6 0 obj << /Length 49 >> stream\nBT /F1 18 Tf 72 720 Td (Newton Second Law Page 2) Tj ET\nendstream endobj\n",
        b"7 0 obj << /Type /Font /Subtype /Type1 /BaseFont /Helvetica >> endobj\n",
    ]
    out = bytearray(b"%PDF-1.4\n")
    offsets = []
    for obj in objects:
        offsets.append(len(out))
        out.extend(obj)
    xref_pos = len(out)
    out.extend(f"xref\n0 {len(objects) + 1}\n0000000000 65535 f \n".encode("latin1"))
    for off in offsets:
        out.extend(f"{off:010d} 00000 n \n".encode("latin1"))
    out.extend(
        f"trailer << /Size {len(objects) + 1} /Root 1 0 R >>\nstartxref\n{xref_pos}\n%%EOF\n".encode("latin1")
    )
    return bytes(out)


def _build_valid_docx_bytes(text: str = "Grade 9 Mathematics Unit 1 Equations") -> bytes:
    doc = DocxDocument()
    doc.add_heading(text, level=1)
    doc.add_paragraph("Linear and quadratic equation solved examples.")
    buf = io.BytesIO()
    doc.save(buf)
    return buf.getvalue()


def _build_valid_pptx_bytes(title: str = "COSC1011 Algorithms Lecture Slides") -> bytes:
    prs = Presentation()
    slide_layout = prs.slide_layouts[1]
    slide = prs.slides.add_slide(slide_layout)
    slide.shapes.title.text = title
    slide.placeholders[1].text = "Flowcharts, pseudocode, and Big-O complexity overview."
    buf = io.BytesIO()
    prs.save(buf)
    return buf.getvalue()


def _override_get_db():
    db = TestingSessionLocal()
    try:
        yield db
    finally:
        db.close()


@pytest.fixture()
def ctx():
    prev = app.dependency_overrides.copy()
    app.dependency_overrides[get_db] = _override_get_db

    Base.metadata.drop_all(bind=engine)
    Base.metadata.create_all(bind=engine)
    db = TestingSessionLocal()
    seed_ethiopian_curriculum(db)
    seed_hierarchical_library(db)
    seed_educational_apps_catalog(db)

    student = User(
        email="lib_student@smartlearn.ai",
        full_name="Dawit Student",
        role="student",
        hashed_password=get_password_hash("StrongPass123!"),
        is_active=True,
        is_verified=True,
    )
    teacher = User(
        email="lib_teacher@smartlearn.ai",
        full_name="Hanna Teacher",
        role="teacher",
        hashed_password=get_password_hash("StrongPass123!"),
        is_active=True,
        is_verified=True,
    )
    admin = User(
        email="lib_admin@smartlearn.ai",
        full_name="System Admin",
        role="admin",
        hashed_password=get_password_hash("StrongPass123!"),
        is_active=True,
        is_verified=True,
    )
    db.add_all([student, teacher, admin])
    db.commit()
    db.refresh(student)
    db.refresh(teacher)
    db.refresh(admin)

    def _hdr(u: User):
        tok = create_access_token(
            subject=u.id,
            role=u.role,
            expires_delta=timedelta(minutes=30),
            token_version=u.token_version or 1,
        )
        return {"Authorization": f"Bearer {tok}"}

    headers = {
        "student": _hdr(student),
        "teacher": _hdr(teacher),
        "admin": _hdr(admin),
    }
    db.close()

    with TestClient(app) as client:
        yield client, headers

    app.dependency_overrides = prev


def test_grade_and_stream_workflow_without_fake_textbooks(ctx):
    client, headers = ctx

    # 1. Three education levels returned in correct order: High School -> Preparatory -> University
    lvls = client.get("/api/v1/library/education-levels", headers=headers["student"])
    assert lvls.status_code == 200
    lvl_data = lvls.json()
    slugs = [l["slug"] for l in lvl_data]
    assert slugs == ["high_school", "preparatory", "university"]

    # 2. High School (Grade 9-10) has NO streams & shows general subjects directly under Grade 9 & 10
    hs_id = next(l["id"] for l in lvl_data if l["slug"] == "high_school")
    hs_streams = client.get(f"/api/v1/library/streams?education_level_id={hs_id}", headers=headers["student"]).json()
    assert hs_streams == []

    hs_grades = client.get(f"/api/v1/library/grades?education_level_id={hs_id}", headers=headers["student"]).json()
    assert [g["slug"] for g in hs_grades] == ["grade_9", "grade_10"]
    grade_9 = hs_grades[0]

    g9_subjs = client.get(
        f"/api/v1/library/subjects?education_level_id={hs_id}&grade_id={grade_9['id']}",
        headers=headers["student"],
    ).json()
    g9_names = {s["name"] for s in g9_subjs}
    for req_name in (
        "English",
        "Mathematics",
        "Physics",
        "Chemistry",
        "Biology",
        "Geography",
        "History",
        "Economics",
        "Information Technology",
        "Citizenship Education",
        "Health & Physical Education",
        "Amharic",
        "Afaan Oromoo",
    ):
        assert req_name in g9_names
    assert all(s["stream_id"] is None for s in g9_subjs)

    # Verify NO fake textbooks exist until lawfully imported
    phys_g9 = next(s for s in g9_subjs if s["name"] == "Physics")
    assert phys_g9["has_textbook"] is False
    books_res = client.get(
        f"/api/v1/library/resources?subject_id={phys_g9['id']}&category_slug=official_textbook",
        headers=headers["student"],
    )
    assert books_res.status_code == 200
    assert books_res.json()["total"] == 0

    # 3. Preparatory (Grade 11-12): Grade -> Stream (Natural / Social Science) -> Subject
    prep_id = next(l["id"] for l in lvl_data if l["slug"] == "preparatory")
    prep_grades = client.get(f"/api/v1/library/grades?education_level_id={prep_id}", headers=headers["student"]).json()
    assert [g["slug"] for g in prep_grades] == ["grade_11", "grade_12"]
    grade_11 = prep_grades[0]

    prep_streams = client.get(f"/api/v1/library/streams?education_level_id={prep_id}", headers=headers["student"]).json()
    assert {s["name"] for s in prep_streams} == {"Natural Science", "Social Science"}
    nat_stream = next(s for s in prep_streams if s["slug"] == "natural_science")
    soc_stream = next(s for s in prep_streams if s["slug"] == "social_science")

    prep_nat = {
        s["name"]
        for s in client.get(
            f"/api/v1/library/subjects?education_level_id={prep_id}&grade_id={grade_11['id']}&stream_id={nat_stream['id']}",
            headers=headers["student"],
        ).json()
    }
    for req_nat in (
        "Biology",
        "Chemistry",
        "Physics",
        "Technical Drawing",
        "Mathematics",
        "English",
        "ICT",
        "Civics",
        "Physical Education",
    ):
        assert req_nat in prep_nat

    prep_soc = {
        s["name"]
        for s in client.get(
            f"/api/v1/library/subjects?education_level_id={prep_id}&grade_id={grade_11['id']}&stream_id={soc_stream['id']}",
            headers=headers["student"],
        ).json()
    }
    for req_soc in (
        "Geography",
        "History",
        "Economics",
        "General Business",
        "Mathematics",
        "English",
        "ICT",
        "Civics",
        "Physical Education",
    ):
        assert req_soc in prep_soc

    # Admin can configure subject availability & curriculum edition cleanly
    cfg = client.patch(
        f"/api/v1/library/admin/subjects/{phys_g9['id']}",
        json={"curriculum_edition": "2024 Revised Edition"},
        headers=headers["admin"],
    )
    assert cfg.status_code == 200
    assert cfg.json()["curriculum_edition"] == "2024 Revised Edition"


def test_university_hierarchy_navigation_and_admin_creation(ctx):
    client, headers = ctx

    insts = client.get("/api/v1/library/universities/institutions", headers=headers["student"])
    assert insts.status_code == 200
    aau = next(i for i in insts.json() if i["code"] == "AAU")

    forb = client.post(
        "/api/v1/library/admin/institutions",
        json={"name": "Haramaya University", "code": "HU", "institution_type": "Public University"},
        headers=headers["student"],
    )
    assert forb.status_code == 403

    new_inst = client.post(
        "/api/v1/library/admin/institutions",
        json={"name": "Haramaya University", "code": "HU", "institution_type": "Public University", "city": "Haramaya"},
        headers=headers["admin"],
    )
    assert new_inst.status_code == 201
    inst_id = new_inst.json()["id"]

    new_fac = client.post(
        "/api/v1/library/admin/faculties",
        json={"institution_id": inst_id, "name": "College of Computing and Informatics", "code": "CCI"},
        headers=headers["admin"],
    )
    assert new_fac.status_code == 201
    fac_id = new_fac.json()["id"]

    new_dept = client.post(
        "/api/v1/library/admin/departments",
        json={
            "institution_id": inst_id,
            "faculty_id": fac_id,
            "program_type": "Undergraduate",
            "name": "Information Systems",
            "degree_awarded": "BSc",
            "duration_years": 4,
        },
        headers=headers["admin"],
    )
    assert new_dept.status_code == 201
    dept_id = new_dept.json()["id"]

    years = client.get(f"/api/v1/library/universities/years?department_id={dept_id}", headers=headers["student"]).json()
    assert len(years) == 4
    year_1 = next(y for y in years if y["year_number"] == 1)

    sems = client.get(f"/api/v1/library/universities/semesters?academic_year_id={year_1['id']}", headers=headers["student"]).json()
    assert len(sems) == 2
    sem_1 = next(s for s in sems if s["semester_number"] == 1)

    new_course = client.post(
        "/api/v1/library/admin/courses",
        json={
            "department_id": dept_id,
            "academic_year_id": year_1["id"],
            "semester_id": sem_1["id"],
            "code": "InSy1011",
            "title": "Introduction to Information Systems",
            "credit_hours": 3.0,
        },
        headers=headers["admin"],
    )
    assert new_course.status_code == 201

    aau_facs = client.get(
        f"/api/v1/library/universities/faculties?institution_id={aau['id']}&program_type=Undergraduate",
        headers=headers["student"],
    ).json()
    assert len(aau_facs) >= 1


def test_multiformat_imports_duplicate_detection_reader_permissions_and_search(ctx):
    client, headers = ctx

    cats = client.get("/api/v1/library/categories", headers=headers["student"]).json()
    textbook_cat = next(c for c in cats if c["slug"] == "official_textbook")
    word_cat = next(c for c in cats if c["slug"] == "word_document")
    slides_cat = next(c for c in cats if c["slug"] == "lecture_slides")

    prep_lvl = next(l for l in client.get("/api/v1/library/education-levels", headers=headers["student"]).json() if l["slug"] == "preparatory")
    prep_streams = client.get(f"/api/v1/library/streams?education_level_id={prep_lvl['id']}", headers=headers["student"]).json()
    nat_stream = next(s for s in prep_streams if s["slug"] == "natural_science")
    prep_grades = client.get(f"/api/v1/library/grades?education_level_id={prep_lvl['id']}", headers=headers["student"]).json()
    grade_11 = next(g for g in prep_grades if g["slug"] == "grade_11")
    subjs = client.get(
        f"/api/v1/library/subjects?education_level_id={prep_lvl['id']}&stream_id={nat_stream['id']}&grade_id={grade_11['id']}",
        headers=headers["student"],
    ).json()
    phys_11 = next(s for s in subjs if s["name"] == "Physics")

    hs_lvl = next(l for l in client.get("/api/v1/library/education-levels", headers=headers["student"]).json() if l["slug"] == "high_school")
    grade_9 = next(g for g in client.get(f"/api/v1/library/grades?education_level_id={hs_lvl['id']}", headers=headers["student"]).json() if g["slug"] == "grade_9")
    math_9 = next(
        s
        for s in client.get(
            f"/api/v1/library/subjects?education_level_id={hs_lvl['id']}&grade_id={grade_9['id']}",
            headers=headers["student"],
        ).json()
        if s["name"] == "Mathematics"
    )

    pdf_bytes = _build_valid_two_page_pdf_bytes("Grade 11 Physics Authorized Book")
    docx_bytes = _build_valid_docx_bytes("Grade 9 Mathematics Equations Unit 1")
    pptx_bytes = _build_valid_pptx_bytes("Grade 11 Physics Lecture Slides")

    # 1. Student CANNOT upload
    deny = client.post(
        "/api/v1/library/admin/resources/upload",
        data={"title": "Unauthorized Upload", "category_id": str(textbook_cat["id"]), "subject_id": str(phys_11["id"])},
        files={"file": ("physics11.pdf", io.BytesIO(pdf_bytes), "application/pdf")},
        headers=headers["student"],
    )
    assert deny.status_code == 403

    # 2. Disallowed file extension rejected cleanly
    bad_ext = client.post(
        "/api/v1/library/admin/resources/upload",
        data={"title": "Not Allowed", "category_id": str(textbook_cat["id"]), "subject_id": str(phys_11["id"])},
        files={"file": ("virus.exe", io.BytesIO(b"MZ_NOT_ALLOWED"), "application/octet-stream")},
        headers=headers["admin"],
    )
    assert bad_ext.status_code == 400

    created_ids = []
    try:
        # 3. Single PDF upload + SHA-256 Duplicate Detection (409 Conflict)
        up_pdf = client.post(
            "/api/v1/library/admin/resources/upload",
            data={
                "title": "Grade 11 Physics Authorized Book",
                "author": "MoE Ethiopia",
                "edition": "2023 Edition",
                "category_id": str(textbook_cat["id"]),
                "subject_id": str(phys_11["id"]),
            },
            files={"file": ("Grade_11_Physics.pdf", io.BytesIO(pdf_bytes), "application/pdf")},
            headers=headers["admin"],
        )
        assert up_pdf.status_code == 201, up_pdf.text
        pdf_id = up_pdf.json()["id"]
        created_ids.append(pdf_id)

        dup_single = client.post(
            "/api/v1/library/admin/resources/upload",
            data={
                "title": "Grade 11 Physics Duplicate Attempt",
                "category_id": str(textbook_cat["id"]),
                "subject_id": str(phys_11["id"]),
            },
            files={"file": ("Duplicate.pdf", io.BytesIO(pdf_bytes), "application/pdf")},
            headers=headers["admin"],
        )
        assert dup_single.status_code == 409

        # 4. Bulk upload mixed duplicate + valid DOCX & PPTX
        bulk_res = client.post(
            "/api/v1/library/admin/resources/bulk-upload",
            data={
                "category_id": str(slides_cat["id"]),
                "subject_id": str(phys_11["id"]),
                "author": "Physics Department",
            },
            files=[
                ("files", ("Dup.pdf", io.BytesIO(pdf_bytes), "application/pdf")),
                (
                    "files",
                    (
                        "Physics_Lecture_1.pptx",
                        io.BytesIO(pptx_bytes),
                        "application/vnd.openxmlformats-officedocument.presentationml.presentation",
                    ),
                ),
            ],
            headers=headers["teacher"],
        )
        assert bulk_res.status_code == 201, bulk_res.text
        b_data = bulk_res.json()
        assert b_data["uploaded_count"] == 1
        assert b_data["duplicate_count"] == 1
        pptx_id = next(r["resource"]["id"] for r in b_data["results"] if r["resource"] is not None)
        created_ids.append(pptx_id)

        # Slide text extraction from PPTX
        slide_page = client.get(f"/api/v1/library/resources/{pptx_id}/pages/1", headers=headers["student"])
        assert slide_page.status_code == 200
        assert "Big-O complexity" in slide_page.json()["text_content"]

        # 5. Teacher uploads Word (.docx) under Grade 9 Mathematics (no stream!)
        up_docx = client.post(
            "/api/v1/library/admin/resources/upload",
            data={
                "title": "Grade 9 Mathematics Equations Worksheet",
                "author": "Math Department",
                "category_id": str(word_cat["id"]),
                "subject_id": str(math_9["id"]),
            },
            files={
                "file": (
                    "Equations.docx",
                    io.BytesIO(docx_bytes),
                    "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
                )
            },
            headers=headers["teacher"],
        )
        assert up_docx.status_code == 201, up_docx.text
        docx_json = up_docx.json()
        assert docx_json["stream_id"] is None
        assert docx_json["resource_kind"] == "docx"
        created_ids.append(docx_json["id"])

        docx_page = client.get(f"/api/v1/library/resources/{docx_json['id']}/pages/1", headers=headers["student"])
        assert docx_page.status_code == 200
        assert "quadratic equation" in docx_page.json()["text_content"]

        # 6. Stream PDF & thumbnail + extracted page text + bookmarks + progress + search
        file_res = client.get(f"/api/v1/library/resources/{pdf_id}/file", headers=headers["student"])
        assert file_res.status_code == 200
        assert file_res.headers["content-type"].startswith("application/pdf")

        thumb_res = client.get(f"/api/v1/library/resources/{pdf_id}/thumbnail")
        assert thumb_res.status_code == 200
        assert thumb_res.headers["content-type"] == "image/png"

        page2 = client.get(f"/api/v1/library/resources/{pdf_id}/pages/2", headers=headers["student"])
        assert page2.status_code == 200
        assert "Newton Second Law" in page2.json()["text_content"]

        bm_res = client.post(
            f"/api/v1/library/resources/{pdf_id}/bookmarks",
            json={"page_number": 2, "is_favorite": True, "note": "Important formula"},
            headers=headers["student"],
        )
        assert bm_res.status_code == 201

        prog_res = client.post(
            f"/api/v1/library/resources/{pdf_id}/progress",
            json={"current_page": 2, "total_pages": 2},
            headers=headers["student"],
        )
        assert prog_res.status_code == 200
        assert prog_res.json()["progress_percentage"] == 100.0

        search_res = client.get("/api/v1/library/resources?search=Authorized Book", headers=headers["student"])
        assert search_res.status_code == 200
        assert search_res.json()["total"] == 1
        assert search_res.json()["items"][0]["is_bookmarked"] is True

        # 7. Unpublish + AI Tutor + Download Permission + Delete
        client.patch(
            f"/api/v1/library/admin/resources/{pdf_id}",
            json={"is_download_permitted": False},
            headers=headers["admin"],
        )
        assert client.get(f"/api/v1/library/resources/{pdf_id}/file?download=true", headers=headers["student"]).status_code == 403

        ai_res = client.post(
            f"/api/v1/library/resources/{pdf_id}/ask-ai",
            json={"question": "Summarize page 2", "page_number": 2},
            headers=headers["student"],
        )
        assert ai_res.status_code == 200
    finally:
        for rid in created_ids:
            client.delete(f"/api/v1/library/admin/resources/{rid}", headers=headers["admin"])


def test_edu_app_store_catalog_filtering_favorites_and_admin_rbac(ctx):
    client, headers = ctx

    # 1. All 7 required App Store categories exist
    cats_res = client.get("/api/v1/library/apps/categories", headers=headers["student"])
    assert cats_res.status_code == 200
    cats = cats_res.json()
    expected_names = [
        "Ethiopian Grade 9–12 Textbooks",
        "University and College Learning",
        "Books and PDF Readers",
        "Mathematics and Science Tools",
        "Language Learning",
        "Video and Online Learning",
        "Study and Exam Preparation",
    ]
    assert [c["name"] for c in cats] == expected_names
    assert all(c["app_count"] >= 2 for c in cats)

    # 2. Seeded verified Ethiopian textbook apps filter by Grade 9-10 (no stream) and Grade 11-12 (stream)
    eth_apps = client.get("/api/v1/library/apps?category_slug=ethiopian_textbooks", headers=headers["student"])
    assert eth_apps.status_code == 200
    eth_pkgs = {a["android_package_name"] for a in eth_apps.json()}
    assert "com.ethio.edu" in eth_pkgs
    assert all(a["play_store_url"].startswith("https://play.google.com/store/apps/details?id=") for a in eth_apps.json())

    # 3. Favorites & Recently Opened user state persistence
    khan_list = client.get("/api/v1/library/apps?search=Khan Academy", headers=headers["student"]).json()
    assert len(khan_list) == 1
    khan_id = khan_list[0]["id"]

    fav_res = client.post(
        f"/api/v1/library/apps/{khan_id}/favorite",
        json={"is_favorite": True},
        headers=headers["student"],
    )
    assert fav_res.status_code == 200
    assert fav_res.json()["is_favorite"] is True

    open_res = client.post(f"/api/v1/library/apps/{khan_id}/opened", headers=headers["student"])
    assert open_res.status_code == 200
    assert open_res.json()["open_count"] == 1
    assert open_res.json()["last_opened_at"] is not None

    favs_only = client.get("/api/v1/library/apps?favorites_only=true", headers=headers["student"]).json()
    assert [a["id"] for a in favs_only] == [khan_id]

    recent_only = client.get("/api/v1/library/apps?recent_only=true", headers=headers["student"]).json()
    assert [a["id"] for a in recent_only] == [khan_id]

    # 4. Unauthorized users (student/teacher/unauth) cannot edit catalog
    payload = {
        "name": "Verified Sample App",
        "developer": "Sample Org",
        "description": "Official curriculum companion tool for Grade 9 and Grade 11 students.",
        "category_slug": "math_science_tools",
        "android_package_name": "org.sample.edutool",
        "published": True,
    }
    assert client.post("/api/v1/library/admin/apps", json=payload).status_code == 401
    assert client.post("/api/v1/library/admin/apps", json=payload, headers=headers["student"]).status_code == 403
    assert client.post("/api/v1/library/admin/apps", json=payload, headers=headers["teacher"]).status_code == 403
    assert client.get("/api/v1/library/admin/apps", headers=headers["student"]).status_code == 403

    # 5. Admin creates app with Grade 9 link (no stream allowed) + Grade 11 Natural Science link
    lvls = client.get("/api/v1/library/education-levels", headers=headers["admin"]).json()
    hs_id = next(l["id"] for l in lvls if l["slug"] == "high_school")
    prep_id = next(l["id"] for l in lvls if l["slug"] == "preparatory")
    g9 = client.get(f"/api/v1/library/grades?education_level_id={hs_id}", headers=headers["admin"]).json()[0]
    g11 = client.get(f"/api/v1/library/grades?education_level_id={prep_id}", headers=headers["admin"]).json()[0]
    streams = client.get(f"/api/v1/library/streams?education_level_id={prep_id}", headers=headers["admin"]).json()
    nat_stream = next(s for s in streams if s["slug"] == "natural_science")

    payload["curriculum_links"] = [
        {"grade_id": g9["id"], "stream_id": nat_stream["id"]},  # Stream must be stripped on Grade 9
        {"grade_id": g11["id"], "stream_id": nat_stream["id"]},
    ]
    create_res = client.post("/api/v1/library/admin/apps", json=payload, headers=headers["admin"])
    assert create_res.status_code == 201, create_res.text
    created = create_res.json()
    assert created["play_store_url"] == "https://play.google.com/store/apps/details?id=org.sample.edutool"
    g9_link = next(lk for lk in created["curriculum_links"] if lk["grade_id"] == g9["id"])
    g11_link = next(lk for lk in created["curriculum_links"] if lk["grade_id"] == g11["id"])
    assert g9_link["stream_id"] is None
    assert g11_link["stream_id"] == nat_stream["id"]

    # Unpublish hides from students but keeps visible to admin
    patch_res = client.patch(
        f"/api/v1/library/admin/apps/{created['id']}",
        json={"published": False},
        headers=headers["admin"],
    )
    assert patch_res.status_code == 200
    assert client.get(f"/api/v1/library/apps/{created['id']}", headers=headers["student"]).status_code == 404
    assert any(a["id"] == created["id"] for a in client.get("/api/v1/library/admin/apps", headers=headers["admin"]).json())

    del_res = client.delete(f"/api/v1/library/admin/apps/{created['id']}", headers=headers["admin"])
    assert del_res.status_code == 200
    assert del_res.json()["deleted"] is True


def test_sources_disciplines_unified_search_ssrf_and_ocr_honesty(ctx, monkeypatch):
    client, headers = ctx

    # 1. Verify all 5 Ethiopian & 4 International sources are seeded cleanly without fabricated PDFs
    sources_res = client.get("/api/v1/library/sources", headers=headers["student"])
    assert sources_res.status_code == 200
    sources = sources_res.json()
    src_urls = {s["collection_url"] for s in sources}
    for expected_url in (
        "https://lts.stjohn.edu.et/find-borrow-request/moe-textbooks",
        "https://www.neaea.com/textbook/",
        "https://ethiopiatemari.com/textbooks?category_id=3",
        "https://moe.gov.et/resources/digital-library-e-learning?lang=en",
        "https://ndl.ethernet.edu.et/",
        "https://openstax.org/subjects",
        "https://doabooks.org/",
        "https://open.umn.edu/opentextbooks",
        "https://www.gutenberg.org/",
    ):
        assert expected_url in src_urls

    # 2. Verify all 11 academic disciplines exist
    disc_res = client.get("/api/v1/library/disciplines", headers=headers["student"])
    assert disc_res.status_code == 200
    disc_names = [d["name"] for d in disc_res.json()]
    assert disc_names == [
        "Computer Science",
        "Mathematics",
        "Physics",
        "Chemistry",
        "Biology",
        "Engineering",
        "Medicine and Health Sciences",
        "Business and Economics",
        "Education",
        "Social Sciences",
        "Language and Literature",
    ]

    # 3. Verify all 3 requested Ethiopian Google Play apps are cataloged
    eth_apps = client.get("/api/v1/library/apps?category_slug=ethiopian_textbooks", headers=headers["student"]).json()
    pkgs = {a["android_package_name"] for a in eth_apps}
    for expected_pkg in ("com.appdash.ethiopian_textbooks", "com.ethio.edu", "com.ethiotextbooks.app"):
        assert expected_pkg in pkgs

    # 4. Unified search returns matching resources, subjects, courses, apps, and sources
    unified = client.get("/api/v1/library/search?q=Physics", headers=headers["student"])
    assert unified.status_code == 200
    u_data = unified.json()
    assert any(s["name"] == "Physics" for s in u_data["subjects"])
    assert any("OpenStax" in r["title"] for r in u_data["resources"])

    uni_search = client.get("/api/v1/library/search?q=AAU", headers=headers["student"])
    assert uni_search.status_code == 200

    # 5. SSRF guard blocks private/loopback/link-local URLs across sources, links, and URL imports
    cats = client.get("/api/v1/library/categories", headers=headers["student"]).json()
    pdf_cat = next(c for c in cats if c["slug"] == "pdf_document")

    for bad_url in (
        "http://127.0.0.1:8000/secret.pdf",
        "http://localhost/admin",
        "http://169.254.169.254/latest/meta-data/",
        "http://192.168.1.1/router.pdf",
        "http://10.0.0.5/internal.pdf",
    ):
        assert (
            client.post(
                "/api/v1/library/admin/resources/import-url",
                json={"url": bad_url, "title": "Blocked SSRF PDF", "category_id": pdf_cat["id"]},
                headers=headers["admin"],
            ).status_code
            == 400
        )
        assert (
            client.post(
                "/api/v1/library/admin/sources",
                json={"name": "Internal Source", "collection_url": bad_url},
                headers=headers["admin"],
            ).status_code
            == 400
        )

    # 6. Scanned PDF (no extractable text) reports is_scanned_without_ocr=True without fabricating OCR text
    scanned_pdf = (
        b"%PDF-1.4\n"
        b"1 0 obj << /Type /Catalog /Pages 2 0 R >> endobj\n"
        b"2 0 obj << /Type /Pages /Kids [3 0 R] /Count 1 >> endobj\n"
        b"3 0 obj << /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] >> endobj\n"
        b"xref\n0 4\n0000000000 65535 f \n0000000009 00000 n \n0000000058 00000 n \n0000000115 00000 n \n"
        b"trailer << /Size 4 /Root 1 0 R >>\nstartxref\n190\n%%EOF\n"
    )
    created_ids = []
    try:
        up_scan = client.post(
            "/api/v1/library/admin/resources/upload",
            data={
                "title": "Scanned Physics Diagram Pack",
                "category_id": str(pdf_cat["id"]),
                "discipline": "Physics",
                "license": "CC BY 4.0",
                "resource_type": "PDF",
            },
            files={"file": ("scanned_pack.pdf", io.BytesIO(scanned_pdf), "application/pdf")},
            headers=headers["admin"],
        )
        assert up_scan.status_code == 201, up_scan.text
        scan_res = up_scan.json()
        created_ids.append(scan_res["id"])
        assert scan_res["resource_type"] == "PDF"
        assert scan_res["license"] == "CC BY 4.0"

        p1 = client.get(f"/api/v1/library/resources/{scan_res['id']}/pages/1", headers=headers["student"]).json()
        assert p1["has_extracted_text"] is False
        assert p1["is_scanned_without_ocr"] is True
        assert p1["text_content"] == ""

        in_search = client.get(
            f"/api/v1/library/resources/{scan_res['id']}/search?q=Physics",
            headers=headers["student"],
        ).json()
        assert in_search["has_extracted_text"] is False
        assert in_search["is_scanned_without_ocr"] is True
        assert in_search["hits"] == []

        ai_scan = client.post(
            f"/api/v1/library/resources/{scan_res['id']}/ask-ai",
            json={"question": "Read paragraph 2", "page_number": 1},
            headers=headers["student"],
        )
        assert ai_scan.status_code == 200
        assert ai_scan.json()["used_extracted_text"] is False
        assert ai_scan.json()["is_scanned_without_ocr"] is True

        # 7. Standalone Favorite toggle + Favorites filter + Safe URL Import (mocked HTTP)
        fav = client.post(
            f"/api/v1/library/resources/{scan_res['id']}/favorite",
            json={"is_favorite": True},
            headers=headers["student"],
        )
        assert fav.status_code == 200
        assert fav.json()["is_favorite"] is True

        fav_list = client.get("/api/v1/library/resources?favorites_only=true&discipline=Physics", headers=headers["student"]).json()
        assert any(r["id"] == scan_res["id"] for r in fav_list["items"])

        good_pdf = _build_valid_two_page_pdf_bytes("Remote Authorized Calculus Textbook")
        import hashlib
        monkeypatch.setattr(
            "app.api.v1.endpoints.library.safe_fetch_remote_document",
            lambda url: (
                "calculus_oer.pdf",
                ".pdf",
                "pdf",
                "application/pdf",
                good_pdf,
                hashlib.sha256(good_pdf).hexdigest(),
            ),
        )
        imp = client.post(
            "/api/v1/library/admin/resources/import-url",
            json={
                "url": "https://openstax.org/calculus-volume-1.pdf",
                "title": "Calculus Volume 1 (OER)",
                "author": "Gilbert Strang",
                "category_id": pdf_cat["id"],
                "discipline": "Mathematics",
                "license": "CC BY-NC-SA 4.0",
                "resource_type": "REFERENCE_BOOK",
            },
            headers=headers["admin"],
        )
        assert imp.status_code == 201, imp.text
        imp_id = imp.json()["id"]
        created_ids.append(imp_id)
        assert imp.json()["resource_type"] == "REFERENCE_BOOK"

        txt_hits = client.get(
            f"/api/v1/library/resources/{imp_id}/search?q=Newton",
            headers=headers["student"],
        ).json()
        assert txt_hits["has_extracted_text"] is True
        assert any(h["page_number"] == 2 for h in txt_hits["hits"])
    finally:
        for rid in created_ids:
            client.delete(f"/api/v1/library/admin/resources/{rid}", headers=headers["admin"])
