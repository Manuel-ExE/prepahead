# Code structure (mobile) — planned cleanup

## Goal

Split oversized files **without changing behavior**:

1. `StudyRepository` (~1,500 lines) → Dart `part` files by domain
2. `home_screen.dart` (~1,600 lines) → keep state in `home_screen.dart`, move cards to `home_screen_widgets.dart`

## Planned StudyRepository parts

| File | Responsibility |
|------|----------------|
| `study_repository.dart` | Class declaration and shared fields |
| `study_repository_questions.dart` | Bundled pack sync, fingerprints, question count |
| `study_repository_settings.dart` | Welcome, goals, profile, accounts, topic confidence, leaderboard prefs |
| `study_repository_cloud.dart` | Export/import snapshot, revision, dirty tracking |
| `study_repository_progress.dart` | XP/streaks, subject list, topic performance, syllabus coverage |
| `study_repository_sessions.dart` | Start/resume sessions, answers, flags, timed/pomodoro |

Call sites keep using `StudyRepository` only.

## How to apply locally (recommended)

Because the full file is large, apply the split on your machine:

```bash
cd apps/mobile/lib/data
# 1. Keep a backup
cp study_repository.dart study_repository.dart.bak

# 2. Create part files with:
#    part of 'study_repository.dart';
#    followed by the method groups from the table above

# 3. In study_repository.dart keep only imports, part directives, class fields

# 4. Verify
cd ../../
flutter analyze
flutter test
```

## Home screen

Move private widgets from `_HomeBottomMenu` downward into:

`lib/features/home_screen_widgets.dart` with `part of 'home_screen.dart';`

and add `part 'home_screen_widgets.dart';` near the top of `home_screen.dart`.

## Status

Branch `feat/code-cleanup-split-large-files` documents the plan. Prefer doing the mechanical split locally so `flutter test` can confirm nothing broke before merge.
