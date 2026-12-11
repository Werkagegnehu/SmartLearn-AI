# SmartLearn AI

SmartLearn AI is a full-stack **Ethiopian curriculum learning, AI tutoring, academic calculation, assessment, and real-time communication platform** built with **Flutter** (Android, iOS, Web, Windows) and **FastAPI** + **PostgreSQL 18** (with automatic local SQLite fallback).

It supports three distinct user roles (**Student**, **Teacher**, **Admin**), adaptive **Light / Dark / System** themes, and four languages (**English**, **Amharic / አማርኛ**, **Afaan Oromo**, and **Tigrinya / ትግርኛ**).

---

## Table of Contents

1. [Project Structure](#1-project-structure)
2. [Navigation Map — Where to Find Every Menu](#2-navigation-map--where-to-find-every-menu)
   - [Authentication & Onboarding](#authentication--onboarding)
   - [Student Navigation](#student-navigation)
   - [Teacher Navigation](#teacher-navigation)
   - [Admin Navigation](#admin-navigation)
3. [Core Functionality & How to Use](#3-core-functionality--how-to-use)
4. [Backend API Overview](#4-backend-api-overview)
5. [How to Run the Application](#5-how-to-run-the-application)
6. [Testing & Verification](#6-testing--verification)

---

## 1. Project Structure

```text
smartlearn_ai/
├── assets/
│   ├── icons/                      # App icons (including 1024x1024 SmartLearn AI master icon)
│   └── images/                     # Dashboard illustrations, badges & fallback avatars
├── lib/                            # Flutter Frontend (Dart + Riverpod)
│   ├── main.dart                   # App entry point, role routing, localization & theme setup
│   ├── core/
│   │   ├── constants/              # Color tokens & app-wide constants
│   │   ├── localization/           # English, Amharic (am), Afaan Oromo (om), Tigrinya (ti)
│   │   ├── network/                # Dio ApiClient (LAN auto-detect, USB adb reverse, JWT refresh)
│   │   ├── storage/                # SecureStorage & local preferences
│   │   ├── theme/                  # Light/Dark/System theme & color presets
│   │   ├── utils/                  # YouTube URL parsers & helpers
│   │   └── widgets/                # Reusable UI widgets (AppLogo, SmartUserAvatar, GradientCard)
│   └── features/
│       ├── main_scaffold.dart      # Student 5-tab bottom navigation, message banners & call listener
│       ├── academic/               # High School, Preparatory, University GPA & Target Calculator
│       ├── admin/                  # Admin Control Panel (Approvals, Courses, Users, Audit Logs)
│       ├── ai_tutor/               # AI Tutor chat, PhotoMath solver & AI Apps directory
│       ├── analytics/              # Study hours, GPA & XP learning analytics
│       ├── auth/                   # Welcome, Login, Student/Teacher Register, Google SSO, Verification
│       ├── calls/                  # Incoming/Active WebRTC audio & video call screens
│       ├── courses/                # Course catalog & enrollment views
│       ├── curriculum/             # Ethiopian Curriculum (Grade 9–12 & University), units & lessons
│       ├── dashboard/              # Student Home Dashboard & Side Navigation Drawer
│       ├── groups/                 # Private Study Groups (create, invite codes, group chat & calls)
│       ├── library/                # Textbooks, In-App PDF reader, Edu App Store, Offline Books, OER
│       ├── messages/               # Direct messaging, Find & Connect (@username, QR), WebSocket chat
│       ├── planner/                # Study Planner (To-Do Tasks, Flashcard Decks, Pomodoro Focus)
│       ├── profile/                # Profile overview, Stats, Achievements, Shortcuts & Settings
│       ├── quizzes/                # Student quizzes & Teacher AI Quiz Builder / Grading Queue
│       ├── teacher/                # Teacher Verification Portal & Instructor Console
│       └── videos/                 # Curriculum Video Lessons & Admin Video Manager
├── backend/                        # FastAPI Backend (Python + SQLAlchemy + Pydantic)
│   ├── app/
│   │   ├── main.py                 # FastAPI app, startup migrations & curriculum/default data seeding
│   │   ├── core/config.py          # Environment config (DB, JWT, OAuth, SMTP/Resend, AI, WebRTC)
│   │   ├── database/               # Session engine (PostgreSQL + SQLite fallback), init_db & migrations
│   │   ├── api/v1/api.py           # Main v1 API router mounting all 18 endpoint modules
│   │   ├── api/v1/endpoints/       # Route handlers (auth, academic, curriculum, messages, admin, etc.)
│   │   ├── models/                 # SQLAlchemy ORM models
│   │   ├── schemas/                # Pydantic request/response schemas
│   │   ├── services/               # Business logic, GPA calculator, RAG, seeds, WebSockets, email
│   │   ├── ai/ & rag/              # Multi-provider AI routing & vector/document retrieval
│   │   └── storage/ & uploads/     # Uploaded textbooks & protected verification documents
│   ├── migrations/                 # Alembic database migrations
│   ├── tests/                      # Pytest backend test suites (19 test modules)
│   └── requirements.txt            # Python dependencies
├── docs/                           # Architecture, API, Database & Setup guides
├── test/                           # Flutter unit & widget tests
├── start_all.bat / start_all.ps1   # Launch Backend + Flutter Web (Edge) on Windows
├── run_on_phone.bat                # Launch Backend + deploy via USB ADB to Android phone
├── build_apk.bat                   # Build Android debug APK (`build/app/outputs/flutter-apk/app-debug.apk`)
└── generate_icon.py                # Generates SmartLearn AI app icons for Flutter, Android, iOS, Web & Windows
```

---

## 2. Navigation Map — Where to Find Every Menu

After signing in (`lib/main.dart`), `SmartLearnApp` automatically opens the home experience matching your account role (`student`, `teacher`, or `admin`).

### Authentication & Onboarding
* **`SplashScreen` → `WelcomeScreen`**: Landing screen with language selector (`English`, `አማርኛ`, `Afaan Oromo`, `ትግርኛ`), **Login**, **Create Account**, and **Continue with Google**.
* **`LoginScreen`**: Email/password sign-in, Google Sign-In (with account-linking verification if needed), and 2-step **Forgot Password**.
* **`RegisterScreen`**: Switch between **Student** and **Teacher** registration:
  * **Student**: Select Education Level (`Grade 9`, `Grade 10`, `Grade 11`, `Grade 12`, `University`), Stream/Department, and Academic Year.
  * **Teacher**: Enter `@username`, phone, institution, **Department / Subject Specialization** (expanded subject/department list plus **Other** to type a custom specialization), qualification, professional title, teaching experience, bio, and optional verification documents (CV / Degree / ID).

---

### Student Navigation

Students land in `MainScaffold` (`lib/features/main_scaffold.dart`), which provides **four main navigation surfaces**:

#### A. Bottom Navigation Bar (`MainScaffold`)
Always visible at the bottom of the screen:
1. **Home** (`DashboardScreen`) — Daily greeting, streak badge, `Start Learning` banner, Quick Learning Hub grid, performance stats, continue learning, pending quizzes, and study groups.
2. **AI Tutor** (`AiTutorScreen`) — Contains **3 top tabs**:
   * **AI Tutor**: Multi-model AI chat with file/image attachment support.
   * **PhotoMath**: Camera/gallery photo problem solver (`PhotoMathSolverView`).
   * **AI Apps**: Curated Educational AI Apps directory (`AiDirectoryScreen`).
3. **Messages** (`MessagesScreen`) — Inbox tabs (`All`, `Unread`, `Students`, `Teachers`, `Requests`, `Archived`), **Find & Connect** (`+`/search icon → search by `@username`, invite link/QR, name, or directory), and **Study Groups** shortcut.
4. **Quizzes** (`QuizzesHubScreen`) — Student tabs: **Available** and **My Attempts** (plus search & status filters).
5. **Profile** (`ProfileScreen`) — Profile photo, stats, academic summary, achievements, quick tool chips, and settings.

#### B. Side Navigation Drawer (Hamburger Menu)
Tap the **☰ Menu icon** at the top-left of the **Home (`DashboardScreen`)** header to open the slide-out drawer:
* **Ethiopian Curriculum** → `CurriculumScreen`
* **AI Tutor** → `AiTutorScreen`
* **Video Lessons** → `VideosScreen`
* **GPA / Academic Calculator** → `AcademicCalculatorScreen` (via `GpaCalculatorScreen` alias)
* **Learning Analytics** → `AnalyticsScreen`
* **Private Study Groups** → `StudyGroupsScreen`
* **Quizzes & Assessments** → `QuizzesHubScreen`
* **Digital Library** → `LibraryScreen`
* **Footer**: Quick **Language** dropdown (`en`, `am`, `om`, `ti`) & **Sign Out** button.

#### C. Home Dashboard Quick Cards (`DashboardScreen`)
Directly on the Home scroll view:
* **Gold `Start Learning` Banner** → Opens `CurriculumScreen` (Ethiopian Curriculum Grade/Stream browser).
* **⚡ Quick Learning Hub** (header shortcuts: **AI Tutor** pill & **View All** → `CoursesScreen`):
  * **Continue Learning** → `CurriculumScreen`
  * **Join Class** → `StudyGroupsScreen`
  * **Open Messages** → `MessagesScreen`
  * **Take Quiz** → `QuizzesHubScreen`
  * **Open Library** → `LibraryScreen`
  * **View Progress** → `AnalyticsScreen`

#### D. Profile Screen Tools & Settings (`ProfileScreen`)
Scroll down inside the **Profile** tab:
* **Stats Row**: Tapping **GPA**, **Study Time**, or **Streak** opens the **Academic Calculator** or **Learning Analytics**.
* **Academic Info Quick Chips**: `GPA Calculator`, `Analytics`, `Study Planner` (To-Do Tasks + Flashcards + Pomodoro), and `Video Lessons`.
* **Settings & Preferences**:
  * **Account & Security**: Password update & account status.
  * **Language**: Switch between English, Amharic, Afaan Oromo, and Tigrinya.
  * **Appearance**: Light / Dark / System mode and accent color presets.
  * **Notifications**: Toggle study reminders, quiz alerts, and message notifications.
  * **Privacy & Data**: Control profile visibility (`Public`, `Students Only`, `Private`), discovery options, or delete account.

---

### Teacher Navigation

Teachers land on `TeacherDashboardScreen` (`lib/features/teacher/presentation/teacher_dashboard_screen.dart`) with a **5-tab Bottom Navigation Bar**:
1. **Home**:
   * Before admin approval (`PENDING` / `REJECTED`): Shows **Teacher Verification Portal** with status badge, profile editing, protected credential upload (CV, Degree, ID), and resubmission tools.
   * After approval (`APPROVED`): Unlocks **Instructor Console** showing teaching analytics (**Courses**, **Students**, **Groups**, **To Grade**), quick actions (**Manage Study Groups**, **AI Quizzes & Grading**, **Request Course Assignment**), and **Upcoming Live Sessions**.
2. **Courses**: View Admin-assigned courses, inspect enrolled students (start direct chat or audio/video call), submit course assignment requests, or report content issues.
3. **Messages**: Opens `MessagesScreen` to chat with students and fellow teachers, search by `@username`, or manage study groups.
4. **Quizzes**: Opens `QuizzesHubScreen` in **Instructor Mode** with **3 tabs** (`Manage Quizzes`, `Grading Queue`, `Student View`) plus the **`AI / Create Quiz`** floating button (`TeacherQuizBuilderScreen`).
5. **Profile**: Opens `ProfileScreen` (also provides an `Instructor Studio` shortcut chip).

*Top App Bar (on Home/Courses)*: Notifications Center sheet, Refresh, and Sign Out.

---

### Admin Navigation

Admins land on `AdminDashboardScreen` (`lib/features/admin/presentation/admin_dashboard_screen.dart`), organized with a **5-tab top TabBar**:
1. **Overview**:
   * Live platform metrics (`Students`, `Approved Teachers`, `Pending Teachers`, `Published Courses`, `Videos`, `Library Books`, `Study Groups`, `Open Reports`).
   * Management entry cards:
     * **Ethiopian Curriculum Manager** (`AdminCurriculumManagerScreen`) — Configure Grades 9–12, streams, subjects, units, lessons, PDFs, coverage reports & bulk imports.
     * **Import Curriculum & Books** (`AdminLibraryManagerScreen`) — Upload PDFs, add verified URLs, manage textbook collections & sources.
     * **Education App Store Catalog** (`AdminLibraryManagerScreen` tab 5) — Manage educational apps.
     * **Video Lessons Manager** (`AdminVideoManagerScreen`) — Add, edit, publish, soft-delete, and restore YouTube/video lessons.
     * **Backend & Video Server Connection** — View active API URL, auto-detect server, test connectivity, or set a custom LAN IP / HTTPS URL.
   * **AI Provider Configuration** status list (`OpenAI`, `Gemini`, `Anthropic`, etc.).
2. **Approvals**:
   * Filter teacher verification applications by `PENDING`, `REJECTED`, `APPROVED`, or `ALL`.
   * Tap **`View All Info`** on any teacher card to inspect complete registration details (email, phone, `@username`, institution, department/specialization, qualification, bio, teaching goals, and downloadable verification documents) before clicking **Approve** or **Reject**.
   * Review & decide **Course Assignment Requests** from teachers.
3. **Courses**: Create, publish/unpublish, edit, soft-delete, restore, and assign teachers to courses.
4. **Users & Reports**: Filter users by role (`all`, `student`, `teacher`, `admin`), suspend/unsuspend, restore soft-deleted users, and review moderation reports.
5. **Audit Logs**: View chronological administrative action audit trails.

*Top App Bar*: **Broadcast Notification**, **Refresh**, and **Sign Out**.

---

## 3. Core Functionality & How to Use

### A. Ethiopian Curriculum ("Start Learning")
* **Where**: Home → Gold **`Start Learning`** banner (or Drawer → **Ethiopian Curriculum**).
* **How to Use**:
  1. Select grade (**Grade 9**, **Grade 10**, **Grade 11**, **Grade 12**, or **University**).
  2. Grades 9–10 display general subjects directly; Grades 11–12 prompt for **Natural Science** or **Social Science** stream (including configured common subjects).
  3. Open any subject card to inspect its **Units**, **Lessons**, **Textbooks/PDFs**, **Video Lessons**, and **Quizzes**.
  4. Study materials, read PDFs in-app, watch lessons, and save your learning progress so you can resume via **Continue Learning**.

### B. Academic Calculator (Grades 9–12 & University GPA)
* **Where**: Drawer / Profile → **GPA Calculator** (`AcademicCalculatorScreen`).
* **How to Use**:
  1. Pick your level: **High School (Grade 9–10)**, **Preparatory School (Grade 11–12)**, or **University / College**.
  2. For **Grades 9–12** (`SchoolGradingScreen`): select grade (and stream for Grades 11–12), choose a subject, enter completed/upcoming assessments (`assignment`, `quiz`, `test`, `practical`, `midterm`, `final_exam`, `custom`) with max marks & weights, optionally enter a **Target %** to see the required average on remaining assessments, and click **Calculate Result** or **Save**.
  3. For **University / College** (`UniversityGpaScreen`): browse Institution → Faculty → Department → Academic Year → Semester (or enter courses manually), calculate credit-weighted **Semester GPA / CGPA**, and use the **GPA Target Planner**.
  4. Open **Academic Records** (`AcademicRecordsScreen`) to review saved calculations, archive records, or export PDF reports.

### C. Digital Library, Offline PDF Reader & Video Lessons
* **Where**: Home Quick Hub → **Open Library** / Drawer → **Digital Library** (`LibraryScreen`) or **Video Lessons** (`VideosScreen`).
* **How to Use**:
  * Browse **Education App Store** apps (filtered by All, Installed, Favorites, Recent, and 7 category folders).
  * Explore curriculum textbooks, **Online Resources** (Ethiopian & OER sources), **Downloaded Books** (offline access), and **Favorites & Reading History**.
  * Open authorized PDFs directly inside the in-app **PDF Reader** (`PdfReaderScreen`) with page navigation, zoom, search, bookmarks, and resume-last-page support.
  * Watch grade- and subject-aligned lessons in **Videos** (`VideosScreen` / `VideoPlayerScreen`) with an **Ask AI** handoff.

### D. AI Tutor & PhotoMath
* **Where**: Bottom Navigation → **AI Tutor** (or Home Quick Hub → **AI Tutor** pill).
* **How to Use**:
  * **AI Tutor Tab**: Switch models (`OpenRouter GPT-4o`, `Claude 3.5`, `DeepSeek R1`, `GPT-4o-Mini`), attach PDFs/documents/images (`+` / paperclip / image buttons) for RAG-grounded Q&A, or start a new session.
  * **PhotoMath Tab**: Snap or pick an image of a math/science problem to receive step-by-step explanations.
  * **AI Apps Tab**: Browse and launch installed external AI study assistants.

### E. Study Planner, Flashcards & Pomodoro Timer
* **Where**: Profile → **Study Planner** quick chip (`PlannerScreen`).
* **How to Use**:
  * **To-Do Tasks Tab**: Tap **New Task**, set priority (`Low`, `Medium`, `High`), and track completion.
  * **Flashcard Decks Tab**: Open any deck to flip through study cards in `FlashcardReviewScreen`.
  * **Pomodoro Focus Tab**: Choose `Focus Session` (25m), `Short Break` (5m), or `Long Break` (15m), start/pause/reset/skip, and track completed Pomodoros & focus minutes today.

### F. Real-Time Messaging, Username Connect & Study Groups
* **Where**: Bottom Navigation → **Messages** (`MessagesScreen`) or Home Quick Hub → **Join Class** / **Open Messages**.
* **How to Use**:
  * **Connect by Username / QR / Directory**: In `MessagesScreen`, tap the **Find & Connect** button (`FindConnectScreen`). Switch modes (`Teachers Directory`, `Students & Teachers`, `Exact @Username`, `Email / Phone`, or `My Students` for teachers), type `@username`, a partial name, or paste a `smartlearn://connect/@username` link, and tap **Connect**. Student↔Student, Teacher↔Teacher, and Teacher↔Student direct chats open immediately.
  * **Share Your Invite Link / QR**: Tap the **QR code** icon in **Find & Connect** to view/copy your `@username` and `smartlearn://connect/@username` invite QR.
  * **Private Study Groups**: Open **Study Groups** (`StudyGroupsScreen`). Teachers create groups and share **invite codes**; students tap **Join by Code** to join, chat in real time, share files, or join group audio/video calls (`calls/`).

### G. Teacher Approval Workflow (Admin Review)
1. A teacher signs up via **Register → Teacher** (selecting or typing their Department/Subject Specialization) and optionally uploads verification documents (CV, Degree, ID) during signup or inside the **Teacher Verification Portal**.
2. An Admin opens **Admin Control Panel → Approvals**, taps **`View All Info`** on the pending teacher card to review every detail and inspect uploaded documents, and then taps **Approve** (unlocking full Instructor Console tools) or **Reject** (providing a clear reason sent to the applicant).

---

## 4. Backend API Overview

All backend routes are mounted under `/api/v1` in `backend/app/api/v1/api.py` (interactive Swagger docs available at `http://localhost:8000/api/v1/docs`):

| Prefix | Domain |
| :--- | :--- |
| `/api/v1/auth` | Registration, email verification, password reset, JWT login/refresh, Google SSO |
| `/api/v1/teachers` | Teacher public/private profiles, protected document upload/download, dashboard |
| `/api/v1/admin` | Teacher approval/rejection & details, course/user governance, broadcasts, audit logs |
| `/api/v1/curriculum` | Ethiopian curriculum grades, streams, subjects, units, lessons, progress & coverage |
| `/api/v1/library` | Textbooks, PDFs, reading history/bookmarks, Edu App Store & source collections |
| `/api/v1/academic` | Grade 9–12 subject calculator, target planner, University GPA/CGPA & PDF exports |
| `/api/v1/messages` | Username lookup/invites, direct/group conversations, REST & WebSocket messaging |
| `/api/v1/groups` | Study group creation, invite codes, membership management & permissions |
| `/api/v1/calls` | WebRTC / LiveKit audio & video call signaling |
| `/api/v1/quizzes` | Quiz management, AI quiz generation, student attempts & manual/auto grading |
| `/api/v1/ai` & `/api/v1/rag` | Multi-provider AI tutoring chat, PhotoMath vision & vector/document RAG |
| `/api/v1/study` | Study planner tasks, flashcard decks & Pomodoro session support |
| `/api/v1/videos` | Curriculum YouTube/video lessons & admin video management |
| `/api/v1/analytics` | Student XP, streak, study time & progress summaries |
| `/api/v1/courses`, `/users`, `/documents` | Course catalogs, enrollments, user profiles & document indexing |

---

## 5. How to Run the Application

### Option 1: Quick Launch Scripts (Windows)
* **Run Backend + Web (Edge)**: Run `start_all.bat` or `start_all.ps1` from the repository root.
* **Run Backend + Deploy to Connected Android Phone**: Connect your phone with USB Debugging enabled and run `run_on_phone.bat` (auto-starts Uvicorn on `0.0.0.0:8000`, configures `adb reverse tcp:8000 tcp:8000`, and runs `flutter run`).
* **Build Debug APK**: Run `build_apk.bat` to generate `build/app/outputs/flutter-apk/app-debug.apk`.

### Option 2: Manual Setup

1. **Start the FastAPI Backend**:
   ```bash
   cd backend
   # Using bundled runtime (if present) or a Python virtual environment:
   # python -m venv venv && venv\Scripts\activate
   # pip install -r requirements.txt
   uvicorn app.main:app --host 0.0.0.0 --port 8000 --reload
   ```
   * Configure `backend/.env` for PostgreSQL (`DATABASE_URL`), email verification (`SMTP_*` / `RESEND_API_KEY`), and AI keys (`OPENAI_API_KEY`, `GEMINI_API_KEY`, `ANTHROPIC_API_KEY`). If PostgreSQL is unavailable locally, `backend/app/database/session.py` automatically falls back to local `smartlearn.db` (SQLite), and `app/main.py` seeds curriculum and default accounts on startup.
   * Local development seeded accounts (`backend/app/database/init_db.py`, password `password123`):
     * Student: `student@smartlearn.ai`
     * Teacher: `teacher@smartlearn.ai`
     * Admin: `admin@smartlearn.ai`

2. **Start the Flutter Frontend**:
   ```bash
   flutter pub get
   flutter run
   ```
   * **Networking (`lib/core/network/api_client.dart`)**: Supports `10.0.2.2:8000` (Android Emulator), `127.0.0.1:8000` (USB `adb reverse` / desktop), and configurable PC LAN IPs (editable directly in-app via Admin → *Backend & Video Server Connection*).

---

## 6. Testing & Verification

* **Backend (Pytest)**:
  ```bash
  cd backend
  python -m pytest tests/
  ```
* **Flutter (Analyze & Widget Tests)**:
  ```bash
  flutter analyze
  flutter test
  ```
