from sqlalchemy.orm import Session
from app.models.user import User
from app.services.security import get_password_hash
import logging

logger = logging.getLogger(__name__)

DEFAULT_USERS = [
    {
        "email": "student@smartlearn.ai",
        "full_name": "Abebe Bikila",
        "role": "student",
        "education_level": "University",
        "grade_or_year": "Year 2",
        "department": "Computer Science",
        "password": "password123",
    },
    {
        "email": "teacher@smartlearn.ai",
        "full_name": "Prof. Abebe Bekele",
        "role": "teacher",
        "education_level": "Higher Education",
        "grade_or_year": "Faculty",
        "department": "Artificial Intelligence",
        "password": "password123",
    },
    {
        "email": "admin@smartlearn.ai",
        "full_name": "System Administrator",
        "role": "admin",
        "education_level": "Operations",
        "grade_or_year": "Staff",
        "department": "SmartLearn Systems",
        "password": "password123",
    },
    {
        "email": "werkagegnehugeletaw@gmail.com",
        "full_name": "Werkagegnehu Geletaw",
        "role": "student",
        "education_level": "University",
        "grade_or_year": "Year 3",
        "department": "Software Engineering",
        "password": "password123",
    },
]

def init_db(db: Session) -> None:
    try:
        for u in DEFAULT_USERS:
            existing = db.query(User).filter(User.email == u["email"]).first()
            if not existing:
                new_u = User(
                    email=u["email"],
                    full_name=u["full_name"],
                    hashed_password=get_password_hash(u["password"]),
                    role=u["role"],
                    education_level=u.get("education_level"),
                    grade_or_year=u.get("grade_or_year"),
                    department=u.get("department"),
                    is_active=True,
                    is_verified=True,
                )
                db.add(new_u)
                db.commit()
                logger.info(f"Seeded user: {u['email']}")
            else:
                # Preserve existing user passwords across restarts; ensure seeded system accounts remain active/verified
                if u["email"] in ("student@smartlearn.ai", "teacher@smartlearn.ai", "admin@smartlearn.ai"):
                    existing.is_active = True
                    existing.is_verified = True
                    db.commit()
    except Exception as e:
        logger.warning(f"init_db seeding notice: {e}")
