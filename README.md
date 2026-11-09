# PrepAhead

**Prepare today. Be ready tomorrow.**

PrepAhead is an offline-first examination-preparation platform for Nigerian students. This repository contains a native Flutter Android app with searchable local subjects, an enriched user-provided JAMB practice bank, resumable practice, student-defined JAMB goals, and a warm, progress-focused dashboard. It is not an official JAMB question bank.

## Implemented now

- Flutter Android app under `apps/mobile/`.
- One-time welcome screen with the official motto; completion is saved locally.
- Local SQLite persistence via Drift for bundled questions, practice sessions, and answers.
- 5,664 imported, answerable four-option questions across 10 JAMB subjects.
- Pack schema validation before startup synchronization; new stable question IDs are inserted without rewriting existing question rows.
- Offline practice with answer persistence, previous/next navigation, resume after app restart, explanations, and session review.
- Student-defined JAMB exam date countdown, preferred target score (0–400), and school of choice, saved locally.
- Persistent syllabus checklist for topics marked “I understand this” or “Needs more practice”.
- Study XP, persistent best streaks, and one-time 3-, 7-, 14-, and 30-day streak rewards.
- Optional pseudonymous weekly leaderboard using Firebase Anonymous Authentication and Cloud Firestore; only nickname, current-week XP, and current streak are shared after opt-in.
- Firebase App Check activation using Play Integrity in production and the debug provider in debug builds.
- Private cross-device sync uses transactionally incremented server revisions and server timestamps instead of comparing device clocks.
- Recoverable Google and email/password authentication, anonymous guest access, private Firestore study synchronization, and cross-device profile/progress restore.
- Settings with editable profile, two-account device slots, logout, account deletion, and safe account switching.
- Practice feedback that shows the correct option, explains the reasoning, and prompts students to recall the concept in their own words.
- Playful pastel/glassmorphism visual system with rounded cards, animated entrances, progress feedback, and animated page transitions.
- Data-backed, searchable subject picker that starts a session using the chosen subject's questions.
- Score derived only from saved answers, clearly labeled as a practice result rather than an official JAMB score.
- Timed mock exams with persisted deadlines, restart recovery, and answer review.
- Syllabus coverage and topic-performance summaries based on the local question pack and saved attempts.
- Startup synchronization that adds new bundled question IDs without rewriting questions used by saved attempts.
- Flutter static analysis, unit tests, and a GitHub Actions workflow.

## Not implemented yet

The board is a casual, self-reported ranking rather than an anti-cheat verified score. App Check and API-key restrictions reduce scripted abuse but do not verify that XP was earned legitimately. App Check enforcement and Google Cloud API-key restrictions still require project-owner configuration in Firebase/Google Cloud Console. There is no full-length CBT simulator, remote question-pack download/update service, web administration dashboard, role-based publishing workflow, or store-ready release. GitHub Actions builds a debug APK for development; production release signing is configured separately through environment variables in [Android release setup](docs/ANDROID_RELEASE.md). This repository intentionally targets Android only. See [Firebase leaderboard setup](docs/FIREBASE_LEADERBOARD.md) for deployment and production hardening.

## Repository structure

```text
apps/mobile/                 Flutter Android student app
  assets/questions.json      Bundled copy of the validated imported JAMB pack
  lib/data/                  Drift database, repository, pack validation
  lib/features/              Welcome, home, goals, syllabus, practice, results
  lib/models/                 Question/session/score/student-progress models
  test/                       Unit tests
content/sample-questions/    Canonical validated imported JAMB question data
docs/                         Architecture and testing notes
.github/workflows/            Flutter checks and APK artifact build
```

The question asset under `apps/mobile/assets/` is a bundled copy of the canonical JSON pack under `content/sample-questions/` so Flutter can package it from inside the app package. The conversion is reproducible with `python3 tools/import_jamb_questions.py <enriched-pack-directory> content/sample-questions/questions.json`.

## Prerequisites

- Flutter 3.27 or later with Dart 3.6 or later (the code was checked with Flutter 3.47.9 / Dart 3.13.7).
- Android Studio or Android command-line tools and an Android SDK to produce an APK.

## Run and check

From the repository root:

```sh
cd apps/mobile
flutter pub get
dart run build_runner build
flutter analyze
flutter test
```

To launch on a connected Android device or emulator:

```sh
cd apps/mobile
flutter run
```

To build a debug APK once Android SDK tooling is installed:

```sh
cd apps/mobile
flutter build apk --debug
```

The debug APK is normally written to `apps/mobile/build/app/outputs/flutter-apk/app-debug.apk`.

After a branch push, the **Flutter checks and APK** GitHub Actions workflow runs the Firestore Emulator security-rule tests, validates the question content, analyzes and tests the Flutter app, and builds a debug APK. It uploads the APK as the `prepahead-android-debug-apk` artifact for 14 days. Open the successful run in the repository's **Actions** tab, download and unzip the artifact, then install `app-debug.apk` on an Android device. This is a development/debug build, not a Play Store release; production signing and store submission follow [Android release setup](docs/ANDROID_RELEASE.md).

## Question content and rights

The bundled pack is imported from a user-provided enriched dataset and is explicitly labeled with that provenance in the app. It must not be represented as independently verified official JAMB content. The importer excludes unanswered questions, questions with fewer than four options, and questions flagged as dependent on unavailable diagrams. Every imported question has a source and license label, and future imports should preserve provenance and validate the pack schema before installation.

Question schema version 2 keeps `examYear` independent from `topicId`. Mapping and provenance are separate review decisions: `suggested` mappings are not verified, and the current imported bank is explicitly `unmapped`/`unverified` until reviewed. The five-subject pilot crosswalk is in [`content/question-crosswalk/`](content/question-crosswalk/); generate it with `tools/generate_question_crosswalk.py`. The pack linter reports mapping and provenance categories separately and fails release validation unless every question has a verified canonical topic mapping.

## Current limitations and roadmap

Practice answers, goals, checklist state, streak records, profile fields, and weekly XP are stored locally first. After recoverable authentication, the private study snapshot synchronizes to the user's UID-scoped Firestore document; the public leaderboard receives only a pseudonymous display name and current-week XP/current streak after explicit participation. Review the [Firebase privacy/security notes](docs/FIREBASE_LEADERBOARD.md) before production deployment. See [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) for data boundaries and [docs/TESTING.md](docs/TESTING.md) for validation coverage and remaining device checks.
