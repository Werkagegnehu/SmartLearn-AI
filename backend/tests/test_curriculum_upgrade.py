import hashlib
from datetime import datetime, timedelta, timezone
import os

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app.database.migrate_profile import ensure_profile_schema
from app.database.session import Base, get_db
from app.main import app
from app.models.curriculum import CurriculumResource, CurriculumSubject
from app.models.user import User
from app.services.curriculum_seed import seed_ethiopian_curriculum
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


def _build_valid_pdf_bytes(title_text: str = "Ethiopian Curriculum Grade 12 Economics") -> bytes:
    objects = [
        b"1 0 obj << /Type /Catalog /Pages 2 0 R >> endobj\n",
        b"2 0 obj << /Type /Pages /Kids [3 0 R 4 0 R] /Count 2 >> endobj\n",
        b"3 0 obj << /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Contents 5 0 R /Resources << /Font << /F1 7 0 R >> >> >> endobj\n",
        b"4 0 obj << /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Contents 6 0 R /Resources << /Font << /F1 7 0 R >> >> >> endobj\n",
        (f"5 0 obj << /Length {len(title_text) + 33} >> stream\nBT /F1 18 Tf 72 720 Td ({title_text}) Tj ET\nendstream endobj\n").encode("latin1"),
        b"6 0 obj << /Length 52 >> stream\nBT /F1 18 Tf 72 720 Td (Unit 1 Macroeconomics Chapter 1) Tj ET\nendstream endobj\n",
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


def _override_get_db():
    db = TestingSessionLocal()
    try:
        yield db
    finally:
        db.close()


@pytest.fixture()
def ctx(tmp_path, monkeypatch):
    lib_dir = tmp_path / "library"
    thumb_dir = lib_dir / "thumbnails"
    os.makedirs(thumb_dir, exist_ok=True)
    monkeypatch.setattr("app.services.library_storage.LIBRARY_STORAGE_DIR", str(lib_dir))
    monkeypatch.setattr("app.services.library_storage.LIBRARY_THUMBNAILS_DIR", str(thumb_dir))

    prev = app.dependency_overrides.copy()
    app.dependency_overrides[get_db] = _override_get_db

    Base.metadata.drop_all(bind=engine)
    Base.metadata.create_all(bind=engine)
    db = TestingSessionLocal()
    seed_hierarchical_library(db)
    seed_ethiopian_curriculum(db)

    student = User(
        email="curr_student@smartlearn.ai",
        full_name="Abebe Student",
        role="student",
        hashed_password=get_password_hash("StrongPass123!"),
        is_active=True,
        is_verified=True,
    )
    teacher = User(
        email="curr_teacher@smartlearn.ai",
        full_name="Mekdes Teacher",
        role="teacher",
        hashed_password=get_password_hash("StrongPass123!"),
        is_active=True,
        is_verified=True,
    )
    admin = User(
        email="curr_admin@smartlearn.ai",
        full_name="Curriculum Admin",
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


def test_grade_stream_filtering_and_catalog_completeness(ctx):
    client, _ = ctx

    grades = client.get("/api/v1/curriculum/grades").json()
    grade_map = {g["name"]: g for g in grades}
    assert grade_map["Grade 9"]["requires_stream"] is False
    assert grade_map["Grade 10"]["requires_stream"] is False
    assert grade_map["Grade 11"]["requires_stream"] is True
    assert grade_map["Grade 12"]["requires_stream"] is True

    streams = client.get("/api/v1/curriculum/streams").json()
    assert {s["name"] for s in streams} == {"Natural Science", "Social Science"}

    # Even if a stale client passes stream='Natural Science' for Grade 9/10, backend returns all Grade 9/10 subjects
    g9 = client.get("/api/v1/curriculum/subjects?grade_level=Grade 9&stream=Natural Science").json()
    assert len(g9) >= 13
    g9_names = {s["name"] for s in g9}
    assert {"Mathematics (Grade 9)", "Amharic (Grade 9)", "Geography (Grade 9)", "History (Grade 9)"} <= g9_names

    g10 = client.get("/api/v1/curriculum/subjects?grade_level=Grade 10&stream=Social Science").json()
    assert len(g10) >= 13

    # Grade 12 Social Science must include Economics, Geography, History, Mathematics, English, General Business, Civics, ICT, PE
    g12_ss = client.get("/api/v1/curriculum/subjects?grade_level=Grade 12&stream=Social Science").json()
    g12_ss_names = {s["name"] for s in g12_ss}
    assert len(g12_ss) >= 9
    assert any("Economics" in n for n in g12_ss_names)
    assert any("History" in n for n in g12_ss_names)
    assert any("Geography" in n for n in g12_ss_names)
    assert not any("Physics" in n or "Chemistry" in n or "Biology" in n for n in g12_ss_names)

    # Grade 12 Natural Science excludes Social-Science-only subjects
    g12_ns = client.get("/api/v1/curriculum/subjects?grade_level=Grade 12&stream=Natural Science").json()
    g12_ns_names = {s["name"] for s in g12_ns}
    assert len(g12_ns) >= 10
    assert any("Physics" in n for n in g12_ns_names)
    assert any("Agriculture" in n for n in g12_ns_names)
    assert not any("History" in n or "General Business" in n for n in g12_ns_names)

    # Empty subject reports honest zero counts and has_approved_content=False
    econ_12 = next(s for s in g12_ss if "Economics" in s["name"])
    assert econ_12["units_count"] == 0
    assert econ_12["lessons_count"] == 0
    assert econ_12["verified_textbooks_count"] == 0
    assert econ_12["has_approved_content"] is False


def test_rbac_blocks_non_admin_curriculum_edits(ctx):
    client, headers = ctx

    assert client.get("/api/v1/curriculum/admin/coverage-report").status_code == 401
    for role in ("student", "teacher"):
        assert client.get("/api/v1/curriculum/admin/coverage-report", headers=headers[role]).status_code == 403
        res = client.post(
            "/api/v1/curriculum/admin/subjects",
            headers=headers[role],
            json={
                "name": "Unauthorized Subject",
                "code": "UNAUTH-12",
                "grade_level": "Grade 12",
                "stream": "Social Science",
            },
        )
        assert res.status_code == 403


def test_admin_direct_pdf_upload_webpage_replace_and_broken_links(ctx, monkeypatch):
    client, headers = ctx
    pdf_bytes = _build_valid_pdf_bytes()
    pdf_hash = hashlib.sha256(pdf_bytes).hexdigest()

    def _mock_verify(url: str, expected_category: str = "direct_pdf", download_pdf_bytes: bool = False, timeout: int = 12):
        now = datetime.now(timezone.utc)
        if "html-page" in url:
            if expected_category == "direct_pdf":
                return {
                    "is_valid": False,
                    "is_pdf": False,
                    "http_status_code": 200,
                    "mime_type": "text/html",
                    "pages_count": None,
                    "file_size_bytes": 1024,
                    "content_hash": None,
                    "final_url": url,
                    "error": "URL returned HTML webpage instead of a direct PDF document.",
                    "verified_at": now,
                    "raw_bytes": None,
                }
            return {
                "is_valid": True,
                "is_pdf": False,
                "http_status_code": 200,
                "mime_type": "text/html",
                "pages_count": None,
                "file_size_bytes": 1024,
                "content_hash": None,
                "final_url": url,
                "error": None,
                "verified_at": now,
                "raw_bytes": None,
            }
        if "broken-404" in url:
            return {
                "is_valid": False,
                "is_pdf": False,
                "http_status_code": 404,
                "mime_type": "text/html",
                "pages_count": None,
                "file_size_bytes": 0,
                "content_hash": None,
                "final_url": url,
                "error": "HTTP 404 Not Found",
                "verified_at": now,
                "raw_bytes": None,
            }
        return {
            "is_valid": True,
            "is_pdf": True,
            "http_status_code": 200,
            "mime_type": "application/pdf",
            "pages_count": 2,
            "file_size_bytes": len(pdf_bytes),
            "content_hash": pdf_hash,
            "final_url": url,
            "error": None,
            "verified_at": now,
            "raw_bytes": pdf_bytes if download_pdf_bytes else None,
        }

    monkeypatch.setattr("app.api.v1.endpoints.curriculum.verify_remote_resource_url", _mock_verify)

    g12_ss = client.get("/api/v1/curriculum/subjects?grade_level=Grade 12&stream=Social Science").json()
    econ = next(s for s in g12_ss if "Economics" in s["name"])

    # 1. Verify HTML page cannot be attached as verified direct_pdf
    bad_verify = client.post(
        "/api/v1/curriculum/admin/resources/verify-url",
        headers=headers["admin"],
        json={"url": "https://portal.example.org/html-page", "expected_category": "direct_pdf"},
    )
    assert bad_verify.status_code == 200
    assert bad_verify.json()["is_valid"] is False
    assert bad_verify.json()["is_pdf"] is False

    bad_add = client.post(
        "/api/v1/curriculum/admin/resources/direct-pdf",
        headers=headers["admin"],
        json={
            "subject_id": econ["id"],
            "title": "Fake HTML Link",
            "resource_url": "https://portal.example.org/html-page",
        },
    )
    assert bad_add.status_code == 400

    # 2. Valid direct PDF URL passes verification & creates Verified Direct PDF + downloadable Library copy
    good_add = client.post(
        "/api/v1/curriculum/admin/resources/direct-pdf",
        headers=headers["admin"],
        json={
            "subject_id": econ["id"],
            "title": "Grade 12 Economics Official Textbook (PDF)",
            "resource_url": "https://portal.example.org/econ_g12.pdf",
            "import_to_server": True,
        },
    )
    assert good_add.status_code == 201
    res_data = good_add.json()
    assert res_data["resource_category"] == "direct_pdf"
    assert res_data["is_verified"] is True
    assert res_data["has_file"] is True
    assert res_data["pages_count"] == 2

    # Duplicate URL prevented
    dup_add = client.post(
        "/api/v1/curriculum/admin/resources/direct-pdf",
        headers=headers["admin"],
        json={
            "subject_id": econ["id"],
            "title": "Duplicate",
            "resource_url": "https://portal.example.org/econ_g12.pdf",
        },
    )
    assert dup_add.status_code == 409

    # 3. Direct authorized PDF upload via multipart
    bad_upload = client.post(
        "/api/v1/curriculum/admin/resources/upload",
        headers=headers["admin"],
        data={"subject_id": str(econ["id"]), "title": "Not A PDF"},
        files={"file": ("notes.txt", b"plain text content", "text/plain")},
    )
    assert bad_upload.status_code == 400

    good_upload = client.post(
        "/api/v1/curriculum/admin/resources/upload",
        headers=headers["admin"],
        data={"subject_id": str(econ["id"]), "title": "Grade 12 Economics Teacher Guide (Uploaded PDF)"},
        files={"file": ("econ_guide.pdf", pdf_bytes, "application/pdf")},
    )
    assert good_upload.status_code == 201
    up_data = good_upload.json()
    assert up_data["resource_category"] == "uploaded_pdf"
    assert up_data["is_verified"] is True
    assert up_data["library_resource_id"] is not None

    # Verify uploaded file can be streamed by student
    dl = client.get(f"/api/v1/library/resources/{up_data['library_resource_id']}/file", headers=headers["student"])
    assert dl.status_code == 200
    assert dl.content.startswith(b"%PDF-")

    # 4. Textbook webpage stored explicitly as textbook_webpage, never as PDF
    web_add = client.post(
        "/api/v1/curriculum/admin/resources/webpage",
        headers=headers["admin"],
        json={
            "subject_id": econ["id"],
            "title": "MoE Textbook Download Portal Page",
            "resource_category": "textbook_webpage",
            "resource_url": "https://portal.example.org/html-page",
        },
    )
    assert web_add.status_code == 201
    web_data = web_add.json()
    assert web_data["resource_category"] == "textbook_webpage"
    assert web_data["has_file"] is False

    # 5. Subject detail reflects verified_textbooks_count == 2 and separates textbooks vs web_resources
    detail = client.get(f"/api/v1/curriculum/subjects/{econ['id']}", headers=headers["student"]).json()
    assert detail["verified_textbooks_count"] == 2
    assert detail["web_resources_count"] == 1
    assert len(detail["textbooks"]) == 2
    assert len(detail["web_resources"]) == 1
    assert detail["has_approved_content"] is True

    # 6. Replace outdated direct_pdf resource archives the old version
    replaced = client.post(
        f"/api/v1/curriculum/admin/resources/{res_data['id']}/replace",
        headers=headers["admin"],
        json={
            "new_title": "Grade 12 Economics Textbook v2",
            "new_url": "https://portal.example.org/econ_g12_v2.pdf",
            "archive_old": True,
        },
    )
    assert replaced.status_code == 200
    assert replaced.json()["title"] == "Grade 12 Economics Textbook v2"
    detail_after_replace = client.get(f"/api/v1/curriculum/subjects/{econ['id']}", headers=headers["student"]).json()
    assert all(r["id"] != res_data["id"] for r in detail_after_replace["textbooks"])

    # 7. Broken link check catches broken HTTP resources
    db = TestingSessionLocal()
    broken_row = CurriculumResource(
        subject_id=econ["id"],
        title="Broken Old Link",
        resource_type="Direct PDF",
        resource_category="direct_pdf",
        resource_url="https://portal.example.org/broken-404.pdf",
        is_verified=True,
        is_published=True,
        is_archived=False,
    )
    db.add(broken_row)
    db.commit()
    broken_id = broken_row.id
    db.close()

    scan = client.post("/api/v1/curriculum/admin/broken-links/check?limit=50", headers=headers["admin"])
    assert scan.status_code == 200
    assert any(b["id"] == broken_id for b in scan.json()["broken"])

    # Audit log recorded
    logs = client.get("/api/v1/curriculum/admin/audit-logs?limit=20", headers=headers["admin"])
    assert logs.status_code == 200
    assert len(logs.json()) >= 3


def test_admin_crud_common_subjects_import_coverage_and_student_progress(ctx):
    client, headers = ctx

    # 1. Create a Common Subject for Grade 11 (is_common=True, stream='General') -> visible in BOTH NS and SS
    common_res = client.post(
        "/api/v1/curriculum/admin/subjects",
        headers=headers["admin"],
        json={
            "name": "Career & Vocational Orientation (Common)",
            "code": "CVO-G11-COM",
            "grade_level": "Grade 11",
            "stream": "General",
            "is_common": True,
            "is_published": True,
        },
    )
    assert common_res.status_code == 201
    common_subj = common_res.json()

    g11_ns = client.get("/api/v1/curriculum/subjects?grade_level=Grade 11&stream=Natural Science").json()
    g11_ss = client.get("/api/v1/curriculum/subjects?grade_level=Grade 11&stream=Social Science").json()
    assert any(s["id"] == common_subj["id"] for s in g11_ns)
    assert any(s["id"] == common_subj["id"] for s in g11_ss)

    # 2. Bulk CSV import adds Units & Lessons cleanly
    csv_payload = (
        "grade_level,stream,subject_code,subject_name,unit_number,unit_title,unit_objectives,textbook_chapter,textbook_page_range,lesson_number,lesson_title,learning_outcomes,content_body,key_concepts,textbook_pages\n"
        "Grade 12,Social Science,ECON-G12-SS,Economics (Grade 12),1,National Income Accounting,Measure GDP and GNP in Ethiopia,Chapter 1,pp. 1-28,1,Gross Domestic Product (GDP),Define GDP and distinguish nominal vs real GDP,GDP measures total final goods produced domestically.,GDP;GNP;Nominal vs Real,pp. 2-10\n"
        "Grade 12,Social Science,ECON-G12-SS,Economics (Grade 12),1,National Income Accounting,Measure GDP and GNP in Ethiopia,Chapter 1,pp. 1-28,2,Approaches to Measuring GDP,Compare expenditure and income approaches,GDP can be computed by expenditure C+I+G+(X-M).,Expenditure;Income;Value Added,pp. 11-22\n"
    )
    imp = client.post(
        "/api/v1/curriculum/admin/import",
        headers=headers["admin"],
        json={"format": "csv", "csv_text": csv_payload},
    )
    assert imp.status_code == 200
    imp_data = imp.json()
    assert imp_data["units_created_or_updated"] == 2
    assert imp_data["lessons_created_or_updated"] == 2
    assert imp_data["errors"] == []

    # 3. Student enrolls & completes Lesson 1 -> saves progress & continues to Lesson 2
    g12_ss = client.get("/api/v1/curriculum/subjects?grade_level=Grade 12&stream=Social Science").json()
    econ = next(s for s in g12_ss if s["code"] == "ECON-G12-SS")
    assert econ["units_count"] == 1
    assert econ["lessons_count"] == 2

    econ_detail = client.get(f"/api/v1/curriculum/subjects/{econ['id']}", headers=headers["student"]).json()
    lessons = econ_detail["units"][0]["lessons"]
    assert len(lessons) == 2
    l1, l2 = lessons[0], lessons[1]
    assert l1["next_lesson_id"] == l2["id"]
    assert l2["prev_lesson_id"] == l1["id"]

    enroll = client.post(f"/api/v1/curriculum/subjects/{econ['id']}/enroll", headers=headers["student"])
    assert enroll.status_code == 200

    prog = client.post(
        f"/api/v1/curriculum/lessons/{l1['id']}/progress",
        headers=headers["student"],
        json={"is_completed": True, "watched_seconds": 300, "last_position_seconds": 300},
    )
    assert prog.status_code == 200
    assert prog.json()["is_completed"] is True
    assert prog.json()["progress_percentage"] == 50.0

    cont = client.get("/api/v1/curriculum/continue-learning", headers=headers["student"]).json()
    assert len(cont) >= 1
    assert cont[0]["subject_id"] == econ["id"]

    # 4. Admin coverage report shows updated unit/lesson counts
    cov = client.get("/api/v1/curriculum/admin/coverage-report", headers=headers["admin"]).json()
    assert cov["total_subjects"] >= 64
    assert "Grade 12 • Social Science" in cov["groups"]
    econ_cov = next(item for item in cov["items"] if item["code"] == "ECON-G12-SS")
    assert econ_cov["units_count"] == 1
    assert econ_cov["lessons_count"] == 2
