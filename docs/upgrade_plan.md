# SmartLearn AI - Advanced Professional Upgrade Plan

## PHASE A: Inspection & Planning
- **Goal:** Inspect current architecture, identify broken/limited features (e.g. YouTube playback, fake progress, insecure admin registration), and formulate an upgrade roadmap.
- **Status:** COMPLETED. This document serves as the master plan for the upgrade.

## PHASE B: Authentication UI Redesign & Secure Role-Based Auth
- **Goal:** Redesign Welcome, Login, and Registration screens with premium UI (Material 3). 
- **Security:** Restrict public registration to only `student` and `teacher`.
- **Bootstrap:** Create a secure backend script/process to provision the initial `admin` account using environment variables (`ADMIN_EMAIL`, `ADMIN_PASSWORD`), removing any UI access to admin creation.

## PHASE C: Ethiopian Curriculum & University Catalogs
- **Goal:** Implement structured data models for Grades 9-12 and University programs matching Ethiopian contexts (Natural Science, Social Science, specific university departments).
- **Architecture:** Expand the database schema to support these deep academic categorizations.

## PHASE D: Advanced Resource Library & YouTube Fix
- **Goal:** Overhaul the digital library to handle 100+ resources per subject, fixing the YouTube player embedding, adding fullscreen support and tracking actual completion metrics.

## PHASE E: AI Tutor Evolution (Online Search & Citations)
- **Goal:** Integrate real search tools to ground the AI answers, cite sources properly, and implement specialized logic for Math/Physics equations and image-based (OCR) questions.

## PHASE F: AI Tools Center
- **Goal:** Create an "External AI Tools" center in the app linking to services like ChatGPT, Perplexity, and Photomath via deep links/web links, clearly separated from the internal AI Tutor.

## PHASE G: Progress Tracking & Advanced GPA Calculator
- **Goal:** Fix the dummy progress tracking to rely 100% on the PostgreSQL backend. Rebuild the GPA and CGPA calculators to support configurable credit-weighted systems and What-If target planning.

## PHASE H: Study Planner, AI Summaries & Assessments
- **Goal:** Allow the AI to generate flashcards and summaries from PDFs/lessons. Complete the SM-2 Spaced Repetition flashcards and professional quiz taking UI.

## PHASE I & J: Security, Database Optimization, Testing & Polish
- **Goal:** Finalize migrations, audit API security (CORS, Rate Limiting), polish the entire UI, and execute full end-to-end testing before the Android APK build.
