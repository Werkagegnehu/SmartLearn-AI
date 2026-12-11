import io
import uuid
import pytest
from fastapi.testclient import TestClient
from PIL import Image
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app.database.migrate_messaging import ensure_messaging_schema
from app.database.migrate_profile import ensure_profile_schema
from app.database.session import Base, get_db
from app.main import app
from app.models.course import Course, Enrollment
from app.models.user import User
from app.services.messaging_ws import ws_manager
from app.services.rate_limiter import rate_limiter
from app.services.security import get_password_hash

SQLALCHEMY_DATABASE_URL = "sqlite:///:memory:"

engine = create_engine(
    SQLALCHEMY_DATABASE_URL,
    connect_args={"check_same_thread": False},
    poolclass=StaticPool,
)
TestingSessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)

Base.metadata.create_all(bind=engine)
ensure_profile_schema(engine)
ensure_messaging_schema(engine)


def override_get_db():
    db = TestingSessionLocal()
    try:
        yield db
    finally:
        db.close()


def _seed_user(
    db,
    *,
    email: str,
    full_name: str,
    role: str,
    username: str,
    password: str = "StrongPass123!",
    institution: str = "Addis Ababa University",
    department: str = "Physics",
    phone: str = "+251911223344",
    allow_email_discovery: bool = False,
    allow_phone_discovery: bool = False,
    allow_message_requests: bool = True,
    show_online_status: bool = True,
) -> User:
    u = User(
        email=email,
        username=username,
        full_name=full_name,
        role=role,
        hashed_password=get_password_hash(password),
        institution=institution,
        department=department,
        phone=phone,
        is_active=True,
        is_verified=True,
        allow_email_discovery=allow_email_discovery,
        allow_phone_discovery=allow_phone_discovery,
        allow_message_requests=allow_message_requests,
        show_online_status=show_online_status,
        profile_visibility="students_only",
    )
    db.add(u)
    db.commit()
    db.refresh(u)
    return u


def _auth_headers(client: TestClient, email: str, password: str = "StrongPass123!") -> dict:
    res = client.post("/api/v1/auth/login", json={"email": email, "password": password})
    assert res.status_code == 200, res.text
    token = res.json()["access_token"]
    return {"Authorization": f"Bearer {token}"}


@pytest.fixture()
def ctx():
    rate_limiter.reset()
    prev = app.dependency_overrides.copy()
    app.dependency_overrides[get_db] = override_get_db

    db = TestingSessionLocal()
    try:
        # Reset messaging & user tables cleanly per test module run
        for model in Base.metadata.sorted_tables[::-1]:
            db.execute(model.delete())
        db.commit()

        student = _seed_user(
            db,
            email="connect_student@aau.edu.et",
            username="kidus_student",
            full_name="Kidus Alemu",
            role="student",
            phone="+251911000111",
            allow_email_discovery=False,
            allow_phone_discovery=True,
        )
        teacher = _seed_user(
            db,
            email="connect_teacher@aau.edu.et",
            username="dr_abebe",
            full_name="Dr. Abebe Kebede",
            role="teacher",
            phone="+251922000222",
            allow_email_discovery=True,
            allow_phone_discovery=False,
        )
        outsider = _seed_user(
            db,
            email="outsider_student@aau.edu.et",
            username="outsider_s",
            full_name="Outsider Student",
            role="student",
            phone="+251933000333",
        )
        course = Course(
            title="Grade 12 Physics Electromagnetism",
            description="Physics course",
            teacher_id=teacher.id,
            level="Advanced",
            is_published=True,
        )
        db.add(course)
        db.commit()
        db.refresh(course)

        enrollment = Enrollment(student_id=student.id, course_id=course.id)
        db.add(enrollment)
        db.commit()

        with TestClient(app) as client:
            yield {
                "client": client,
                "student": student,
                "teacher": teacher,
                "outsider": outsider,
                "course": course,
                "student_headers": _auth_headers(client, student.email),
                "teacher_headers": _auth_headers(client, teacher.email),
                "outsider_headers": _auth_headers(client, outsider.email),
            }
    finally:
        db.close()
        app.dependency_overrides.clear()
        app.dependency_overrides.update(prev)


def test_find_connect_privacy_and_directory_permissions(ctx):
    c: TestClient = ctx["client"]
    sh = ctx["student_headers"]
    th = ctx["teacher_headers"]
    oh = ctx["outsider_headers"]

    # 1. Exact username search returns user without leaking private email or phone
    res = c.get("/api/v1/messages/search", params={"q": "@dr_abebe", "mode": "username"}, headers=sh)
    assert res.status_code == 200
    items = res.json()
    assert len(items) == 1
    assert items[0]["username"] == "dr_abebe"
    assert "email" not in items[0]
    assert "phone" not in items[0]

    # 2. Email discovery respects opt-in setting (teacher=True, student=False)
    res_t_email = c.get("/api/v1/messages/search", params={"q": "connect_teacher@aau.edu.et", "mode": "email"}, headers=sh)
    assert res_t_email.status_code == 200 and len(res_t_email.json()) == 1
    assert "email" not in res_t_email.json()[0]

    res_s_email = c.get("/api/v1/messages/search", params={"q": "connect_student@aau.edu.et", "mode": "email"}, headers=oh)
    assert res_s_email.status_code == 200 and len(res_s_email.json()) == 0

    # 3. Phone lookup respects opt-in setting (student=True, teacher=False)
    res_s_phone = c.get("/api/v1/messages/search", params={"q": "+251 911 000 111", "mode": "phone"}, headers=th)
    assert res_s_phone.status_code == 200 and len(res_s_phone.json()) == 1
    assert "phone" not in res_s_phone.json()[0]

    res_t_phone = c.get("/api/v1/messages/search", params={"q": "+251922000222", "mode": "phone"}, headers=sh)
    assert res_t_phone.status_code == 200 and len(res_t_phone.json()) == 0

    # 4. Invite link resolution works cleanly without leaking email/phone
    inv = c.get("/api/v1/messages/invite/@dr_abebe", headers=sh)
    assert inv.status_code == 200
    assert inv.json()["invite_link"] == "smartlearn://connect/@dr_abebe"
    assert "email" not in inv.json()["user"]

    # 5. Teacher directory filters cleanly
    dir_t = c.get("/api/v1/messages/directory/teachers", params={"department": "Physics"}, headers=sh)
    assert dir_t.status_code == 200 and len(dir_t.json()) == 1

    # 6. Student directory strictly forbidden to Students, authorized-only for Teachers
    forb = c.get("/api/v1/messages/directory/students", headers=sh)
    assert forb.status_code == 403

    auth_students = c.get("/api/v1/messages/directory/students", headers=th)
    assert auth_students.status_code == 200
    student_ids = {s["id"] for s in auth_students.json()}
    assert ctx["student"].id in student_ids
    assert ctx["outsider"].id not in student_ids


def test_message_request_text_emoji_edit_delete_dedup_and_unread(ctx):
    c: TestClient = ctx["client"]
    sh = ctx["student_headers"]
    th = ctx["teacher_headers"]
    teacher = ctx["teacher"]

    # Student starts conversation with Teacher -> Teacher has pending request
    conv_res = c.post(
        "/api/v1/messages/conversations/direct",
        json={"target_user_id": teacher.id},
        headers=sh,
    )
    assert conv_res.status_code == 200, conv_res.text
    conv_id = conv_res.json()["id"]
    assert conv_res.json()["peer_request_status"] == "pending"

    t_reqs = c.get("/api/v1/messages/conversations", params={"tab": "requests"}, headers=th)
    assert t_reqs.status_code == 200 and len(t_reqs.json()) == 1
    assert t_reqs.json()[0]["id"] == conv_id

    # Student sends message with emoji + client_msg_id deduplication
    client_msg_id = f"client-{uuid.uuid4().hex[:12]}"
    m1 = c.post(
        f"/api/v1/messages/conversations/{conv_id}/messages",
        json={"client_msg_id": client_msg_id, "message_type": "text", "body": "Hello Dr. Abebe 📚😊"},
        headers=sh,
    )
    assert m1.status_code == 201
    msg_id = m1.json()["id"]

    # Duplicate retry on reconnect MUST NOT create a duplicate message
    m1_dup = c.post(
        f"/api/v1/messages/conversations/{conv_id}/messages",
        json={"client_msg_id": client_msg_id, "message_type": "text", "body": "Hello Dr. Abebe 📚😊"},
        headers=sh,
    )
    assert m1_dup.status_code == 201
    assert m1_dup.json()["id"] == msg_id

    hist = c.get(f"/api/v1/messages/conversations/{conv_id}/messages", headers=th)
    assert hist.status_code == 200
    assert len(hist.json()) == 1

    # Teacher accepts request -> moves into main inbox with unread_count == 1
    acc = c.post(
        f"/api/v1/messages/conversations/{conv_id}/request-response",
        json={"action": "accept"},
        headers=th,
    )
    assert acc.status_code == 200
    assert acc.json()["request_status"] == "accepted"
    assert acc.json()["unread_count"] == 1

    # Teacher marks read -> clears unread and sets delivery_status == read
    rd = c.post(
        f"/api/v1/messages/conversations/{conv_id}/read",
        json={"last_read_message_id": msg_id},
        headers=th,
    )
    assert rd.status_code == 200 and rd.json()["unread_count"] == 0

    s_hist = c.get(f"/api/v1/messages/conversations/{conv_id}/messages", headers=sh)
    assert s_hist.json()[0]["delivery_status"] == "read"

    # Student edits & replies & soft-deletes
    edited = c.patch(f"/api/v1/messages/messages/{msg_id}", json={"body": "Updated question 📚"}, headers=sh)
    assert edited.status_code == 200 and edited.json()["is_edited"] is True

    deleted = c.delete(f"/api/v1/messages/messages/{msg_id}", headers=sh)
    assert deleted.status_code == 200
    assert deleted.json()["is_deleted"] is True
    assert deleted.json()["body"] == "This message was deleted"


def test_protected_attachments_image_pdf_and_access_control(ctx):
    c: TestClient = ctx["client"]
    sh = ctx["student_headers"]
    th = ctx["teacher_headers"]
    oh = ctx["outsider_headers"]

    conv_id = c.post(
        "/api/v1/messages/conversations/direct",
        json={"target_user_id": ctx["teacher"].id},
        headers=sh,
    ).json()["id"]

    # Reject disallowed extension
    bad_ext = c.post(
        "/api/v1/messages/attachments/upload",
        data={"conversation_id": str(conv_id)},
        files={"file": ("malware.exe", b"MZ...", "application/octet-stream")},
        headers=sh,
    )
    assert bad_ext.status_code == 400

    # Valid PNG + PDF upload
    buf = io.BytesIO()
    Image.new("RGB", (32, 32), color=(0, 180, 255)).save(buf, format="PNG")
    img_res = c.post(
        "/api/v1/messages/attachments/upload",
        data={"conversation_id": str(conv_id)},
        files={"file": ("diagram.png", buf.getvalue(), "image/png")},
        headers=sh,
    )
    assert img_res.status_code == 201, img_res.text
    img_id = img_res.json()["id"]

    pdf_res = c.post(
        "/api/v1/messages/attachments/upload",
        data={"conversation_id": str(conv_id)},
        files={"file": ("notes.pdf", b"%PDF-1.4\n%test\n", "application/pdf")},
        headers=sh,
    )
    assert pdf_res.status_code == 201, pdf_res.text
    pdf_id = pdf_res.json()["id"]

    sent = c.post(
        f"/api/v1/messages/conversations/{conv_id}/messages",
        json={
            "client_msg_id": "att-msg-1",
            "message_type": "file",
            "body": "Here are the study files",
            "attachment_ids": [img_id, pdf_id],
        },
        headers=sh,
    )
    assert sent.status_code == 201
    assert len(sent.json()["attachments"]) == 2

    # Participant Teacher can download protected PDF; unauthenticated & outsider Student C get 401/403
    ok_dl = c.get(f"/api/v1/messages/attachments/{pdf_id}", headers=th)
    assert ok_dl.status_code == 200 and ok_dl.content.startswith(b"%PDF-1.4")

    no_auth = c.get(f"/api/v1/messages/attachments/{pdf_id}")
    assert no_auth.status_code == 401

    forb_outsider = c.get(f"/api/v1/messages/attachments/{pdf_id}", headers=oh)
    assert forb_outsider.status_code == 403


def test_group_access_protection_websocket_live_delivery_and_block_report(ctx):
    c: TestClient = ctx["client"]
    sh = ctx["student_headers"]
    th = ctx["teacher_headers"]
    oh = ctx["outsider_headers"]

    # Student cannot create a class group
    forb_group = c.post(
        "/api/v1/messages/conversations/groups",
        json={"title": "Unauthorized Group"},
        headers=sh,
    )
    assert forb_group.status_code == 403

    # Teacher creates authorized group linked to their course (auto-enrolls Kidus, excludes Outsider)
    grp = c.post(
        "/api/v1/messages/conversations/groups",
        json={"title": "Physics Section A", "course_id": ctx["course"].id},
        headers=th,
    )
    assert grp.status_code == 201, grp.text
    grp_id = grp.json()["id"]

    # Outsider cannot read, message, or view participants of group
    assert c.get(f"/api/v1/messages/conversations/{grp_id}/messages", headers=oh).status_code == 403
    assert c.post(
        f"/api/v1/messages/conversations/{grp_id}/messages",
        json={"client_msg_id": "outsider-1", "message_type": "text", "body": "Sneaking in"},
        headers=oh,
    ).status_code == 403

    # Authenticated WebSocket using single-use opaque ticket (no JWT in URL)
    s_ticket = c.post("/api/v1/messages/ws-ticket", headers=sh).json()["ticket"]
    t_ticket = c.post("/api/v1/messages/ws-ticket", headers=th).json()["ticket"]

    with c.websocket_connect(f"/api/v1/messages/ws?ticket={s_ticket}") as ws_student:
        with c.websocket_connect(f"/api/v1/messages/ws?ticket={t_ticket}") as ws_teacher:
            # Verify live authentic online status when WS active
            search_res = c.get("/api/v1/messages/search", params={"q": "@dr_abebe", "mode": "username"}, headers=sh)
            assert search_res.json()[0]["is_online"] is True

            # Teacher sends typing event -> Student receives it
            ws_teacher.send_json({"type": "typing.start", "conversation_id": grp_id})
            ev1 = ws_student.receive_json()
            # Presence update or typing may arrive first
            while ev1.get("event") == "presence.update":
                ev1 = ws_student.receive_json()
            assert ev1["event"] == "typing"
            assert ev1["is_typing"] is True

            # Teacher sends live message over WS -> Student receives it
            ws_teacher.send_json(
                {
                    "type": "message.send",
                    "conversation_id": grp_id,
                    "client_msg_id": "ws-live-001",
                    "message_type": "text",
                    "body": "Welcome to Physics Section A!",
                }
            )
            ev2 = ws_student.receive_json()
            while ev2.get("event") in {"presence.update", "typing"}:
                ev2 = ws_student.receive_json()
            assert ev2["event"] == "message.new"
            assert ev2["message"]["body"] == "Welcome to Physics Section A!"
            assert ev2["message"]["delivery_status"] == "delivered"

    # After disconnect, real online status returns False cleanly
    assert ws_manager.is_online(ctx["teacher"].id) is False

    # Reconnect catch-up using after_id
    missed = c.get(
        f"/api/v1/messages/conversations/{grp_id}/messages",
        params={"after_id": 0},
        headers=sh,
    )
    assert missed.status_code == 200 and len(missed.json()) == 1

    # Block + Report protection
    direct_id = c.post(
        "/api/v1/messages/conversations/direct",
        json={"target_user_id": ctx["teacher"].id},
        headers=sh,
    ).json()["id"]

    blk = c.post(f"/api/v1/messages/blocks/{ctx['student'].id}", headers=th)
    assert blk.status_code == 200

    blocked_send = c.post(
        f"/api/v1/messages/conversations/{direct_id}/messages",
        json={"client_msg_id": "blk-try-1", "message_type": "text", "body": "Blocked check"},
        headers=sh,
    )
    assert blocked_send.status_code == 403

    rpt = c.post(
        "/api/v1/messages/reports",
        json={
            "reported_user_id": ctx["outsider"].id,
            "reason": "Spam",
            "details": "Repeated unwanted messages",
        },
        headers=th,
    )
    assert rpt.status_code == 201 and rpt.json()["submitted"] is True


def test_unrestricted_direct_chat_student_to_student_and_teacher_to_teacher(ctx):
    c: TestClient = ctx["client"]
    sh = ctx["student_headers"]
    oh = ctx["outsider_headers"]

    # 1. Student-to-student direct chat allowed without course link
    s2s = c.post(
        "/api/v1/messages/conversations/direct",
        json={"target_user_id": ctx["outsider"].id},
        headers=sh,
    )
    assert s2s.status_code == 200, s2s.text
    s2s_id = s2s.json()["id"]
    msg = c.post(
        f"/api/v1/messages/conversations/{s2s_id}/messages",
        json={"client_msg_id": "s2s-1", "message_type": "text", "body": "Hi classmate!"},
        headers=sh,
    )
    assert msg.status_code == 201, msg.text
    assert c.post(f"/api/v1/messages/conversations/{s2s_id}/request-response", json={"action": "accept"}, headers=oh).status_code == 200

    # 2. Teacher-to-student without shared course allowed
    t2s_unlinked = c.post(
        "/api/v1/messages/conversations/direct",
        json={"target_user_id": ctx["outsider"].id},
        headers=ctx["teacher_headers"],
    )
    assert t2s_unlinked.status_code == 200, t2s_unlinked.text

    # 3. Teacher-to-teacher direct chat allowed
    db = TestingSessionLocal()
    try:
        teacher2 = _seed_user(
            db,
            email="teacher2_msg@aau.edu.et",
            full_name="Dr. Selam",
            username="dr_selam",
            role="teacher",
        )
    finally:
        db.close()
    t2t = c.post(
        "/api/v1/messages/conversations/direct",
        json={"target_user_id": teacher2.id},
        headers=ctx["teacher_headers"],
    )
    assert t2t.status_code == 200, t2t.text

    # 4. Name search mode discovers classmates & teachers
    name_res = c.get("/api/v1/messages/search", params={"q": "Outsider", "mode": "name"}, headers=sh)
    assert name_res.status_code == 200
    assert any(u["id"] == ctx["outsider"].id for u in name_res.json())
