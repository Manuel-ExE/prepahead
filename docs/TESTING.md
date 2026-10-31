# Testing (current increment)

Run from `apps/mobile/`:

```sh
flutter pub get
dart run build_runner build
flutter analyze
flutter test
```

Current automated tests cover scoring of correct, incorrect, and unanswered responses and validation of valid, invalid, and duplicate question-pack data. Flutter analysis and these unit tests were run in the Manus sandbox with Flutter 3.47.9 / Dart 3.13.7; both completed cleanly for this increment.

Not yet tested: Android APK compilation, installation on a physical device, airplane-mode behavior on a device, process-kill/restart persistence against the Android SQLite plugin, Firebase rules/emulators, CBT timer recovery, synchronization, or admin authorization. The sandbox has no Android SDK or connected Android device. Do not report these as passed.
