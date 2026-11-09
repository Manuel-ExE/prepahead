# Architecture (current increment)

## Scope

The Flutter Android app provides an offline-first student practice flow with resumable sessions, timed mock exams, syllabus coverage, student-defined JAMB goals, topic-performance summaries, streak rewards, recoverable authentication, private Firestore sync, and an optional Firebase weekly leaderboard.

## Data flow

1. The bundled `assets/questions.json` is parsed and validated before startup synchronization.
2. `StudyRepository.syncBundledQuestions` inserts question IDs that are not already stored. Existing question content and IDs are left unchanged so saved attempts retain their original question and answer key; canonical mapping metadata may be refreshed in place. Content corrections must use a new stable ID.
3. The versioned `AppSettings` table records welcome completion, JAMB goals, topic confidence, leaderboard opt-in and alias, pending opt-out deletion, and the student's best streak. No database schema migration is required for these additional key/value records.
4. `availableSubjects` derives names and question counts from locally stored questions; the subject picker searches this actual catalogue.
5. `StudyRepository.startSession` creates either a mixed session or one filtered to the chosen subject/topic. Session creation is transactionally rejected while any in-progress session exists.
6. Timed mock sessions persist an absolute wall-clock deadline in SQLite. The UI recalculates remaining time from that deadline after a process restart or app resume.
7. The ordered question references for a session are inserted in a SQLite transaction.
8. `saveAnswer` upserts each answer locally as the student selects an option, then updates the session's last-modified timestamp. Timed answers are rejected after the persisted deadline.
9. The active session index is persisted before navigation, so reopening the app can resume an in-progress session.
10. Results are calculated from persisted answer values; unknown/unanswered values are not counted as correct.
11. Student goals (exam date, preferred score, school choice), self-rated topic confidence, profile fields, sessions, and selected answers remain local first and are included in the private UID-scoped sync snapshot after recoverable authentication.
12. Lifetime XP is derived from correct saved answers, completed sessions, understood topics, and milestone bonuses. The best active-answer streak is persisted so previously earned rewards are not lost when a student misses a day. Weekly XP is derived locally from correct answers updated during the current Monday–Sunday week (10 XP each) and completed study sets with at least one answered question from that week (25 XP each); it excludes lifetime streak bonuses.
13. Firebase initialization is optional and uses four compile-time app identifiers. If values are absent or initialization fails, the app continues offline. App Check activates Play Integrity in non-debug Android builds and the debug provider in debug builds. Firebase Anonymous Authentication is used to browse and publish without collecting email/phone identity; Google and email/password authentication are available for recoverable accounts.
14. Publishing is off by default. After explicit opt-in, the client updates one Firestore document with a random local ID. A separate UID-to-random-ID mapping is stored in an owner-only collection and cannot be listed/read by other students. The allowlisted public fields are an alias, week-start key, weekly XP, current streak, and server timestamp. Opt-out disables future publishing and attempts to delete the installation's current entry; failed deletion is retried on a later refresh.
15. After authentication, the client synchronizes private user data at `users/{uid}/sync/state`, including goals, topic confidence, sessions, selected answers, activity timestamps, and leaderboard preferences. The sync document contains question IDs but no question text or answer keys; UID-scoped rules prevent other users from reading it. Firestore revisions increment transactionally with server timestamps; device clocks are not compared to decide whole-snapshot conflicts. Concurrent remote updates are preserved, local-only records remain available, and offline changes retry after reconnection.
16. Firestore Security Rules limit writes to the authenticated document owner, validate the document field set and value bounds, require sequential sync revisions and server timestamps, and deny other paths. App Check and restricted Android API keys help reduce scripted abuse, but neither proves how XP was earned: this is a friendly, self-reported board, not a secure competitive ranking. The existing client can be modified by a device owner, so do not attach prizes or high-stakes outcomes.
17. Settings stores the private student name and school in the same UID-owned sync snapshot. The device keeps labels for at most two accounts, never passwords; switching takes a local backup, clears the previous account's local study data only after the next authentication choice is confirmed, and restores the backup if sign-in is cancelled or fails. Logout clears local user data, while confirmed account deletion removes the private sync document, leaderboard ownership, and Firebase Authentication user.

## Local schema

- `Questions`: stable question ID, subject/topic, text, options JSON, answer key, explanation, provenance label, nullable canonical `topicId`, `mappingStatus`, `mappingConfidence`, and `sourceStatus`. Schema-v2 question JSON additionally keeps `examYear` separate from nullable `topicId`, with mapping confidence/reason/reviewer metadata and independent provenance status/evidence. Legacy `topic` values remain readable and are never treated as canonical mappings by analytics.
- `StudySessions`: start/update timestamps, current index, status, mode, and optional timed-exam deadline.
- `SessionQuestions`: stable ordered snapshot of question IDs used by a session.
- `SessionAnswers`: one upsertable answer per session/question.
- `AppSettings`: local key/value state for welcome completion, student goals, topic confidence, streak best, and leaderboard consent/preferences.

Schema version 6 adds canonical question mapping columns. Version 5 adds session flags; version 4 adds Pomodoro fields to timed-session records; version 3 adds timed-session mode and deadline fields; version 2 adds `AppSettings`. Migrations from earlier versions preserve question rows and attempt history while adding the required tables/columns. Canonical mastery aggregates only verified mappings; suggested, ambiguous, unmapped, and legacy rows remain available for review or ordinary practice but do not enter verified-topic mastery.

Remote question-pack downloads are not implemented. Bundled pack additions are inserted on startup, while existing IDs are never overwritten or deleted. A correction or materially revised question must receive a new stable ID so prior attempts continue to refer to the content they originally used. Private cloud sync uses a UID-owned snapshot, server revisions, and transaction conflict checks; local Drift remains the source of truth while offline.

## Before wider deployment

Configure a Firebase project, enable Anonymous, Google, and email/password Authentication as needed, register App Check with Play Integrity, restrict the Android API key to the app package and signing certificates, create Firestore, and deploy `apps/mobile/firestore.rules` and `apps/mobile/firestore.indexes.json`; see [Firebase leaderboard setup](FIREBASE_LEADERBOARD.md). Test rules and the mobile flow with Firebase Emulator Suite and real Android devices before enabling App Check enforcement. Review consent language, stale anonymous-installation records, deletion/recovery behavior, and abuse handling. If the leaderboard is ever used for prizes or other consequential competition, move score calculation and validation to trusted server-side code before relying on ranks.
