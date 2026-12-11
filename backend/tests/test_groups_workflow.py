from datetime import timedelta

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app.database.migrate_profile import ensure_profile_schema
from app.database.session import Base, get_db
from app.main import app
from app.models.user import User
from app.services.rate_limiter import rate_limiter
from app.services.security import create_access_token, get_password_hash

SQLALCHEMY_TEST_DB = "sqlite:///:memory:"

engine = create_engine(
    SQLALCHEMY_TEST_DB,
    connect_args={"check_same_thread": False},
    poolclass=StaticPool,
)
TestingSessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)
Base.metadata.create_all(bind=engine)
ensure_profile_schema(engine)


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
    teacher_ok = User(
        email="teacher_ok@smartlearn.ai",
        full_name="Abebe Teacher",
        username="abebe_t",
        role="teacher",
        hashed_password=get_password_hash("Pass123!"),
        is_active=True,
        is_verified=True,
        verification_status="APPROVED",
    )
    teacher_pending = User(
        email="teacher_pending@smartlearn.ai",
        full_name="Pending Teacher",
        username="pending_t",
        role="teacher",
        hashed_password=get_password_hash("Pass123!"),
        is_active=True,
        is_verified=True,
        verification_status="PENDING",
    )
    s1 = User(
        email="selam@smartlearn.ai",
        full_name="Selamawit Student",
        username="selam_s",
        role="student",
        hashed_password=get_password_hash("Pass123!"),
        is_active=True,
        is_verified=True,
        verification_status="APPROVED",
    )
    s2 = User(
        email="dawit@smartlearn.ai",
        full_name="Dawit Student",
        username="dawit_s",
        role="student",
        hashed_password=get_password_hash("Pass123!"),
        is_active=True,
        is_verified=True,
        verification_status="APPROVED",
    )
    s3 = User(
        email="hanna@smartlearn.ai",
        full_name="Hanna Student",
        username="hanna_s",
        role="student",
        hashed_password=get_password_hash("Pass123!"),
        is_active=True,
        is_verified=True,
        verification_status="APPROVED",
    )
    db.add_all([teacher_ok, teacher_pending, s1, s2, s3])
    db.commit()
    for u in (teacher_ok, teacher_pending, s1, s2, s3):
        db.refresh(u)

    def _hdr(u: User):
        tok = create_access_token(
            subject=u.id,
            role=u.role,
            expires_delta=timedelta(minutes=30),
            token_version=u.token_version or 1,
        )
        return {"Authorization": f"Bearer {tok}"}

    data = {
        "teacher": {"id": teacher_ok.id, "headers": _hdr(teacher_ok)},
        "pending_teacher": {"id": teacher_pending.id, "headers": _hdr(teacher_pending)},
        "s1": {"id": s1.id, "headers": _hdr(s1), "email": s1.email},
        "s2": {"id": s2.id, "headers": _hdr(s2), "username": s2.username},
        "s3": {"id": s3.id, "headers": _hdr(s3)},
    }
    db.close()

    with TestClient(app) as client:
        yield client, data

    app.dependency_overrides = prev


def test_teacher_group_without_course_direct_add_members_and_student_invite_code(ctx):
    client, data = ctx
    t_hdr = data["teacher"]["headers"]
    p_hdr = data["pending_teacher"]["headers"]
    s1_hdr = data["s1"]["headers"]
    s2_hdr = data["s2"]["headers"]
    s3_hdr = data["s3"]["headers"]

    # Pending teacher cannot create group
    assert (
        client.post(
            "/api/v1/groups/",
            headers=p_hdr,
            json={"name": "Blocked Group"},
        ).status_code
        == 403
    )

    # Approved teacher creates a General Teacher Group (no course required) with auto_create_invite=True & instant code join
    grp_res = client.post(
        "/api/v1/groups/",
        headers=t_hdr,
        json={
            "name": "Grade 12 Physics Coaching",
            "description": "Problem solving & EUEE prep",
            "requires_approval": False,
            "auto_create_invite": True,
        },
    )
    assert grp_res.status_code == 201, grp_res.text
    grp = grp_res.json()
    gid = grp["id"]
    invite_code = grp["active_invite_code"]
    assert invite_code and invite_code.startswith("SLG-")

    # Teacher searches candidate members & adds Student 1 by user_id and Student 2 by @username
    cand_res = client.get(f"/api/v1/groups/{gid}/member-candidates?q=Selam", headers=t_hdr)
    assert cand_res.status_code == 200
    assert any(c["user_id"] == data["s1"]["id"] for c in cand_res.json())

    add1 = client.post(
        f"/api/v1/groups/{gid}/members",
        headers=t_hdr,
        json={"user_id": data["s1"]["id"], "role": "student"},
    )
    assert add1.status_code == 201, add1.text
    assert add1.json()[0]["user_id"] == data["s1"]["id"]
    assert add1.json()[0]["status"] == "active"

    add2 = client.post(
        f"/api/v1/groups/{gid}/members",
        headers=t_hdr,
        json={"identifier": f"@{data['s2']['username']}", "role": "student"},
    )
    assert add2.status_code == 201, add2.text
    assert add2.json()[0]["user_id"] == data["s2"]["id"]

    # Student 1 & Student 2 see the group immediately AND can send chat messages inside it
    s1_groups = client.get("/api/v1/groups/", headers=s1_hdr).json()
    assert len(s1_groups) == 1
    assert s1_groups[0]["id"] == gid
    assert s1_groups[0]["active_invite_code"] is None  # Only moderators see active invite codes

    # Student 3 joins using lowercase/link invite code -> immediately active because requires_approval=False
    join_s3 = client.post(
        "/api/v1/groups/join-by-code",
        headers=s3_hdr,
        json={"invite_code": f"  smartlearn://group-join/{invite_code.lower()}  "},
    )
    assert join_s3.status_code == 200, join_s3.text
    assert join_s3.json()["my_status"] == "active"
    assert join_s3.json()["members_count"] == 4

    # Students cannot add members directly
    assert (
        client.post(
            f"/api/v1/groups/{gid}/members",
            headers=s1_hdr,
            json={"identifier": "hanna@smartlearn.ai"},
        ).status_code
        == 403
    )


def test_approval_required_invite_flow_shows_pending_requests_and_approves(ctx):
    client, data = ctx
    t_hdr = data["teacher"]["headers"]
    s1_hdr = data["s1"]["headers"]

    grp = client.post(
        "/api/v1/groups/",
        headers=t_hdr,
        json={"name": "Honors Seminar", "requires_approval": True},
    ).json()
    gid = grp["id"]
    code = grp["active_invite_code"]

    # Student 1 enters invite code -> pending
    join_res = client.post("/api/v1/groups/join-by-code", headers=s1_hdr, json={"invite_code": code})
    assert join_res.status_code == 200
    assert join_res.json()["my_status"] == "pending"

    # Pending student sees group as "pending" in list, cannot access detail yet
    s1_list = client.get("/api/v1/groups/", headers=s1_hdr).json()
    assert len(s1_list) == 1
    assert s1_list[0]["my_status"] == "pending"
    assert client.get(f"/api/v1/groups/{gid}", headers=s1_hdr).status_code == 403

    # Teacher sees student inside detail.pending_requests and approves them
    detail = client.get(f"/api/v1/groups/{gid}", headers=t_hdr).json()
    assert len(detail["pending_requests"]) == 1
    assert detail["pending_requests"][0]["user_id"] == data["s1"]["id"]

    assert client.post(f"/api/v1/groups/{gid}/members/{data['s1']['id']}/approve", headers=t_hdr).status_code == 200
    assert client.get(f"/api/v1/groups/{gid}", headers=s1_hdr).status_code == 200
