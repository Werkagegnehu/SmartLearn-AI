# SmartLearn AI - How to Run

SmartLearn AI is designed as a modern two-tier architecture: a Python FastAPI Backend and a Flutter Mobile Application. 

Follow these steps to run the application locally:

---

## 1. Start the FastAPI Backend

The backend provides all REST APIs, authentication (JWT/Argon2), database connectivity (PostgreSQL 18), and AI Multi-Provider inference.

### Step 1: Open Terminal
Navigate to the `backend/` directory of the project:
```bash
cd backend
```

### Step 2: Set up the Python Virtual Environment
We use a virtual environment to keep dependencies isolated.
```bash
# On Windows
python -m venv venv
venv\Scripts\activate

# On Mac/Linux
python3 -m venv venv
source venv/bin/activate
```

### Step 3: Configure Environment Variables
1. Ensure the `backend/.env` file is present (you can copy from `backend/.env.example`).
2. Make sure your PostgreSQL database url is set properly: `DATABASE_URL=postgresql://postgres:postgres@localhost:5432/smartlearn_ai`
3. Optional: Add real API keys for OpenAI, Gemini, or Claude. If you omit them, the system falls back to the **MockAiProvider** seamlessly for testing.

### Step 4: Run Migrations (Optional)
If you are connected to a running PostgreSQL 18 instance, apply the schema migrations:
```bash
alembic upgrade head
```
*(Note: If you run tests via pytest, SQLite in-memory databases are used automatically).*

### Step 5: Start the Server
Start the Uvicorn ASGI server with live-reloading enabled:
```bash
uvicorn app.main:app --reload --port 8000
```
> The API will be accessible at: `http://localhost:8000`
> The interactive Swagger UI Documentation will be at: `http://localhost:8000/api/v1/docs`

---

## 2. Start the Flutter Mobile Application

The frontend uses Flutter (Dart), Riverpod for State Management, and Material 3 Design.

### Step 1: Open Terminal
Navigate to the root directory of the project (where `pubspec.yaml` is located):
```bash
cd ..
```
*(Or stay in the project root if you opened a new terminal).*

### Step 2: Fetch Dependencies
Download all Dart packages:
```bash
flutter pub get
```

### Step 3: Run the App
Launch the app on an active Android Emulator, iOS Simulator, or connected physical device:
```bash
flutter run
```

### Important Networking Note for Android Emulators:
The Flutter `ApiClient` is configured to point to `http://10.0.2.2:8000/api/v1` by default. `10.0.2.2` is the special alias to your host machine's loopback interface (localhost) inside Android emulators.
- **If running on an iOS Simulator:** Change the `baseUrl` in `lib/core/network/api_client.dart` to `http://localhost:8000/api/v1`.
- **If running on a physical device:** Change the `baseUrl` to your computer's local Wi-Fi IP address (e.g., `http://192.168.1.100:8000/api/v1`).

---

## 3. Verify Functionality (Testing)

### Run Backend Pytest Suite
In the `backend/` directory, while your virtual environment is active:
```bash
python -m pytest tests/
```
*This validates Auth, Courses, Documents, Quizzes, RAG, and GPA calculation models.*

### Run Flutter Static Analysis & Widget Tests
In the project root directory:
```bash
flutter analyze
flutter test
```
