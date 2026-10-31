# Testing (current increment)

Run from `apps/mobile/`:

```sh
flutter pub get
dart run build_runner build
flutter analyze
flutter test
```

Current automated tests cover scoring of correct, incorrect, and unanswered responses; validation of valid, invalid, and duplicate question-pack data; file-backed SQLite recovery of answers/session position/welcome completion; dynamic subject summaries and subject-filtered sessions; and upgrade from the previous schema version 1 by adding the local settings table.

The first increment's Android debug APK was built through GitHub Actions. This UI update still needs its own hosted APK build after push. A successful source test run does not replace device-level checks.

Not yet tested on a physical Android device: install/launch, layout across device sizes, airplane-mode behavior, or process-kill/restart persistence using the Android SQLite plugin. Firebase rules/emulators, CBT timer recovery, synchronization, and admin authorization are also not yet implemented or tested.
