from datetime import timedelta

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app.api.v1.endpoints.videos import detect_source_type, extract_youtube_id
from app.database.migrate_profile import ensure_profile_schema
from app.database.session import Base, get_db
from app.main import app
from app.models.library import Course, Department, Grade, Stream, Subject
from app.models.user import User
from app.models.video import Video, VideoSource
from app.services.curriculum_seed import seed_ethiopian_curriculum
from app.services.library_seed import seed_hierarchical_library
from app.services.security import create_access_token, get_password_hash
from app.services.video_seed import seed_video_library

client = TestClient(app)

SQLALCHEMY_TEST_DB = "sqlite:///:memory:"
test_engine = create_engine(
    SQLALCHEMY_TEST_DB,
    connect_args={"check_same_thread": False},
    poolclass=StaticPool,
)
TestSessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=test_engine)


def _override_db():
    db = TestSessionLocal()
    try:
        yield db
    finally:
        db.close()


@pytest.fixture()
def vctx():
    prev = app.dependency_overrides.copy()
    app.dependency_overrides[get_db] = _override_db

    Base.metadata.drop_all(bind=test_engine)
    Base.metadata.create_all(bind=test_engine)
    ensure_profile_schema(test_engine)
    db = TestSessionLocal()
    seed_ethiopian_curriculum(db)
    seed_hierarchical_library(db)
    seed_video_library(db)

    student = User(
        email="vid_student@smartlearn.ai",
        full_name="Hanna Student",
        hashed_password=get_password_hash("Pass123!"),
        role="student",
        is_active=True,
        is_verified=True,
    )
    teacher = User(
        email="vid_teacher@smartlearn.ai",
        full_name="Tadesse Teacher",
        hashed_password=get_password_hash("Pass123!"),
        role="teacher",
        is_active=True,
        is_verified=True,
    )
    admin = User(
        email="vid_admin@smartlearn.ai",
        full_name="Library Video Admin",
        hashed_password=get_password_hash("Pass123!"),
        role="admin",
        is_active=True,
        is_verified=True,
    )
    db.add_all([student, teacher, admin])
    db.commit()
    db.refresh(student)
    db.refresh(teacher)
    db.refresh(admin)

    s_tok = create_access_token(student.id, "student", timedelta(minutes=60))
    t_tok = create_access_token(teacher.id, "teacher", timedelta(minutes=60))
    a_tok = create_access_token(admin.id, "admin", timedelta(minutes=60))

    yield {
        "client": TestClient(app),
        "db": db,
        "student_headers": {"Authorization": f"Bearer {s_tok}"},
        "teacher_headers": {"Authorization": f"Bearer {t_tok}"},
        "admin_headers": {"Authorization": f"Bearer {a_tok}"},
    }

    db.close()
    app.dependency_overrides = prev


def test_extract_youtube_id_and_source_type():
    assert extract_youtube_id("https://www.youtube.com/watch?v=T7-IqZFPQk4") == "T7-IqZFPQk4"
    assert extract_youtube_id("https://youtu.be/-agLHK4lylU") == "-agLHK4lylU"
    assert extract_youtube_id("https://www.youtube.com/shorts/EGfzBWLxct0") == "EGfzBWLxct0"
    assert extract_youtube_id("https://www.youtube.com/embed/loMwqB-rbjU") == "loMwqB-rbjU"
    assert extract_youtube_id("https://www.youtube.com/watch?v=trig_grade11") is None
    assert extract_youtube_id("https://cdn.example.com/lecture.mp4") is None

    assert detect_source_type("https://www.youtube.com/watch?v=EGfzBWLxct0") == "youtube"
    assert detect_source_type("https://cdn.example.com/lecture.mp4") == "direct_media"
    assert detect_source_type("https://stream.example.com/live/master.m3u8?token=1") == "direct_media"
    assert detect_source_type("https://moe.gov.et/curriculum/grade9") == "external_webpage"


def test_get_videos_list():
    response = client.get("/api/v1/videos/")
    assert response.status_code == 200
    data = response.json()
    assert isinstance(data, list)
    assert len(data) > 0
    first = data[0]
    assert "youtube_video_id" in first
    assert "title" in first
    assert "grade_level" in first
    assert "subject" in first


def test_get_video_browse_tree():
    response = client.get("/api/v1/videos/browse/tree?grade_level=Grade%209")
    assert response.status_code == 200
    data = response.json()
    assert data["grade_level"] == "Grade 9"
    assert data["total_subjects"] >= 10
    assert data["total_videos"] >= 100
    assert isinstance(data["subjects"], list)

    math_subj = next((s for s in data["subjects"] if s["subject"] == "Mathematics"), None)
    assert math_subj is not None
    assert math_subj["total_videos"] == 30
    assert len(math_subj["units"]) >= 5


def test_get_filtered_videos_by_subject_and_unit():
    response = client.get("/api/v1/videos/?grade_level=Grade%209&subject=Mathematics&unit=Further%20on%20Sets")
    assert response.status_code == 200
    data = response.json()
    assert len(data) >= 10
    for v in data:
        assert v["subject"] == "Mathematics"
        assert "Further on Sets" in v["unit_title"]
        assert v["is_verified"] is True
        assert v.get("source_type") in (None, "youtube")


def test_hierarchy_grade10_without_streams_prep_with_streams_and_6_university_depts(vctx):
    c = vctx["client"]
    h = c.get("/api/v1/videos/hierarchy").json()

    hs_grades = h["high_school"]["grades"]
    g10 = next(g for g in hs_grades if g["grade_number"] == 10)
    assert g10["has_streams"] is False
    g10_math = next(s for s in g10["subjects"] if s["name"] == "Mathematics")
    assert g10_math["videos_count"] == 8

    prep_grades = h["preparatory"]["grades"]
    g11 = next(g for g in prep_grades if g["grade_number"] == 11)
    g12 = next(g for g in prep_grades if g["grade_number"] == 12)
    assert g11["has_streams"] is True
    assert g12["has_streams"] is True
    assert {st["name"] for st in g11["streams"]} == {"Natural Science", "Social Science"}

    dept_tracks = {d["name"] for d in h["university"]["department_tracks"]}
    assert {
        "Computer Science",
        "Engineering",
        "Natural Sciences",
        "Business",
        "Social Sciences",
        "Health Sciences",
    }.issubset(dept_tracks)

    # Grade 10 lessons must have stream_id == None and no fake durations
    g10_vids = c.get(f"/api/v1/videos/?grade_id={g10['id']}").json()
    assert len(g10_vids) == 8
    for v in g10_vids:
        assert v["stream_id"] is None
        assert v["duration_seconds"] is None

    # Grade 11 Physics Part 1 verified link & MIT OCW international isolation
    phys_list = c.get("/api/v1/videos/?grade_level=Grade%2011&subject=Physics").json()
    assert any(v["youtube_video_id"] == "Mos-9dfoIbo" for v in phys_list)

    cs_vids = c.get("/api/v1/videos/?department_name=Computer%20Science").json()
    mit_vid = next(v for v in cs_vids if v["youtube_video_id"] == "k6U-i4gXkLM")
    assert mit_vid["is_international_reference"] is True
    assert mit_vid["library_course_id"] is None


def test_sources_catalog_and_unavailable_cimc_honesty(vctx):
    c = vctx["client"]
    sources = c.get("/api/v1/videos/sources").json()
    urls = {s["source_url"]: s for s in sources}

    assert "https://www.youtube.com/@alphaethiopianeducation" in urls
    assert "https://www.youtube.com/@KelemAcademy-m6g" in urls
    assert "https://www.asteghi.com/" in urls
    assert "https://biyall.com/" in urls
    assert "https://ocw.mit.edu/" in urls
    assert "https://www.youtube.com/@khanacademy" in urls

    cimc = urls["https://cimc.education/ethiopia/"]
    assert cimc["is_active"] is False
    assert cimc["http_status_code"] == 502
    assert "502" in cimc["verification_status"]


def test_progress_continue_watching_favorites_bookmarks_and_ai_honesty(vctx):
    c = vctx["client"]
    s_headers = vctx["student_headers"]
    db = vctx["db"]

    v = db.query(Video).filter(Video.youtube_video_id == "Mos-9dfoIbo").first()
    assert v is not None

    # Save progress & favorite
    assert c.post(
        f"/api/v1/videos/{v.id}/progress",
        json={"current_position_seconds": 120, "total_seconds": 480, "is_completed": False},
        headers=s_headers,
    ).status_code == 200
    assert c.post(
        f"/api/v1/videos/{v.id}/favorite",
        json={"is_favorite": True},
        headers=s_headers,
    ).status_code == 200

    cw = c.get("/api/v1/videos/continue-watching", headers=s_headers).json()
    assert any(item["id"] == v.id for item in cw)
    favs = c.get("/api/v1/videos/favorites", headers=s_headers).json()
    assert any(item["id"] == v.id for item in favs)

    # Bookmark add & delete
    bm_res = c.post(
        f"/api/v1/videos/{v.id}/bookmarks",
        json={"timestamp_seconds": 45, "title": "Branches of Physics", "note": "Important formula"},
        headers=s_headers,
    )
    assert bm_res.status_code == 200
    bm_id = bm_res.json()["id"]
    detail = c.get(f"/api/v1/videos/{v.id}", headers=s_headers).json()
    assert len(detail["bookmarks"]) == 1
    assert c.delete(f"/api/v1/videos/{v.id}/bookmarks/{bm_id}", headers=s_headers).status_code == 200

    # Ask AI without transcript discloses absence honestly
    ai_no_tr = c.post(
        f"/api/v1/videos/{v.id}/ask-ai",
        json={"mode": "revision_questions"},
        headers=s_headers,
    )
    assert ai_no_tr.status_code == 200
    payload = ai_no_tr.json()
    assert payload["has_transcript"] is False
    assert payload["used_transcript"] is False
    assert "No verified transcript" in payload["transcript_notice"]

    # When verified transcript exists, AI uses transcript
    v.transcript_text = "Physics studies matter, energy, and their interactions across mechanics and optics."
    db.commit()
    ai_with_tr = c.post(
        f"/api/v1/videos/{v.id}/ask-ai",
        json={"mode": "explain"},
        headers=s_headers,
    ).json()
    assert ai_with_tr["has_transcript"] is True
    assert ai_with_tr["used_transcript"] is True


def test_admin_rbac_ssrf_guard_no_grade10_stream_and_crud(vctx):
    c = vctx["client"]
    db = vctx["db"]
    s_headers = vctx["student_headers"]
    a_headers = vctx["admin_headers"]

    # Student forbidden
    assert (
        c.post(
            "/api/v1/videos/admin/lessons",
            json={"title": "Blocked", "source_url": "https://youtu.be/Mos-9dfoIbo"},
            headers=s_headers,
        ).status_code
        == 403
    )

    # SSRF private network host rejected
    assert (
        c.post(
            "/api/v1/videos/admin/validate-url",
            json={"url": "http://127.0.0.1:8000/secret.mp4"},
            headers=a_headers,
        ).status_code
        == 400
    )

    # Grade 10 rejects explicit stream_id assignment
    g10 = db.query(Grade).filter(Grade.slug == "grade_10").first()
    ns = db.query(Stream).filter(Stream.slug == "natural_science").first()
    assert (
        c.post(
            "/api/v1/videos/admin/lessons",
            json={
                "title": "Invalid Grade 10 Stream Lesson",
                "source_url": "https://www.youtube.com/watch?v=EGfzBWLxct0",
                "grade_id": g10.id,
                "stream_id": ns.id,
            },
            headers=a_headers,
        ).status_code
        == 400
    )

    # Valid admin bulk import + edit + unpublish + delete
    bulk = c.post(
        "/api/v1/videos/admin/lessons/bulk",
        json={
            "lessons": [
                {
                    "title": "Grade 10 Functions Practice",
                    "source_url": "https://www.youtube.com/watch?v=K5ZoPVv1B3s",
                    "grade_id": g10.id,
                },
                {
                    "title": "Unavailable Demo Lesson",
                    "source_url": "https://example.org/removed_lesson.mp4",
                    "grade_id": g10.id,
                    "is_available": False,
                },
            ],
            "skip_duplicates": True,
        },
        headers=a_headers,
    )
    assert bulk.status_code == 201
    bdata = bulk.json()
    assert bdata["created_count"] == 1
    assert bdata["skipped_count"] == 1
    created_id = bdata["created"][0]["id"]

    # Unpublish and delete unavailable link
    patch_res = c.patch(
        f"/api/v1/videos/admin/lessons/{created_id}",
        json={"published": False},
        headers=a_headers,
    )
    assert patch_res.status_code == 200
    assert patch_res.json()["published"] is False
    assert c.delete(f"/api/v1/videos/admin/lessons/{created_id}", headers=a_headers).status_code == 200


def test_youtube_playlist_extraction_and_source_types():
    from app.api.v1.endpoints.videos import extract_youtube_playlist_id

    pl_url = "https://www.youtube.com/playlist?list=PL8dPuuaLjXtNlUrzyH5r6jN9ulIgZBpdo"
    assert extract_youtube_playlist_id(pl_url) == "PL8dPuuaLjXtNlUrzyH5r6jN9ulIgZBpdo"
    assert detect_source_type(pl_url, None) == "youtube_playlist"
    assert detect_source_type("https://cdn.example.org/lesson.mp4", None) == "direct_media"
    assert detect_source_type("https://cdn.example.org/stream/index.m3u8", None) == "direct_media"
    assert detect_source_type("/api/v1/videos/12/stream", None, media_storage_path="abc.mp4") == "backend_hosted"


def test_teacher_strictly_blocked_from_official_video_admin_endpoints(vctx):
    c = vctx["client"]
    t_headers = vctx["teacher_headers"]
    db = vctx["db"]
    existing = db.query(Video).first()
    assert existing is not None

    assert (
        c.post(
            "/api/v1/videos/admin/validate-url",
            json={"url": "https://www.youtube.com/watch?v=EGfzBWLxct0"},
            headers=t_headers,
        ).status_code
        == 403
    )
    assert (
        c.post(
            "/api/v1/videos/admin/lessons",
            json={"title": "Teacher Not Allowed", "source_url": "https://youtu.be/EGfzBWLxct0"},
            headers=t_headers,
        ).status_code
        == 403
    )
    assert (
        c.patch(
            f"/api/v1/videos/admin/lessons/{existing.id}",
            json={"title": "Tampered"},
            headers=t_headers,
        ).status_code
        == 403
    )
    assert (
        c.post(
            "/api/v1/videos/admin/media",
            files={"file": ("lecture.mp4", b"0123456789", "video/mp4")},
            headers=t_headers,
        ).status_code
        == 403
    )
    assert (
        c.delete(f"/api/v1/videos/admin/lessons/{existing.id}", headers=t_headers).status_code
        == 403
    )


def test_backend_hosted_upload_206_range_streaming_and_download_rbac(vctx, tmp_path, monkeypatch):
    from app.api.v1.endpoints import videos as vid_ep

    monkeypatch.setattr(vid_ep, "PRIVATE_VIDEO_DIR", str(tmp_path))
    c = vctx["client"]
    s_headers = vctx["student_headers"]
    a_headers = vctx["admin_headers"]

    # Reject disallowed executable upload
    bad_up = c.post(
        "/api/v1/videos/admin/media",
        files={"file": ("malware.exe", b"MZ...", "application/octet-stream")},
        headers=a_headers,
    )
    assert bad_up.status_code == 400

    # Admin uploads valid MP4 bytes to private storage
    sample_bytes = b"0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ"
    up_res = c.post(
        "/api/v1/videos/admin/media",
        files={"file": ("physics_lab.mp4", sample_bytes, "video/mp4")},
        headers=a_headers,
    )
    assert up_res.status_code == 201
    media_token = up_res.json()["media_token"]
    assert up_res.json()["file_size_bytes"] == len(sample_bytes)

    # Admin creates backend_hosted video lesson with streaming-only permission
    create_res = c.post(
        "/api/v1/videos/admin/lessons",
        json={
            "title": "Lab Demo Hosted Lesson",
            "source_type": "backend_hosted",
            "media_token": media_token,
            "grade_level": "Grade 11",
            "subject": "Physics",
            "download_permission": "none",
            "validate_remote": False,
        },
        headers=a_headers,
    )
    assert create_res.status_code == 201
    created = create_res.json()
    vid_id = created["id"]
    assert created["source_type"] == "backend_hosted"
    assert "media_storage_path" not in created

    # Student detail & playback hide private disk path and deny download while permission == 'none'
    s_detail = c.get(f"/api/v1/videos/{vid_id}", headers=s_headers).json()
    assert s_detail["download_allowed"] is False
    assert "media_storage_path" not in s_detail

    # Student playback metadata yields signed stream URL and hides private disk path
    pb_res = c.get(f"/api/v1/videos/{vid_id}/playback", headers=s_headers)
    assert pb_res.status_code == 200
    pb = pb_res.json()
    assert pb["supports_byte_range"] is True
    assert pb["download_allowed"] is False
    assert pb["download_url"] is None
    stream_url = pb["stream_url"]
    assert f"/videos/{vid_id}/stream?token=" in stream_url

    # Unauthenticated stream request fails
    assert c.get(f"/api/v1/videos/{vid_id}/stream").status_code == 401

    # Byte-range request returns HTTP 206 Partial Content with exact slice
    range_res = c.get(stream_url, headers={"Range": "bytes=0-9"})
    assert range_res.status_code == 206
    assert range_res.headers.get("accept-ranges") == "bytes"
    assert range_res.headers.get("content-range") == f"bytes 0-9/{len(sample_bytes)}"
    assert range_res.content == b"0123456789"

    # Out-of-bounds range returns 416
    bad_range = c.get(stream_url, headers={"Range": "bytes=999-1200"})
    assert bad_range.status_code == 416

    # Download forbidden when download_permission == 'none'
    assert c.get(f"{stream_url}&download=1").status_code == 403

    # Grant all_authenticated download permission -> download URL works
    patch_dl = c.patch(
        f"/api/v1/videos/admin/lessons/{vid_id}",
        json={"download_permission": "all_authenticated"},
        headers=a_headers,
    )
    assert patch_dl.status_code == 200
    pb2 = c.get(f"/api/v1/videos/{vid_id}/playback", headers=s_headers).json()
    assert pb2["download_allowed"] is True
    assert pb2["download_url"] is not None
    dl_res = c.get(pb2["download_url"])
    assert dl_res.status_code == 200
    assert dl_res.content == sample_bytes
    assert "attachment" in (dl_res.headers.get("content-disposition") or "")


def test_youtube_download_never_permitted_and_progress_resume(vctx):
    c = vctx["client"]
    a_headers = vctx["admin_headers"]
    s_headers = vctx["student_headers"]

    # Even if download_permission requested, YouTube stays download_allowed=False
    res = c.post(
        "/api/v1/videos/admin/lessons",
        json={
            "title": "Non-Downloadable YouTube Lesson",
            "source_url": "https://www.youtube.com/watch?v=EGfzBWLxct0",
            "grade_level": "Grade 9",
            "subject": "Mathematics",
            "download_permission": "all_authenticated",
            "is_embeddable": False,
            "validate_remote": False,
        },
        headers=a_headers,
    )
    assert res.status_code == 201
    vid_id = res.json()["id"]
    assert res.json()["download_allowed"] is False

    # Sync progress and confirm resume position from both /progress and /playback
    prog = c.post(
        f"/api/v1/videos/{vid_id}/progress",
        json={"current_position_seconds": 145, "total_seconds": 600, "is_completed": False},
        headers=s_headers,
    )
    assert prog.status_code == 200

    got_prog = c.get(f"/api/v1/videos/{vid_id}/progress", headers=s_headers)
    assert got_prog.status_code == 200
    assert got_prog.json()["current_position_seconds"] == 145

    pb = c.get(f"/api/v1/videos/{vid_id}/playback", headers=s_headers).json()
    assert pb["resume_position_seconds"] == 145
    assert pb["download_allowed"] is False
    assert pb["download_url"] is None
    assert pb["is_embeddable"] is False
    assert "Watch on YouTube" in (pb["status_message"] or "")


def test_remote_probe_detects_embed_restricted_vs_embeddable(monkeypatch, vctx):
    from app.api.v1.endpoints import videos as vid_ep

    class _FakeHttpResp:
        def __init__(self, status_code, payload=None, text=""):
            self.status_code = status_code
            self._payload = payload or {}
            self.text = text

        def json(self):
            return self._payload

    def _fake_get(url, *args, **kwargs):
        if "oembed" in url:
            return _FakeHttpResp(401)
        return _FakeHttpResp(200, text="<html></html>")

    monkeypatch.setattr(vid_ep.requests, "get", _fake_get)
    probe = vid_ep._probe_remote_video_url("https://www.youtube.com/watch?v=WbgdZI1yQEI")
    assert probe.is_reachable is True
    assert probe.is_embeddable is False
    assert probe.embed_check_status == "embed_restricted"

    def _fake_get_watch_blocked(url, *args, **kwargs):
        if "oembed" in url:
            return _FakeHttpResp(200, payload={"title": "Demo Lesson", "author_name": "Org"})
        return _FakeHttpResp(200, text='"playableInEmbed":false')

    monkeypatch.setattr(vid_ep.requests, "get", _fake_get_watch_blocked)
    probe2 = vid_ep._probe_remote_video_url("https://www.youtube.com/watch?v=EGfzBWLxct0")
    assert probe2.is_reachable is True
    assert probe2.is_embeddable is False
    assert probe2.embed_check_status == "embed_restricted"

