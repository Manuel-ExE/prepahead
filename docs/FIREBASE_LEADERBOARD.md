# Firebase weekly leaderboard

PrepAhead contains a Firebase-backed weekly leaderboard and private cross-device study synchronization. The Android client defaults are configured for the repository's Firebase project; deployments to another project should replace the client configuration and deploy the included rules/indexes. The selected FlutterFire releases require Dart 3.6 and Flutter 3.27 or newer ([firebase_core 5.1.0](https://pub.dev/packages/firebase_core/versions/5.1.0), [firebase_auth 7.0.1](https://pub.dev/packages/firebase_auth/versions/7.0.1), [cloud_firestore 7.1.0](https://pub.dev/packages/cloud_firestore/versions/7.1.0)). Firebase's Flutter setup flow registers the app and supplies its project identifiers. [Firebase Flutter setup](https://firebase.google.com/docs/flutter/setup) [Anonymous Authentication](https://firebase.google.com/docs/auth/flutter/anonymous-auth)

## Configure a Firebase project

1. Create or select a Firebase project. Register an Android app whose package name matches `applicationId` in `apps/mobile/android/app/build.gradle.kts` (`com.prepahead.app`). Create a Cloud Firestore database.
2. In Firebase Console, enable **Authentication → Sign-in method → Anonymous**. Anonymous sign-in gives the app a temporary Firebase identity without asking students for email or phone details. [Anonymous Authentication](https://firebase.google.com/docs/auth/flutter/anonymous-auth)
3. To offer Google sign-in, enable **Authentication → Sign-in method → Google**. Add the Android app's SHA-1 and SHA-256 fingerprints under **Project settings → Your apps → Android app**. Use the debug fingerprint for local builds and the release/Play App Signing fingerprints for published builds. Download the refreshed `google-services.json` and place it at `apps/mobile/android/app/google-services.json`.
4. To offer email/password authentication, enable **Authentication → Sign-in method → Email/Password**. The leaderboard UI supports both creating an email account and signing in to an existing one. Email addresses are used only for Firebase authentication and are never written to public leaderboard documents.
5. Get the Firebase Android app's API key, App ID, project ID, and messaging sender ID. These are client configuration identifiers, not administrator credentials. Restrict the API key to the Android package and signing certificate before public release.
6. From `apps/mobile/`, deploy the version-controlled Firestore rules and composite index:

   ```sh
   firebase deploy --only firestore:rules,firestore:indexes --project YOUR_FIREBASE_PROJECT_ID
   ```

   The rules require authentication, permit users to write only their own document, validate the public fields and bounds, and deny access to all other paths. Firestore applies Security Rules to every mobile/web client request; deploy and test rules before enabling the app. [Firestore Security Rules](https://firebase.google.com/docs/firestore/security/get-started) [Rules conditions and query behavior](https://firebase.google.com/docs/firestore/security/rules-conditions)

7. Configure the app build with the four compile-time values below. FlutterFire's generated `firebase_options.dart` also contains client identifiers; this app accepts the same values through Dart defines so an unconfigured build remains offline-capable.

   ```sh
   cd apps/mobile
   flutter run \
     --dart-define=FIREBASE_API_KEY=YOUR_API_KEY \
     --dart-define=FIREBASE_APP_ID=YOUR_ANDROID_APP_ID \
     --dart-define=FIREBASE_PROJECT_ID=YOUR_PROJECT_ID \
     --dart-define=FIREBASE_MESSAGING_SENDER_ID=YOUR_SENDER_ID
   ```

   Use the same `--dart-define` values for `flutter build apk --debug`. To produce configured APKs in GitHub Actions, add repository Actions secrets named `FIREBASE_API_KEY`, `FIREBASE_APP_ID`, `FIREBASE_PROJECT_ID`, and `FIREBASE_MESSAGING_SENDER_ID`, then pass them as `--dart-define` flags to the APK build. Do not add Firebase Admin credentials or service-account keys to the mobile app or repository. The supplied `google-services.json` contains client configuration and is not an admin credential.

## What students share

Participation is off by default. Browsing the board creates an anonymous Firebase session but does not publish study progress. The student can join anonymously or sign in with Google/email, then choose a nickname and opt in. A public document contains only the nickname, ISO Monday week-start date, weekly XP, current answer-based streak, and a server timestamp. It contains no JAMB target, school choice, answer history, question content, email, phone number, or Firebase UID in the public data model. Public row IDs are random UUIDs stored locally; the UID-to-row-ID mapping lives in a separate non-listable collection that only the authenticated account can read or modify.

After authentication, the app synchronizes the user's private study snapshot at `users/{uid}/sync/state`. This includes goals, topic confidence, leaderboard preferences, study sessions, session question IDs, selected answers, and answer timestamps so an authenticated user can resume on another device. Question text, correct answer keys, passwords, and authentication tokens are never uploaded. Sync uses a last-writer-wins timestamp and retries on a later home refresh after offline changes. Anonymous accounts can sync while installed, but they are not recoverable on another device unless linked to Google or email first.

The Android client configuration in `android/app/google-services.json` is also used as the default Dart Firebase configuration. This means locally built Android APKs show the startup authentication page without requiring `--dart-define` arguments. CI or another environment can override the public client identifiers with `FIREBASE_API_KEY`, `FIREBASE_APP_ID`, `FIREBASE_PROJECT_ID`, and `FIREBASE_MESSAGING_SENDER_ID` Dart defines.

The Settings item in the home menu lets a student edit a private name and school, add or switch between up to two account labels on the device, log out, or permanently delete an account. Account labels do not contain credentials. Switching backs up local study data, asks for the next authentication choice before destructive cleanup, restores the backup if sign-in is cancelled or fails, and downloads the selected account's Firestore snapshot after successful authentication. Account deletion also removes the private sync document and Firebase Authentication user; Firebase may require a recent sign-in for this destructive operation.

Weekly XP is calculated on-device from correct answers saved during the current local Monday–Sunday week (10 XP each) and completed study sets with at least one answered question during that week (25 XP each). Streak milestone bonus XP is part of lifetime XP, not weekly leaderboard XP. The local streak reward track permanently unlocks bonuses at 3, 7, 14, and 30 consecutive active days (25, 75, 150, and 300 XP respectively). A missed day does not remove previously unlocked rewards.

Students can opt out in the leaderboard screen. The app immediately turns off future publishing and attempts to delete that installation's current public entry; if offline, it records a pending deletion and retries on a later app refresh. The data is self-reported and calculated on a student-controlled device, so it is a friendly challenge rather than a verified competition. Do not attach prizes, admissions decisions, or other high-stakes outcomes to this leaderboard.

Firebase anonymous identity is stored by the app installation, not recovered by email. Reinstalling or clearing app data can create a new anonymous identity, so an old entry may remain in Firestore if the old installation cannot opt out. It is visible only as an old-week entry, not in the current-week query. Review retention needs and periodically remove inactive records before promoting the leaderboard publicly.
