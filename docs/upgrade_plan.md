# SMARTLEARN AI — ADVANCED PROFESSIONAL UPGRADE PLAN

## Mission Overview
Upgrade the existing SmartLearn AI into an advanced, beautiful, professional, intelligent, reliable, and fully functional Ethiopian educational platform.

---

## Phase A: Workspace Inspection, Architecture Audit & Problem Identification [COMPLETED]
- [x] Inspect existing workspace, Flutter screens, backend services, database models, and dependencies.
- [x] Verify toolchains: Flutter 3.47.8, Dart 3.13.7, Python 3.11.9, PostgreSQL 18 with local SQLite fallback.
- [x] Identify critical defects and limitations:
  1. **Authentication UI**: Unprofessional account switcher modal, hardcoded 'password123', debug IP configuration dialogs exposed to users, toggle blocking manual typing.
  2. **Role Segregation**: Public registration lacked clear student/teacher separation, and role-based redirect was incomplete (all users sent to Student `MainScaffold`).
  3. **Backend IP Exposure**: Frontend displayed `192.168.3.14`, `127.0.0.1`, `192.168.3.13` directly in the UI.
  4. **Ethiopian Curriculum**: Flat and incomplete catalog without Grade 9-12 stream structures (Natural/Social) or university department/faculty/course hierarchies.
  5. **YouTube Player**: Embedded player had iframe sizing and webview configuration issues on mobile.
  6. **AI Tutor**: Static mock responses without live multi-provider connectivity (Gemini/OpenAI/Claude), real online search, or multi-lingual support (English, Amharic, Afaan Oromo, Tigrinya).
  7. **GPA Calculator**: Incomplete calculation logic for target CGPA and What-If projections.
  8. **Study Planner & Progress**: Tracking did not consistently persist lesson/video/PDF progress across sessions.
  9. **External AI Tools Center**: Missing dedicated hub for ChatGPT, Claude, Perplexity, WolframAlpha, etc.
- [x] Create git backup branch: `backup-before-upgrade`.

---

## Phase B: Complete Authentication UI Redesign & Secure Role-Based Dashboards
- [ ] **Splash Screen**: Animated SmartLearn AI logo, smooth gradient background, fluid loading indicator, safe async navigation without orphaned timers.
- [ ] **Welcome Screen**: Modern educational presentation, animated hero elements, clean typography, login/register navigation.
- [ ] **Login Screen**:
  - Remove all backend IP / server dialogs from user view.
  - Remove quick login chips with hardcoded credentials and typing toggles.
  - Beautiful Material Design 3 interface with email/username, password visibility toggle, remember me, forgot password, animated submit button.
  - Light and dark theme support with smooth transitions and keyboard-friendly layout.
- [ ] **Registration Screen**:
  - Exactly TWO public roles: **Student** and **Teacher** (Admin strictly hidden from UI).
  - Dynamic role-specific fields:
    - Student: Grade/Academic level, School/University, Department/Stream, Academic Year.
    - Teacher: Institution, Department/Subject Specialization, Qualifications.
  - Password strength indicator, client-side validation, terms agreement.
- [ ] **Admin Security & Bootstrap**:
  - Strict backend API enforcement: Reject any public registration attempting `role == "admin"`.
  - Secure CLI/environment bootstrap script for Administrator provisioning using `ADMIN_EMAIL` and `ADMIN_PASSWORD`.
- [ ] **Role-Based Routing**:
  - Role-driven navigation on authentication:
    - `student` -> Personalized Student Dashboard (`MainScaffold`).
    - `teacher` -> Dedicated Teacher Dashboard (`TeacherDashboardScreen`).
    - `admin` -> Protected Administrator Console (`AdminDashboardScreen`).

---

## Phase C: Ethiopian Curriculum Architecture & University Catalogs
- [ ] Grades 9 & 10: Official Ethiopian Ministry of Education subject catalog.
- [ ] Grades 11 & 12: Natural Science and Social Science stream subject specializations.
- [ ] University / College: Hierarchical structure supporting Institutions, Colleges/Faculties, Departments, Programs, Academic Years, Semesters, and Courses with credit hours and prerequisites.
- [ ] Import and seed representative curriculum data with verification status.

---

## Phase D: Large Educational Resource Library & YouTube Player Overhaul
- [ ] Expand resource metadata: Title, Author, Subject, Grade/Program, Resource Type (Textbook, Video, Lecture Note, Past Exam), Language, Verification status.
- [ ] Overhaul YouTube video player with robust URL/ID extraction, loading states, error fallback, fullscreen controls, and completion percentage tracking.
- [ ] PDF reader enhancements with bookmarking, page progress, and study notes.

---

## Phase E: Real Multi-Provider AI Tutor & Online Search Grounding
- [ ] Multi-provider backend architecture (Google Gemini, OpenAI GPT, Anthropic Claude, with local mock fallback).
- [ ] Integration of live search provider or search fallback with clear citation metadata.
- [ ] Multilingual academic tutoring: English, Amharic, Afaan Oromo, Tigrinya.
- [ ] Explanation level adaptation: Beginner, Intermediate, Advanced.
- [ ] AI Question Solver with step-by-step breakdown and equation rendering.

---

## Phase F: AI Tools Center (External AI Ecosystem)
- [ ] Dedicated UI screen showcasing premier educational AI tools: ChatGPT, Gemini, Claude, Perplexity, Poe, NotebookLM, WolframAlpha, Photomath, Microsoft Copilot.
- [ ] Deep-link and browser launching via `url_launcher` with search and categorization.

---

## Phase G: Persistent Learning Progress, GPA Calculator & Study Planner
- [ ] Robust progress tracking persisting lesson completion, video watch time, and PDF page counts in PostgreSQL.
- [ ] Advanced credit-weighted GPA & CGPA Calculator with customizable grading scales, Target CGPA What-If calculator.
- [ ] Comprehensive Study Planner with daily/weekly timelines, Pomodoro timer, and AI study plan generation.

---

## Phase H: AI Study Summaries, Flashcards & Assessments
- [ ] Automatic summary generation from course materials (Key concepts, formulas, MCQs).
- [ ] Spaced repetition flashcards with SM-2 algorithm.
- [ ] Interactive quiz and exam taking system with server-side grading.

---

## Phase I: Security Hardening & Backend Migrations
- [ ] Argon2/PBKDF2 password hashing verification.
- [ ] JWT access & refresh token rotation.
- [ ] Rate limiting, CORS tightening, and API input validation.
- [ ] Database schema migrations and index optimization.

---

## Phase J: Final Testing, UI Polish & Documentation
- [ ] Flutter analyze and automated widget tests.
- [ ] Backend pytest suite passing 100%.
- [ ] Android APK build verification.
- [ ] Final documentation update in `docs/progress.md`.
