# Architecture (current increment)

## Scope

The repository currently delivers only an offline student practice slice. The Flutter app is the only executable application. Firebase services and the web admin dashboard are deliberately not configured in this increment.

## Data flow

1. `assets/questions.json` is parsed by `parseQuestionPack` before seeding.
2. `StudyRepository.seedQuestionsIfEmpty` inserts the demo questions only when the local question table is empty.
3. `StudyRepository.startSession` creates the session and its ordered question references in a SQLite transaction.
4. `saveAnswer` upserts each answer locally as the student selects an option; it then updates the session's last-modified timestamp.
5. The active session index is persisted before navigation, so reopening the app can resume the in-progress session.
6. Results are calculated from persisted answer values; unknown/unanswered values are not counted as correct.

## Local schema

- `Questions`: stable question ID, subject/topic, text, options JSON, answer key, explanation, and provenance label.
- `StudySessions`: start/update timestamps, current index, and status.
- `SessionQuestions`: stable ordered snapshot of question IDs used by a session.
- `SessionAnswers`: one upsertable answer per session/question.

Question-pack updates and remote sync are not implemented. Do not delete or rewrite question IDs once attempts depend on them; future pack revisions need an explicit migration and history-preservation policy.

## Next architectural decisions

Before adding Firebase synchronization, specify an append-only event/idempotency model, local/cloud conflict policy, account migration behavior, first-admin provisioning, server-side publishing authorization, and data-deletion policy. Before timed CBT, persist a wall-clock deadline/remaining-time basis rather than relying on an in-memory countdown.
