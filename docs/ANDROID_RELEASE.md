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

For GitHub Actions, store the keystore as an encrypted secret or use a protected release environment. Decode it into a temporary runner path, provide the four variables to the build step, and delete the temporary file after the build. Keep the debug APK workflow for development and device smoke testing only.

Before Play Store submission, verify the application ID, version code, release certificate, Firebase API-key restrictions, privacy policy, content provenance, and a signed install on a physical Android device.
