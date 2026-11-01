# Testing (current increment)

Run from `apps/mobile/`:

```sh
flutter pub get
dart run build_runner build
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
```

Automated tests cover correct/incorrect/unanswered scoring; question-pack validation and normalization; SQLite recovery and session resume; additive question-pack sync; active-session enforcement; subject/topic filtering and coverage; schema migration; timed-exam deadline, expiry, resume and answer-submit gating; student goals and topic checklist persistence; lifetime/weekly XP derivation; persistent streak milestones and activity-date retention; local leaderboard opt-in, alias validation, and pending opt-out deletion; ISO week-key generation; Firebase config gating; and the goals-form save flow. A separate Node-based Firestore Emulator suite checks authenticated public standings reads, anonymous owner-mapping privacy, random-ID takeover prevention, and owner-only row updates/deletes.

The GitHub Actions **Flutter checks and APK** workflow runs content lint, verifies bundled and canonical assets, formats, analyzes, tests, builds a debug APK, and uploads it as a 14-day artifact. Unless the Firebase build values are provided, the APK deliberately leaves the online leaderboard disabled while retaining offline practice and local streak rewards.

Not yet tested against a configured Firebase project: Anonymous Authentication end-to-end, query/index deployment, online opt-in/publishing/opt-out, stale anonymous identities, and offline retry against a real service. The emulator rules tests do not exercise the Flutter client’s Firebase network synchronization. Not yet tested on a physical Android device: install/launch, layout across device sizes, airplane-mode behavior, process-kill/restart via Android SQLite, or end-to-end back navigation during timed submission. A successful CI run does not replace Firebase project setup and device testing.
