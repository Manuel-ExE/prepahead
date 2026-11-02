# Architecture (current increment)

## Scope

The Flutter Android app provides an offline-first student practice flow with resumable sessions, timed mock exams, syllabus coverage, student-defined JAMB goals, local topic-performance summaries, streak rewards, and an optional Firebase weekly leaderboard. The leaderboard client and Firestore rules are version-controlled, but the app remains offline-only until a Firebase project is configured and its rules/index are deployed.

## Data flow

1. The bundled `assets/questions.json` is parsed and validated before startup synchronization.
2. `StudyRepository.syncBundledQuestions` inserts question IDs that are not already stored. Existing rows are left unchanged so saved attempts retain their original question and answer key; content corrections must use a new stable ID.
3. The versioned `AppSettings` table records welcome completion, JAMB goals, topic confidence, leaderboard opt-in and alias, pending opt-out deletion, and the student's best streak. No database schema migration is required for these additional key/value records.
4. `availableSubjects` derives names and question counts from locally stored questions; the subject picker searches this actual catalogue.
5. `StudyRepository.startSession` creates either a mixed session or one filtered to the chosen subject/topic. Session creation is transactionally rejected while any in-progress session exists.
6. Timed mock sessions persist an absolute wall-clock deadline in SQLite. The UI recalculates remaining time from that deadline after a process restart or app resume.
7. The ordered question references for a session are inserted in a SQLite transaction.
8. `saveAnswer` upserts each answer locally as the student selects an option, then updates the session's last-modified timestamp. Timed answers are rejected after the persisted deadline.
9. The active session index is persisted before navigation, so reopening the app can resume an in-progress session.
10. Results are calculated from persisted answer values; unknown/unanswered values are not counted as correct.
11. Student goals (exam date, preferred score, school choice) and self-rated topic confidence remain local and are never sent to Firebase.
12. Lifetime XP is derived from correct saved answers, completed sessions, understood topics, and milestone bonuses. The best active-answer streak is persisted so previously earned rewards are not lost when a student misses a day. Weekly XP is derived locally from correct answers updated during the current Monday–Sunday week (10 XP each) and completed study sets with at least one answered question from that week (25 XP each); it excludes lifetime streak bonuses.
13. Firebase initialization is optional and uses four compile-time app identifiers. If values are absent or initialization fails, the app continues offline. Firebase Anonymous Authentication is used to browse and publish without collecting email/phone identity; Google and email/password authentication are available for recoverable accounts.
14. Publishing is off by default. After explicit opt-in, the client updates one Firestore document with a random local ID. A separate UID-to-random-ID mapping is stored in an owner-only collection and cannot be listed/read by other students. The allowlisted public fields are an alias, week-start key, weekly XP, current streak, and server timestamp. Opt-out disables future publishing and attempts to delete the installation's current entry; failed deletion is retried on a later refresh.
15. After authentication, the client synchronizes private user data at `users/{uid}/sync/state`, including goals, topic confidence, sessions, selected answers, activity timestamps, and leaderboard preferences. The sync document contains question IDs but no question text or answer keys; UID-scoped rules prevent other users from reading it. The client uses a last-writer-wins timestamp and remains usable offline.
16. Firestore Security Rules limit writes to the authenticated document owner, validate the document field set and value bounds, and deny other paths. They do not verify how XP was earned: this is a friendly, self-reported board, not a secure competitive ranking. The existing client can be modified by a device owner, so do not attach prizes or high-stakes outcomes.
17. Settings stores the private student name and school in the same UID-owned sync snapshot. The device keeps labels for at most two accounts, never passwords; switching requires a fresh Google or email/password sign-in and clears the previous account's local study data before loading the new account. Logout clears local user data, while confirmed account deletion removes the private sync document, leaderboard ownership, and Firebase Authentication user.

## Local schema

- `Questions`: stable question ID, subject/topic, text, options JSON, answer key, explanation, and provenance label.
- `StudySessions`: start/update timestamps, current index, status, mode, and optional timed-exam deadline.
- `SessionQuestions`: stable ordered snapshot of question IDs used by a session.
- `SessionAnswers`: one upsertable answer per session/question.
- `AppSettings`: local key/value state for welcome completion, student goals, topic confidence, streak best, and leaderboard consent/preferences.

Schema version 3 adds timed-session mode and deadline fields. Version 2 added `AppSettings`; migrations from earlier versions preserve question rows and attempt history while adding the required tables/columns. The new preferences use existing `AppSettings` and need no schema bump.

Remote question-pack downloads and cloud sync are not implemented. Bundled pack additions are inserted on startup, while existing IDs are never overwritten or deleted. A correction or materially revised question must receive a new stable ID so prior attempts continue to refer to the content they originally used.

## Before wider deployment

Configure a Firebase project, enable Anonymous Authentication and Firestore, and deploy `apps/mobile/firestore.rules` and `apps/mobile/firestore.indexes.json`; see [Firebase leaderboard setup](FIREBASE_LEADERBOARD.md). Test rules and the mobile flow with Firebase Emulator Suite and real Android devices. Review consent language, stale anonymous-installation records, deletion/recovery behavior, abuse handling, and Firebase API-key restrictions. If the leaderboard is ever used for prizes or other consequential competition, move score calculation and validation to trusted server-side code before relying on ranks.
