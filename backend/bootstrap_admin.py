import os
import sys
from dotenv import load_dotenv
from sqlalchemy.orm import Session

# Load environment variables
load_dotenv()

# Add the project root to sys.path
sys.path.append(os.path.dirname(os.path.abspath(__file__)))

from app.database.session import SessionLocal
from app.models.user import User
from app.services.security import get_password_hash

def bootstrap_admin():
    is_enabled = os.getenv("ADMIN_INITIAL_SETUP_ENABLED", "false").lower() == "true"
    if not is_enabled:
        print("Admin bootstrap is disabled. Set ADMIN_INITIAL_SETUP_ENABLED=true to run.")
        return

    admin_email = os.getenv("ADMIN_EMAIL")
    admin_password = os.getenv("ADMIN_PASSWORD")

    if not admin_email or not admin_password:
        print("Error: ADMIN_EMAIL and ADMIN_PASSWORD environment variables are required.")
        return

    db: Session = SessionLocal()
    try:
        existing_admin = db.query(User).filter(User.email == admin_email).first()
        if existing_admin:
            print(f"Administrator with email {admin_email} already exists.")
            return

        hashed_pwd = get_password_hash(admin_password)
        new_admin = User(
            email=admin_email,
            full_name="System Administrator",
            hashed_password=hashed_pwd,
            role="admin",
            is_active=True,
            is_verified=True
        )
        db.add(new_admin)
        db.commit()
        print(f"Success: Administrator account ({admin_email}) created securely.")
    finally:
        db.close()

if __name__ == "__main__":
    bootstrap_admin()
