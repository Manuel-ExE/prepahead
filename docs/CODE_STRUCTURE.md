# Code structure (mobile)

## Study data (`lib/data/`)

`StudyRepository` is the only public entry point for local study data. Its
implementation lives in Dart **part** files so each domain stays readable:

| File | Responsibility |
|------|----------------|
| `study_repository.dart` | Class declaration and shared fields |
| `study_repository_questions.dart` | Bundled pack sync, fingerprints, question count |
| `study_repository_settings.dart` | Welcome, goals, profile, accounts, topic confidence, leaderboard prefs |
| `study_repository_cloud.dart` | Export/import snapshot, revision, dirty tracking |
| `study_repository_progress.dart` | XP/streaks, subject list, topic performance, syllabus coverage |
| `study_repository_sessions.dart` | Start/resume sessions, answers, flags, timed/pomodoro |

Call sites should keep using `StudyRepository` only. Do not import the part files.

## Home UI (`lib/features/`)

| File | Responsibility |
|------|----------------|
| `home_screen.dart` | `PrepAheadHome` state, navigation, data loading |
| `home_screen_widgets.dart` | Bottom menu and dashboard cards (part of home_screen) |

## Why parts?

This is a **no-behavior-change** cleanup. Methods stay on the same class, tests
and screens do not need updates, and files stay under a size that is easy to
review and edit.
