# Code cleanup plan (do not merge this branch yet)

## Important

This branch was used to prototype a file split. **`study_repository.dart` is not complete on this branch.**

Before merging or testing this branch, restore the file from `main`:

```bash
git fetch origin
git checkout feat/code-cleanup-split-large-files
git checkout origin/main -- apps/mobile/lib/data/study_repository.dart
git status
flutter analyze
flutter test
```

Then either delete this branch or continue the split locally (recommended).

## Goal

Make large files easier to edit **without changing app behavior**.

### 1. Split `StudyRepository` with Dart `part` files

Keep one public class. Move method groups into parts:

| Part file | Methods / responsibility |
|-----------|--------------------------|
| `study_repository.dart` | Imports, `part` directives, class + fields |
| `study_repository_questions.dart` | Pack sync, fingerprint, `questionCount` |
| `study_repository_settings.dart` | Welcome, goals, profile, accounts, topic confidence, leaderboard prefs |
| `study_repository_cloud.dart` | Export/import, revision, dirty flags |
| `study_repository_progress.dart` | XP/streaks, subjects, topic performance, syllabus coverage |
| `study_repository_sessions.dart` | Sessions, answers, flags, timed/pomodoro |

Each part file starts with:

```dart
part of 'study_repository.dart';
```

Main file adds:

```dart
part 'study_repository_questions.dart';
part 'study_repository_settings.dart';
part 'study_repository_cloud.dart';
part 'study_repository_progress.dart';
part 'study_repository_sessions.dart';
```

Screens and tests keep importing `study_repository.dart` only.

### 2. Split home UI widgets

In `home_screen.dart`, after the imports:

```dart
part 'home_screen_widgets.dart';
```

Move everything from `_HomeBottomMenu` downward into `home_screen_widgets.dart` starting with:

```dart
part of 'home_screen.dart';
```

### 3. Verify

```bash
cd apps/mobile
flutter analyze
flutter test
```

## Why this approach

- No call-site changes
- No behavior changes  
- Smaller files for review and editing
- CI stays green if analyze/test pass
