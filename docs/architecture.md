# SmartLearn AI - Architecture Overview

SmartLearn AI is an intelligent personalized learning and academic management system built with a clean, robust, and scalable architecture.

## 1. System Components

```
+-------------------------------------------------------------+
|                     Flutter Mobile App                      |
| (Clean Architecture, Riverpod, GoRouter, Dio, Local SQLite) |
+------------------------------+------------------------------+
                               | REST / WebSocket API
                               v
+-------------------------------------------------------------+
|                   FastAPI Backend Server                    |
|       (Python, Pydantic, SQLAlchemy 2.x, JWT, Alembic)      |
+--------------+------------------------------+---------------+
               |                              |
               v                              v
+------------------------------+    +-------------------------+
| PostgreSQL 18 + pgvector     |    | External AI Providers   |
| (Relational Data & Vectors)  |    | (OpenAI, Gemini, Claude)|
+------------------------------+    +-------------------------+
```

## 2. Frontend Architecture (Flutter)
- **Feature-first / Clean Architecture**: Organized by business domain (`auth`, `courses`, `ai_tutor`, `quizzes`, `library`, etc.).
- **State Management**: Riverpod for reactive state management and dependency injection.
- **Routing**: GoRouter for declarative routing and nested navigation.
- **Networking**: Dio client with interceptors for JWT token refresh and error handling.
- **Local Storage**: Secure Storage for tokens and SQLite/Hive for offline caching.
- **Design System**: Material Design 3 supporting Light, Dark, and System themes, with robust design tokens.
- **Localization**: Full support for English, Amharic, Afaan Oromo, and Tigrinya via `gen-l10n`.

## 3. Backend Architecture (FastAPI)
- **API Layer (`app/api/`)**: RESTful routers adhering to `/api/v1` versioning.
- **Service Layer (`app/services/`)**: Core business logic, quiz grading, RAG orchestration, recommendation rules, and GPA calculations.
- **AI & RAG Layer (`app/ai/`, `app/rag/`)**: Unified provider abstraction (OpenAI, Gemini, Claude) and pgvector semantic search retrieval.
- **Database Layer (`app/database/`, `app/models/`, `app/schemas/`)**: SQLAlchemy 2.x ORM models, Pydantic validation schemas, and Alembic migrations.
