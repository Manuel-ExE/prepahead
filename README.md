# PrepAhead

**Prepare today. Be ready tomorrow.**

PrepAhead is an offline-first examination-preparation platform for Nigerian students. This repository contains a native Flutter Android app with searchable local subjects, original demonstration questions, resumable practice, student-defined JAMB goals, and a warm, progress-focused dashboard. It is a development starter—not a complete product or an official JAMB question bank.

## Implemented now

- Flutter Android app under `apps/mobile/`.
- One-time welcome screen with the official motto; completion is saved locally.
- Local SQLite persistence via Drift for bundled questions, practice sessions, and answers.
- Original demonstration questions in Use of English, Mathematics, Physics, and Chemistry.
- Pack schema validation before startup synchronization; new stable question IDs are inserted without rewriting existing question rows.
- Offline practice with answer persistence, previous/next navigation, resume after app restart, explanations, and session review.
- Student-defined JAMB exam date countdown, preferred target score (0–400), and school of choice, saved locally.
- Persistent syllabus checklist for topics marked “I understand this” or “Needs more practice”.
- Lightweight study XP and answer-based streaks to make progress visible without presenting practice scores as official predictions.
- Practice feedback that shows the correct option, explains the reasoning, and prompts students to recall the concept in their own words.
- Warm paper-and-orange visual system with readable goal cards and compact progress indicators.
- Data-backed, searchable subject picker that starts a session using the chosen subject's questions.
- Score derived only from saved answers, clearly labeled as a practice result rather than an official JAMB score.
- Timed mock exams with persisted deadlines, restart recovery, and answer review.
- Syllabus coverage and topic-performance summaries based on the local question pack and saved attempts.
- Startup synchronization that adds new bundled question IDs without rewriting questions used by saved attempts.
- Flutter static analysis, unit tests, and a GitHub Actions workflow.

## Not implemented yet

There is no Firebase backend, account system, cloud synchronization, full-length CBT simulator, remote question-pack download/update service, web administration dashboard, role-based publishing workflow, or store-ready release. The debug APK is built by GitHub Actions; this sandbox does not include Android build tools or a connected Android device. Deferred capabilities must not be treated as available.

## Repository structure

```text
apps/mobile/                 Flutter Android student app
  assets/questions.json      Bundled copy of the original demo pack
  lib/data/                  Drift database, repository, pack validation
  lib/features/              Welcome, home, goals, syllabus, practice, results
  lib/models/                 Question/session/score/student-progress models
  test/                       Unit tests
content/sample-questions/    Canonical original demo question data
docs/                         Architecture and testing notes
.github/workflows/            Flutter checks and APK artifact build
```

The question asset under `apps/mobile/assets/` is a bundled copy of the canonical JSON pack under `content/sample-questions/` so Flutter can package it from inside the app package.

## Prerequisites

- Flutter stable with Dart 3.4 or later (the code was checked with Flutter 3.47.9 / Dart 3.13.7).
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

After a branch push, the **Flutter checks and APK** GitHub Actions run builds this debug APK and uploads it as the `prepahead-android-debug-apk` artifact for 14 days. Open the successful run in the repository's **Actions** tab, download and unzip the artifact, then install `app-debug.apk` on an Android device. This is a development/debug build, not a Play Store release; Android may require permission to install apps from the chosen file source.

## Question content and rights

The bundled pack is original demonstration content created for PrepAhead and is explicitly labeled as such in the app. It is not copied from official JAMB materials and must not be represented as official past questions. Every question has a source and license label. Future imports should preserve provenance and validate the pack schema before installation.

## Current limitations and roadmap

This first increment demonstrates a local-first practice loop only. See [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) for persistence boundaries and planned next slices, and [docs/TESTING.md](docs/TESTING.md) for what has and has not been verified. Do not configure production Firebase or add student personal data until the security, consent, data-retention, and administrative-role design is reviewed.
