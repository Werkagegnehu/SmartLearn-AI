# SmartLearn AI - Database Schema Design

The database is built on PostgreSQL 18 with `pgvector` extension enabled for semantic search and RAG embeddings.

## Core Entities & Tables

1. **Users & Roles**: `users`, `roles`, `user_preferences`, `audit_logs`
2. **Courses & Learning**: `course_categories`, `courses`, `modules`, `lessons`, `enrollments`, `lesson_progress`, `videos`, `bookmarks`
3. **Documents & RAG**: `documents`, `document_chunks`, `document_embeddings` (vector fields via `pgvector`)
4. **Quizzes & Exams**: `quizzes`, `quiz_questions`, `quiz_options`, `quiz_attempts`, `quiz_answers`, `assignments`, `assignment_submissions`
5. **Academic & GPA**: `academic_semesters`, `grades`, `gpa_history`
6. **AI Assistant & Conversations**: `conversations`, `ai_messages`, `ai_provider_configs`, `ai_usage_logs`
7. **Personalization & Study**: `recommendations`, `study_plans`, `study_tasks`, `flashcard_decks`, `flashcards`, `flashcard_reviews`, `achievements`, `notifications`
