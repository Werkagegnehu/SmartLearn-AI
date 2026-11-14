import os
import sys
import argparse
from dotenv import load_dotenv
from sqlalchemy.orm import Session

# Load environment variables
load_dotenv()

# Add the project root to sys.path
sys.path.append(os.path.dirname(os.path.abspath(__file__)))

from app.database.session import SessionLocal
from app.models.user import User
from app.services.security import get_password_hash

def bootstrap_admin(email: str = None, password: str = None):
    admin_email = email or os.getenv("ADMIN_EMAIL")
    admin_password = password or os.getenv("ADMIN_PASSWORD")

    # If running non-interactively without CLI args, check feature toggle
    if not email and not password:
        is_enabled = os.getenv("ADMIN_INITIAL_SETUP_ENABLED", "false").lower() == "true"
        if not is_enabled:
            print("[SECURITY BLOCK] Admin bootstrap via env is disabled. Set ADMIN_INITIAL_SETUP_ENABLED=true or pass arguments via CLI.")
            return

    if not admin_email or not admin_password:
        print("[ERROR] Administrator email and password are required.")
        return

    if len(admin_password) < 8:
        print("[SECURITY ERROR] Administrator password must be at least 8 characters.")
        return

    db: Session = SessionLocal()
    try:
        existing_admin = db.query(User).filter(User.email == admin_email).first()
        if existing_admin:
            if existing_admin.role != "admin":
                print(f"[NOTICE] Elevating existing user '{admin_email}' to administrator role.")
                existing_admin.role = "admin"
                existing_admin.hashed_password = get_password_hash(admin_password)
                existing_admin.is_active = True
                existing_admin.is_verified = True
                db.commit()
                print(f"[SUCCESS] Account '{admin_email}' updated to Administrator.")
            else:
                print(f"[INFO] Administrator account '{admin_email}' already exists. Updating password.")
                existing_admin.hashed_password = get_password_hash(admin_password)
                db.commit()
                print("[SUCCESS] Administrator credentials updated.")
            return

        hashed_pwd = get_password_hash(admin_password)
        new_admin = User(
            email=admin_email,
            full_name="System Administrator",
            hashed_password=hashed_pwd,
            role="admin",
            education_level="Operations",
            grade_or_year="Staff",
            department="SmartLearn Systems",
            is_active=True,
            is_verified=True
        )
        db.add(new_admin)
        db.commit()
        print(f"[SUCCESS] Administrator account ({admin_email}) created securely.")
    finally:
        db.close()

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="SmartLearn AI - Secure Administrator Account Provisioning CLI")
    parser.add_argument("--email", help="Administrator email address")
    parser.add_argument("--password", help="Administrator password (min 8 chars)")
    args = parser.parse_args()

    bootstrap_admin(email=args.email, password=args.password)
