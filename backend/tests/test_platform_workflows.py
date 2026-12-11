import io
import json
from datetime import datetime, timedelta, timezone

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app.services.security import get_password_hash
from app.database.session import Base, get_db
from app.main import app
from app.models.user import User
from app.services.rate_limiter import rate_limiter

SQLALCHEMY_TEST_DB = "sqlite:///:memory:"

engine = create_engine(
    SQLALCHEMY_TEST_DB,
    connect_args={"check_same_thread": False},
    poolclass=StaticPool,
)
TestingSessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)


@pytest.fixture()
def ctx():
    rate_limiter.reset()
    prev = app.dependency_overrides.copy()

    def override_get_db():
        db = TestingSessionLocal()
        try:
            yield db
        finally:
            db.close()

    app.dependency_overrides[get_db] = override_get_db
    Base.metadata.drop_all(bind=engine)
    Base.metadata.create_all(bind=engine)

    db = TestingSessionLocal()
    admin = User(
        email="admin_platform@smartlearn.ai",
        full_name="Platform Admin",
        username="platform_admin",
        hashed_password=get_password_hash("AdminPass123!"),
        role="admin",
        is_active=True,
        is_verified=True,
        verification_status="APPROVED",
    )
    db.add(admin)
    db.commit()
    db.refresh(admin)
    db.close()

    with TestClient(app) as client:
        admin_token = client.post(
            "/api/v1/auth/login",
            json={"email": "admin_platform@smartlearn.ai", "password": "AdminPass123!"},
        ).json()["access_token"]
        yield {
            "client": client,
            "admin_headers": {"Authorization": f"Bearer {admin_token}"},
            "admin_id": admin.id,
        }

    app.dependency_overrides = prev


def _register_and_login(client: TestClient, *, email: str, full_name: str, role: str, **extra):
    payload = {
        "email": email,
        "full_name": full_name,
        "password": "Password123!",
        "role": role,
        **extra,
    }
    r = client.post("/api/v1/auth/register", json=payload)
    assert r.status_code == 201, r.text
    login = client.post(
        "/api/v1/auth/login",
        json={"email": email, "password": "Password123!"},
    )
    assert login.status_code == 200, login.text
    data = login.json()
    return r.json(), {"Authorization": f"Bearer {data['access_token']}"}


def test_teacher_verification_private_docs_resubmission_and_public_profile(ctx):
    c = ctx["client"]
    a_headers = ctx["admin_headers"]

    # Public registration cannot create admin accounts
    bad_reg = c.post(
        "/api/v1/auth/register",
        json={
            "email": "evil_admin@smartlearn.ai",
            "full_name": "Evil",
            "password": "Password123!",
            "role": "admin",
        },
    )
    assert bad_reg.status_code == 400

    # Student registers normally (auto APPROVED, no admin verification needed)
    stu, s_headers = _register_and_login(
        c,
        email="student_v@smartlearn.ai",
        full_name="Hanna Tadesse",
        username="hanna_t",
        role="student",
    )
    assert stu["verification_status"] == "APPROVED"

    # Teacher registers -> starts PENDING and notifies admins
    teacher, t_headers = _register_and_login(
        c,
        email="teacher_v@smartlearn.ai",
        full_name="Dr. Dawit Bekele",
        username="dawit_prof",
        role="teacher",
        institution="Addis Ababa University",
        department="Physics",
        qualification="PhD / Doctorate",
        bio="12 years teaching Quantum & Classical Mechanics",
        phone="+251911000000",
    )
    assert teacher["verification_status"] == "PENDING"
    tid = teacher["id"]

    # Pending teacher sees dashboard in PENDING mode and CANNOT create study groups or AI quizzes
    t_dash = c.get("/api/v1/teachers/me/dashboard", headers=t_headers)
    assert t_dash.status_code == 200
    assert t_dash.json()["verification_status"] == "PENDING"
    assert t_dash.json()["is_approved"] is False

    # Upload private CV (PDF validation + private endpoint)
    bad_ext = c.post(
        "/api/v1/teachers/me/documents",
        data={"doc_type": "cv"},
        files={"file": ("virus.exe", b"MZ123", "application/octet-stream")},
        headers=t_headers,
    )
    assert bad_ext.status_code == 400

    bad_magic = c.post(
        "/api/v1/teachers/me/documents",
        data={"doc_type": "cv"},
        files={"file": ("fake.pdf", b"NOT_A_PDF", "application/pdf")},
        headers=t_headers,
    )
    assert bad_magic.status_code == 400

    cv_bytes = b"%PDF-1.4\n%ValidCV\n"
    up_cv = c.post(
        "/api/v1/teachers/me/documents",
        data={"doc_type": "cv"},
        files={"file": ("dawit_cv.pdf", io.BytesIO(cv_bytes), "application/pdf")},
        headers=t_headers,
    )
    assert up_cv.status_code == 201, up_cv.text
    doc_id = up_cv.json()["id"]
    assert up_cv.json()["is_public"] is False

    # Student MUST NEVER download private verification CV
    assert c.get(f"/api/v1/teachers/documents/{doc_id}/download", headers=s_headers).status_code == 403
    # Pending teacher's public profile not visible to students yet
    assert c.get(f"/api/v1/teachers/{tid}/public-profile", headers=s_headers).status_code == 404
    # Admin & owner can download private CV
    assert c.get(f"/api/v1/teachers/documents/{doc_id}/download", headers=a_headers).status_code == 200
    assert c.get(f"/api/v1/teachers/documents/{doc_id}/download", headers=t_headers).status_code == 200

    # Admin rejects without reason -> 400
    assert (
        c.post(f"/api/v1/admin/teacher-verifications/{tid}/reject", json={"reason": "   "}, headers=a_headers).status_code
        == 400
    )

    # Admin rejects WITH clear reason -> teacher sees REJECTED + notification + can resubmit
    rej = c.post(
        f"/api/v1/admin/teacher-verifications/{tid}/reject",
        json={"reason": "Please attach stamped PhD diploma."},
        headers=a_headers,
    )
    assert rej.status_code == 200
    assert rej.json()["verification_status"] == "REJECTED"

    # Teacher sees notification & rejection reason
    notifs = c.get("/api/v1/messages/notifications", headers=t_headers).json()
    assert any("stamped PhD diploma" in n["body"] for n in notifs)

    # Teacher uploads qualification doc and resubmits
    qual_up = c.post(
        "/api/v1/teachers/me/documents",
        data={"doc_type": "qualification"},
        files={"file": ("phd_cert.pdf", io.BytesIO(cv_bytes), "application/pdf")},
        headers=t_headers,
    )
    assert qual_up.status_code == 201
    resub = c.post(
        "/api/v1/teachers/me/resubmit",
        json={"note": "Attached PhD certificate"},
        headers=t_headers,
    )
    assert resub.status_code == 200
    assert resub.json()["verification_status"] == "PENDING"
    assert resub.json()["latest_verification"]["submission_count"] == 2

    # Admin approves teacher -> status APPROVED + audit log recorded
    app_res = c.post(f"/api/v1/admin/teacher-verifications/{tid}/approve", json={}, headers=a_headers)
    assert app_res.status_code == 200
    assert app_res.json()["verification_status"] == "APPROVED"

    logs = c.get("/api/v1/admin/audit-logs", headers=a_headers).json()
    actions = {l["action"] for l in logs}
    assert "teacher_verification.reject" in actions
    assert "teacher_verification.approve" in actions

    # Student-safe public profile: NO email, NO phone, NO private CV URL
    pub = c.get(f"/api/v1/teachers/{tid}/public-profile", headers=s_headers)
    assert pub.status_code == 200
    p_json = pub.json()
    assert p_json["is_verified_teacher"] is True
    assert p_json["public_cv_download_url"] is None
    assert "email" not in p_json
    assert "phone" not in p_json


def test_admin_course_rbac_study_groups_calls_and_ai_quizzes(ctx, monkeypatch):
    c = ctx["client"]
    a_headers = ctx["admin_headers"]

    t1, t1_headers = _register_and_login(
        c, email="t1@smartlearn.ai", full_name="Teacher One", username="t1_prof", role="teacher"
    )
    t2, t2_headers = _register_and_login(
        c, email="t2@smartlearn.ai", full_name="Teacher Two", username="t2_prof", role="teacher"
    )
    s1, s1_headers = _register_and_login(
        c, email="s1@smartlearn.ai", full_name="Student One", username="stu_one", role="student"
    )
    s2, s2_headers = _register_and_login(
        c, email="s2@smartlearn.ai", full_name="Student Two", username="stu_two", role="student"
    )
    assert c.post(f"/api/v1/admin/teacher-verifications/{t1['id']}/approve", json={}, headers=a_headers).status_code == 200
    assert c.post(f"/api/v1/admin/teacher-verifications/{t2['id']}/approve", json={}, headers=a_headers).status_code == 200

    # 1. Teachers CANNOT create courses or videos (403)
    assert (
        c.post(
            "/api/v1/courses/",
            json={"title": "Illegal", "description": "No", "level": "Grade 12"},
            headers=t1_headers,
        ).status_code
        == 403
    )
    assert (
        c.post(
            "/api/v1/videos/admin/lessons",
            json={"title": "Illegal Video", "source_url": "https://youtu.be/Mos-9dfoIbo"},
            headers=t1_headers,
        ).status_code
        == 403
    )

    # Admin creates & publishes course and assigns Teacher 1 + Teacher 2
    course = c.post(
        "/api/v1/courses/",
        json={
            "title": "Grade 12 Calculus",
            "description": "Derivatives and Integrals",
            "level": "Grade 12",
            "is_published": True,
            "assigned_teacher_id": t1["id"],
        },
        headers=a_headers,
    )
    assert course.status_code == 201
    course_id = course.json()["id"]

    # Teacher 2 requests assignment -> Admin approves
    req_assign = c.post(
        f"/api/v1/courses/{course_id}/request-assignment",
        json={"reason": "Co-teaching section B"},
        headers=t2_headers,
    )
    assert req_assign.status_code == 201
    req_id = req_assign.json()["id"]
    assert (
        c.post(
            f"/api/v1/admin/course-assignment-requests/{req_id}/decide",
            json={"decision": "approve"},
            headers=a_headers,
        ).status_code
        == 200
    )

    # 2. Direct Messaging: Student <-> Student and Teacher <-> Student allowed without course link
    assert (
        c.post("/api/v1/messages/conversations/direct", json={"target_user_id": s2["id"]}, headers=s1_headers).status_code
        == 200
    )
    assert (
        c.post("/api/v1/messages/conversations/direct", json={"target_user_id": t1["id"]}, headers=s1_headers).status_code
        == 200
    )

    # Admin enrolls Student 1 (not Student 2)
    assert (
        c.post(
            f"/api/v1/courses/{course_id}/admin/enroll-student",
            json={"student_id": s1["id"]},
            headers=a_headers,
        ).status_code
        == 200
    )

    # Now Student 1 CAN chat with Teacher 1, and Teacher 1 sees Student 1
    conv = c.post("/api/v1/messages/conversations/direct", json={"target_user_id": t1["id"]}, headers=s1_headers)
    assert conv.status_code == 200
    conv_id = conv.json()["id"]
    msg = c.post(
        f"/api/v1/messages/conversations/{conv_id}/messages",
        json={"client_msg_id": "msg_test_001", "message_type": "text", "body": "Hello teacher!"},
        headers=s1_headers,
    )
    assert msg.status_code == 201
    msg_id = msg.json()["id"]
    # Delete for self works without deleting for peer
    assert c.post(f"/api/v1/messages/messages/{msg_id}/delete-for-self", headers=s1_headers).status_code == 200
    assert len(c.get(f"/api/v1/messages/conversations/{conv_id}/messages", headers=s1_headers).json()) == 0
    assert len(c.get(f"/api/v1/messages/conversations/{conv_id}/messages", headers=t1_headers).json()) == 1

    # 3. Private Study Groups + Invitation Expiry/Revocation + Co-teacher + Leave
    grp = c.post(
        "/api/v1/groups/",
        json={"name": "Calculus Section A", "description": "Private study group", "course_id": course_id, "requires_approval": True},
        headers=t1_headers,
    )
    assert grp.status_code == 201
    gid = grp.json()["id"]

    # Teacher 2 cannot manage Teacher 1's group before joining
    assert (
        c.post(f"/api/v1/groups/{gid}/invitations", json={"expires_in_hours": 24, "max_uses": 5}, headers=t2_headers).status_code
        == 403
    )

    # Generate invite, test revoke, generate active invite, Student 1 joins -> pending -> Teacher 1 approves
    revoked_inv = c.post(f"/api/v1/groups/{gid}/invitations", json={"expires_in_hours": 24, "max_uses": 5}, headers=t1_headers).json()
    assert c.delete(f"/api/v1/groups/{gid}/invitations/{revoked_inv['id']}", headers=t1_headers).status_code == 200
    assert c.post("/api/v1/groups/join-by-code", json={"invite_code": revoked_inv["invite_code"]}, headers=s1_headers).status_code == 404

    active_inv = c.post(f"/api/v1/groups/{gid}/invitations", json={"expires_in_hours": 24, "max_uses": 10}, headers=t1_headers).json()
    join_s1 = c.post("/api/v1/groups/join-by-code", json={"invite_code": active_inv["invite_code"]}, headers=s1_headers)
    assert join_s1.status_code == 200
    assert join_s1.json()["my_status"] == "pending"

    assert c.post(f"/api/v1/groups/{gid}/members/{s1['id']}/approve", headers=t1_headers).status_code == 200
    # Student 2 (not enrolled in course) cannot join group by code
    assert c.post("/api/v1/groups/join-by-code", json={"invite_code": active_inv["invite_code"]}, headers=s2_headers).status_code == 403

    # Appoint Teacher 2 after joining, schedule live session, post announcement
    assert c.post("/api/v1/groups/join-by-code", json={"invite_code": active_inv["invite_code"]}, headers=t2_headers).status_code == 200
    assert c.post(f"/api/v1/groups/{gid}/members/{t2['id']}/approve", headers=t1_headers).status_code == 200
    assert c.post(f"/api/v1/groups/{gid}/members/{t2['id']}/role", json={"role": "co_teacher"}, headers=t1_headers).status_code == 200

    sched = c.post(
        f"/api/v1/groups/{gid}/sessions",
        json={
            "title": "Limits Review Live",
            "scheduled_start": (datetime.now(timezone.utc) + timedelta(hours=2)).isoformat(),
            "duration_minutes": 45,
        },
        headers=t2_headers,
    )
    assert sched.status_code == 201
    assert c.post(f"/api/v1/groups/{gid}/announcements", json={"title": "Welcome", "body": "Read Chapter 1", "pin": True}, headers=t1_headers).status_code == 201

    # 4. Calls: Unavailable when unconfigured; Authorized & Tokenized when enabled
    monkeypatch.setenv("VIDEO_CALL_ENABLED", "false")
    cfg_off = c.get("/api/v1/calls/config", headers=t1_headers).json()
    assert cfg_off["configured"] is False
    assert (
        c.post("/api/v1/calls/", json={"call_type": "direct", "media_mode": "video", "target_user_id": s1["id"]}, headers=t1_headers).status_code
        == 503
    )

    monkeypatch.setenv("VIDEO_CALL_ENABLED", "true")
    monkeypatch.setenv("WEBRTC_STUN_URLS", "stun:stun.l.google.com:19302")
    cfg_on = c.get("/api/v1/calls/config", headers=t1_headers).json()
    assert cfg_on["configured"] is True

    # Unauthorized non-enrolled student call rejected (403)
    assert (
        c.post("/api/v1/calls/", json={"call_type": "direct", "media_mode": "video", "target_user_id": s2["id"]}, headers=t1_headers).status_code
        == 403
    )
    # Valid teacher -> enrolled student call succeeds with HMAC token
    call_res = c.post(
        "/api/v1/calls/",
        json={"call_type": "direct", "media_mode": "video", "target_user_id": s1["id"]},
        headers=t1_headers,
    )
    assert call_res.status_code == 201
    call_id = call_res.json()["id"]
    assert call_res.json()["room_token"]
    assert c.post(f"/api/v1/calls/{call_id}/accept", headers=s1_headers).status_code == 200
    sig1 = c.post(
        f"/api/v1/calls/{call_id}/signal",
        json={"target_user_id": t1["id"], "signal_type": "ready", "payload": {"media_mode": "video"}},
        headers=s1_headers,
    )
    assert sig1.status_code == 200
    seq1 = sig1.json()["seq"]
    sig2 = c.post(
        f"/api/v1/calls/{call_id}/signal",
        json={"target_user_id": s1["id"], "signal_type": "offer", "payload": {"type": "offer", "sdp": "v=0"}},
        headers=t1_headers,
    )
    assert sig2.status_code == 200
    assert (
        c.post(
            f"/api/v1/calls/{call_id}/signal",
            json={"target_user_id": t1["id"], "signal_type": "answer", "payload": {"type": "answer", "sdp": "v=0"}},
            headers=s1_headers,
        ).status_code
        == 200
    )
    # Catch-up signal endpoint returns missed peer signals since given sequence
    t1_caught_up = c.get(f"/api/v1/calls/{call_id}/signals?since_seq={seq1}", headers=t1_headers)
    assert t1_caught_up.status_code == 200
    assert any(item["signal_type"] == "answer" for item in t1_caught_up.json()["signals"])
    assert c.get(f"/api/v1/calls/{call_id}/signals", headers=s2_headers).status_code == 403
    assert c.post(f"/api/v1/calls/{call_id}/end", headers=t1_headers).status_code == 200

    # 5. AI Quiz Draft (mocked AI provider) -> Edit -> Approve -> Assign -> Student Attempt -> Grade
    class _StubQuizAiProvider:
        def generate_response(self, model, messages, **kwargs):
            return json.dumps(
                {
                    "title": "AI Calculus Draft",
                    "instructions": "Show clear reasoning.",
                    "questions": [
                        {
                            "question_text": "What is d/dx(x^2)?",
                            "question_type": "single_choice",
                            "marks": 5,
                            "explanation": "Power rule: n*x^(n-1)",
                            "source_reference": "Calculus Unit 1",
                            "options": [
                                {"option_text": "2x", "is_correct": True},
                                {"option_text": "x", "is_correct": False},
                            ],
                        },
                        {
                            "question_text": "Explain what a derivative represents geometrically.",
                            "question_type": "short_answer",
                            "marks": 5,
                            "correct_answer_text": "Slope of the tangent line",
                            "explanation": "Instantaneous rate of change / tangent slope.",
                        },
                    ],
                }
            )

    monkeypatch.setattr("app.api.v1.endpoints.quizzes.get_ai_provider", lambda name=None: _StubQuizAiProvider())
    ai_q = c.post(
        "/api/v1/quizzes/ai-generate",
        json={"course_id": course_id, "topic": "Derivatives", "question_count": 2},
        headers=t1_headers,
    )
    assert ai_q.status_code == 201, ai_q.text
    qz = ai_q.json()
    assert qz["is_published"] is False  # Never auto-published!
    assert qz["status"] == "draft"
    qid = qz["id"]

    # Student cannot view draft quiz before teacher approves
    assert c.get(f"/api/v1/quizzes/{qid}", headers=s1_headers).status_code == 403

    # Teacher edits -> approves -> assigns
    assert c.put(f"/api/v1/quizzes/{qid}", json={"title": "Reviewed Calculus Quiz", "max_attempts": 1}, headers=t1_headers).status_code == 200
    assert c.post(f"/api/v1/quizzes/{qid}/approve", headers=t1_headers).status_code == 200
    assert c.post(f"/api/v1/quizzes/{qid}/assign", json={"course_id": course_id, "group_id": gid, "max_attempts": 1}, headers=t1_headers).status_code == 201

    # Student views published quiz -> zero answer/explanation leakage
    stu_qz = c.get(f"/api/v1/quizzes/{qid}", headers=s1_headers).json()
    mcq = next(q for q in stu_qz["questions"] if q["question_type"] == "single_choice")
    sa = next(q for q in stu_qz["questions"] if q["question_type"] == "short_answer")
    assert "explanation" not in mcq
    assert "is_correct" not in mcq["options"][0]
    right_opt = next(o for o in qz["questions"][0]["options"] if o["is_correct"])
    # Match option ID from student preview by option_text
    stu_opt = next(o for o in mcq["options"] if o["option_text"] == right_opt["option_text"])

    sub = c.post(
        f"/api/v1/quizzes/{qid}/submit",
        json={
            "answers": [
                {"question_id": mcq["id"], "selected_option_id": stu_opt["id"]},
                {"question_id": sa["id"], "text_answer": "It is the slope of the tangent."},
            ]
        },
        headers=s1_headers,
    )
    assert sub.status_code == 200
    att = sub.json()
    assert att["status"] == "needs_review"
    att_id = att["id"]

    # Second attempt blocked by max_attempts=1
    assert c.post(f"/api/v1/quizzes/{qid}/submit", json={"answers": []}, headers=s1_headers).status_code == 400

    # Teacher grades subjective short_answer
    sa_ans = next(a for a in att["answers"] if a["question_id"] == sa["id"])
    graded = c.post(
        f"/api/v1/quizzes/attempts/{att_id}/grade",
        json={
            "grades": [{"answer_id": sa_ans["id"], "marks_obtained": 5.0, "teacher_comment": "Accurate!"}],
            "overall_feedback": "Excellent work",
        },
        headers=t1_headers,
    )
    assert graded.status_code == 200
    assert graded.json()["status"] == "graded"
    assert graded.json()["score"] == 10.0

    # 6. Admin user suspension & token revocation + soft-delete & restore
    susp = c.post(
        f"/api/v1/admin/users/{s2['id']}/suspend",
        json={"is_suspended": True, "reason": "Policy violation"},
        headers=a_headers,
    )
    assert susp.status_code == 200
    assert c.get("/api/v1/analytics/student-dashboard", headers=s2_headers).status_code == 403
    assert c.post("/api/v1/auth/login", json={"email": "s2@smartlearn.ai", "password": "Password123!"}).status_code == 403

    assert c.delete(f"/api/v1/courses/{course_id}", headers=a_headers).status_code == 200
    assert c.post(f"/api/v1/courses/{course_id}/restore", headers=a_headers).status_code == 200
