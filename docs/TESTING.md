# Testing (current increment)

Run from `apps/mobile/`:

```sh
flutter pub get
dart run build_runner build
flutter analyze
flutter test
```

Current automated tests cover scoring of correct, incorrect, and unanswered responses; validation and normalization of question-pack data; file-backed SQLite recovery of answers, session position, and welcome completion; additive question-pack synchronization without rewriting saved history; single-active-session enforcement and recovery of legacy active sessions; subject/topic filtering and coverage; migration from schema version 1; timed-exam deadline persistence, expiry, resume, and answer-submit gating; student-goal and checklist persistence; XP/streak calculations; and score validation/save behavior in the goals form.

The GitHub Actions **Flutter checks and APK** workflow runs content lint, verifies that bundled and canonical question/syllabus assets match, runs formatting, analysis, and tests, builds a debug APK, and uploads it as a 14-day artifact. A successful source test run does not replace device-level checks.

Not yet tested on a physical Android device: install/launch, layout across device sizes, airplane-mode behavior, actual process-kill/restart persistence using the Android SQLite plugin, or end-to-end back-navigation during a timed submission. Timed deadline recovery is covered by automated tests, but Firebase rules/emulators, synchronization, and admin authorization are not implemented or tested.
