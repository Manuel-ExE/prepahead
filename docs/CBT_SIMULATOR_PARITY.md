# CBT Simulator feature parity plan

This document maps the uploaded `cbt_simulator` Flutter app to the existing PrepAhead Android app. The implementation must extend PrepAhead's current Drift/Firebase architecture, preserve existing question IDs and saved sessions, and remain offline-first.

## Already present in PrepAhead

PrepAhead already provides bundled JAMB questions, offline Drift persistence, resumable practice, explanations, session review, timed mock exams, subject selection, syllabus coverage, weak-area analysis, analytics, history, streaks, XP, goals, auth, private sync, and an optional leaderboard.

## Parity work remaining

| Simulator capability | PrepAhead status | Integration direction |
|---|---|---|
| JAMB multi-subject paper with subject tabs and aggregate score | Partial | Add a JAMB paper session mode with subject allocations and aggregate scoring; keep existing mock mode intact. |
| Flexible multi-subject practice | Partial | Extend setup and `startSession` filters to accept multiple subjects and selected topics. |
| Custom mock builder | Partial | Add question-count and duration controls to the existing mock setup. |
| Mark for review | Present at data level | Surface flags in all quiz navigation and results. |
| Confidence marking | Missing | Add confidence state per session answer and result classification for lucky guesses/overconfidence. |
| Bookmarks | Missing | Store question IDs in AppSettings or a dedicated table; expose in bank, quiz, review, and home. |
| Per-question notes | Missing | Store notes keyed by question ID and expose in bank/review. |
| Flashcards / Leitner scheduling | Missing | Store card box and due date; create a due-card review screen from bookmarks. |
| Daily challenge | Missing | Deterministically select a date-seeded set, persist completion and reward once. |
| Weak-topic drill | Partial | Reuse existing weak-area ranking and launch a bounded practice session. |
| Pomodoro customization | Partial | Existing Pomodoro fields need a configurable timer screen, settings, and session accounting. |
| Mastery EWMA | Partial | Preserve current official classification bands and add recent-answer weighted mastery separately. |
| XP levels and achievements | Partial | Add level curve, titles, achievement definitions, and idempotent unlock records to the existing progress/sync model. |
| Multiple local profiles | Missing | Reconcile with Firebase account slots; add local student profiles only if the UX remains clear with authenticated accounts. |
| Theme selection | Partial | Add persisted light/dark/system preference to app settings. |
| Reminders | Missing | Add local notification dependency and permission/quiet-hour settings. |
| Backup and restore | Partial | Extend the existing cloud export/import format to include local-only study data, bookmarks, notes, flashcards, and achievements. |
| Institution directory | Implemented in this branch | Expanded `institutions_dataset.json` from 27 to 478 records and added optional city, founding year, and acronym metadata to the picker. |

## Data rules

The 5,664-question PrepAhead pack remains the source of truth for question content. The simulator's 925-question pack is not imported wholesale because it uses a different schema and is smaller than the existing pack. Any compatible new questions must pass PrepAhead validation, preserve provenance, and receive stable IDs. Existing IDs and saved attempts must never be rewritten.

Institution records from the simulator were merged by case-insensitive institution name. Existing PrepAhead records were preserved, and simulator metadata was only used to fill missing fields. Institution data should be reviewed against current JAMB/NUC/NBTE sources before production claims are made.

## Delivery order

1. Finish assessment parity: multi-subject JAMB paper, custom counts/durations, flags, confidence marking, and result review.
2. Add revision data: bookmarks, notes, flashcards, and weak-topic drill.
3. Add motivation: daily challenge, mastery, levels, achievements, and improved home cards.
4. Add personalization and safety: theme, reminders, profiles, and complete backup/restore.
5. Add tests for migrations, deterministic daily challenge, timer recovery, profile isolation, spaced repetition, and sync conflict behavior.

## Current working branch

`feature/cbt-simulator-parity`
