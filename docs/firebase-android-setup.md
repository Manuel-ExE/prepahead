# Firebase Android setup (SHA fingerprints, auth, leaderboard)

Project: `prepahead-app` (number 466611908679), Android package `com.prepahead.app`.

## Why the SHA fingerprints matter

Google Sign-In, App Check (debug provider) and Play Integrity (release) all
check the signing certificate of the installed APK against the fingerprints
registered in Firebase. CI debug APKs are signed with a stable cached debug
keystore (see the `mobile` job in `.github/workflows/flutter.yml`), and the
`Print debug certificate fingerprints` step logs its SHA-1 and SHA-256 on
every run.

## One-time Firebase console steps

1. **Project settings > Your apps > Android app (com.prepahead.app) > Add
   fingerprint**: paste the SHA-1 and SHA-256 printed by the `mobile` CI job
   (debug). Also add the release SHA-1/SHA-256 printed by the `release` job
   on main so Play Integrity passes for signed release builds.
2. **Authentication > Sign-in method**: enable **Anonymous**, **Google**, and
   **Email/Password**. The app gates the leaderboard/profile behind auth and
   supports anonymous, Google (with anonymous linking), and email/password.
3. **App Check**: allow the debug provider for debug builds; enforce Play
   Integrity for release.
4. **Firestore**: deploy the rules tested in `firebase-rules-tests`
   (`firebase deploy --only firestore:rules`). The leaderboard uses
   `leaderboardEntries` (public, UUID-keyed) and `leaderboardOwners`
   (owner-only mapping); profiles/sync live under `users/{uid}`.

## Verifying on device

Install the latest `prepahead-android-debug-apk` artifact, complete onboarding,
then check Profile: anonymous sign-in, Google sign-in, and the weekly
leaderboard should load. If Google sign-in fails with a developer error, the
SHA-1 in the console does not match the CI keystore; re-copy it from the
latest `mobile` job log.
