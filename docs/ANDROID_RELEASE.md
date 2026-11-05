# Android release setup

PrepAhead targets Android only. The production application ID is `com.prepahead.app`.

The repository does not contain a keystore, signing password, or release certificate. This is intentional. The Gradle release build uses a production signing configuration only when all four environment variables below are present:

```sh
export PREPAHEAD_KEYSTORE_FILE=/secure/path/prepahead-upload.jks
export PREPAHEAD_KEYSTORE_PASSWORD='your-keystore-password'
export PREPAHEAD_KEY_ALIAS='prepahead-upload'
export PREPAHEAD_KEY_PASSWORD='your-key-password'
```

Then build an Android artifact from `apps/mobile/`:

```sh
flutter build appbundle --release
# or
flutter build apk --release
```

If the variables are absent, Gradle does not fall back to the debug key. The resulting release artifact must be signed during the release pipeline or by supplying the variables above. Never commit a keystore, passwords, or a populated signing-properties file.

## GitHub Actions release signing

The workflow builds and uploads a debug-signed APK for pull requests and `feat/**` pushes. A signed release APK is built only after all checks pass on a push to `main`; pull-request jobs do not receive the release signing or Firebase configuration secrets.

Configure a GitHub Actions environment named **`release`** in the repository's **Settings → Environments**:

1. Restrict deployment branches to the protected `main` branch only.
2. Require approval from at least one trusted reviewer (and prevent self-review where available).
3. Add these as **environment secrets** for `release`: `PREPAHEAD_KEYSTORE_FILE` (base64-encoded keystore), `PREPAHEAD_KEYSTORE_PASSWORD`, `PREPAHEAD_KEY_ALIAS`, `PREPAHEAD_KEY_PASSWORD`, `FIREBASE_API_KEY`, `FIREBASE_APP_ID`, `FIREBASE_PROJECT_ID`, and `FIREBASE_MESSAGING_SENDER_ID`.
4. Protect `main` so changes are reviewed and required checks pass before they can be merged. Keep the release environment's deployment branch restriction in place; it prevents a pull-request or feature-branch workflow from accessing its secrets.

After adding the environment secrets, remove any repository- or organization-level copies of the signing keystore and passwords. Otherwise, a modified pull-request workflow could reference those broader-scope secrets directly. Store the signing credentials only in the protected `release` environment.

The release job decodes the keystore into the runner's temporary directory, uses it for the signed APK build, and removes the temporary file afterward. Firebase identifiers are supplied to that release build from environment secrets. If the environment or any required signing secret is missing, the signed build should fail rather than silently produce an unsigned release artifact.

Before Play Store submission, verify the application ID, version code, release certificate, Firebase API-key restrictions, privacy policy, content provenance, and a signed install on a physical Android device.
