import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the Android app targets API 26 (Android 8.0) or newer', () {
    final gradle = File('android/app/build.gradle.kts');
    expect(
      gradle.existsSync(),
      isTrue,
      reason: 'Run tests from apps/mobile so the Gradle build script resolves.',
    );

    final contents = gradle.readAsStringSync();
    final match = RegExp(r'minSdk\s*=\s*(\d+)').firstMatch(contents);
    expect(match, isNotNull, reason: 'minSdk must be declared explicitly.');
    final minSdk = int.parse(match!.group(1)!);
    // Android 8.0 Oreo is API 26. The bundled Firebase and Drift dependencies
    // require it, and a lower value would silently drop devices the app claims
    // to support.
    expect(minSdk, 26);
  });

  test('CI builds a universal APK and gates on ABI engine completeness', () {
    final workflow = File('../../.github/workflows/flutter.yml');
    expect(workflow.existsSync(), isTrue);
    final contents = workflow.readAsStringSync();

    // Building any APK with `--target-platform` makes Flutter emit the engine
    // for only some ABIs while plugins still contribute libraries for the
    // others, leaving engine-less ABI directories (no libflutter.so) that crash
    // the app on launch on the matching device. Require the universal build.
    expect(
      contents,
      isNot(contains('--target-platform')),
      reason:
          'A universal APK is required so every packaged ABI has an engine.',
    );
    expect(
      contents,
      contains('Verify every packaged ABI ships the Flutter engine'),
    );
    expect(contents, contains('libflutter.so'));
    expect(contents, contains('libapp.so'));
  });
}
