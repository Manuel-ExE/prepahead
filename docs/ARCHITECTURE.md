# Architecture (current increment)

## Scope

The Flutter Android app delivers an offline-first student practice slice with resumable practice sessions, timed mock exams, syllabus coverage, student-defined JAMB goals, and local topic-performance summaries. Firebase services and the web admin dashboard are deliberately not configured in this increment.

## Data flow

1. The bundled `assets/questions.json` is parsed and validated before startup synchronization.
2. `StudyRepository.syncBundledQuestions` inserts question IDs that are not already stored. Existing rows are left unchanged so saved attempts retain their original question and answer key; content corrections must use a new stable ID.
3. The versioned `AppSettings` table records whether the one-time welcome has been completed.
4. `availableSubjects` derives names and question counts from locally stored questions; the subject picker searches this actual catalogue.
5. `StudyRepository.startSession` creates either a mixed session or one filtered to the chosen subject/topic. Session creation is transactionally rejected while any in-progress session exists.
6. Timed mock sessions persist an absolute wall-clock deadline in SQLite. The UI recalculates remaining time from that deadline after a process restart or app resume.
7. The ordered question references for a session are inserted in a SQLite transaction.
8. `saveAnswer` upserts each answer locally as the student selects an option, then updates the session's last-modified timestamp. Timed answers are rejected after the persisted deadline.
9. The active session index is persisted before navigation, so reopening the app can resume an in-progress session.
10. Results are calculated from persisted answer values; unknown/unanswered values are not counted as correct.
11. Student goals (exam date, preferred score, school choice) and self-rated topic confidence are stored as local `AppSettings` values; they are never sent to a service.
12. Home XP is derived from correct saved answers, completed sessions, and topics the student marks as understood. The study streak is derived from answer activity dates, so no additional profile or activity table is required.

## Local schema

- `Questions`: stable question ID, subject/topic, text, options JSON, answer key, explanation, and provenance label.
- `StudySessions`: start/update timestamps, current index, status, mode, and optional timed-exam deadline.
- `SessionQuestions`: stable ordered snapshot of question IDs used by a session.
- `SessionAnswers`: one upsertable answer per session/question.
- `AppSettings`: local key/value state for welcome completion, student goals, and the topic-confidence checklist.

Schema version 3 adds timed-session mode and deadline fields. Version 2 added `AppSettings`; migrations from earlier versions preserve question rows and attempt history while adding the required tables/columns.

Remote question-pack downloads and cloud sync are not implemented. Bundled pack additions are inserted on startup, while existing IDs are never overwritten or deleted. A correction or materially revised question must receive a new stable ID so prior attempts continue to refer to the content they originally used.

## Next architectural decisions

Before adding Firebase synchronization, specify an append-only event/idempotency model, local/cloud conflict policy, account migration behavior, first-admin provisioning, server-side publishing authorization, and data-deletion policy. Before supporting remotely managed packs, define explicit versioning, retirement, and history-preservation semantics.
