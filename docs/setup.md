# SmartLearn AI - Setup & Installation Guide

## Prerequisites
- Flutter SDK (>= 3.13.7)
- Python (>= 3.10)
- PostgreSQL (>= 18 with `pgvector` extension)

## 1. Backend Setup
1. Navigate to `backend/`:
   ```bash
   cd backend
   ```
2. Create Python virtual environment:
   ```bash
   python -m venv venv
   source venv/bin/activate  # On Windows: venv\Scripts\activate
   ```
3. Install dependencies:
   ```bash
   pip install -r requirements.txt
   ```
4. Configure environment variables (`.env` based on `.env.example`).
5. Run database migrations:
   ```bash
   alembic upgrade head
   ```
6. Run FastAPI server:
   ```bash
   uvicorn app.main:app --reload --port 8000
   ```

## 2. Mobile Frontend Setup
1. Navigate to root or `mobile/`:
   ```bash
   flutter pub get
   flutter run
   ```
