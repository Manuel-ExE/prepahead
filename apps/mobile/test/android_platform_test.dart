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

  test('only complete ARM ABI directories are packaged', () {
    final gradle = File('android/app/build.gradle.kts');
    expect(gradle.existsSync(), isTrue);
    final contents = gradle.readAsStringSync();

    // Plugins (drift_flutter -> androidx.datastore, sqlite3, dartjni) ship
    // prebuilt libraries for every ABI. Without an abiFilters restriction the
    // APK ends up with plugin-only, *engine-less* ABI directories (no
    // libflutter.so), and a device whose primary ABI matches one of them
    // crashes on launch. Guard the ARM-only restriction so a 64-bit device
    // (Huawei Y7 Pro 2019 / arm64-v8a) always selects an ABI that ships the
    // Flutter engine.
    expect(contents, contains('abiFilters'));
    expect(contents, contains('"armeabi-v7a"'));
    expect(contents, contains('"arm64-v8a"'));
    expect(contents, isNot(contains('"x86_64"')));
  });

  test('CI builds both ARM ABIs and gates on ABI engine completeness', () {
    final workflow = File('../../.github/workflows/flutter.yml');
    expect(workflow.existsSync(), isTrue);
    final contents = workflow.readAsStringSync();

    // The release compatibility build must produce a complete engine for every
    // ABI it advertises (arm + arm64), and the workflow must fail if any
    // packaged ABI directory is missing libflutter.so / libapp.so.
    expect(contents, contains('--target-platform android-arm,android-arm64'));
    expect(
      contents,
      contains('Verify every packaged ABI ships the Flutter engine'),
    );
    expect(contents, contains('libflutter.so'));
  });
}
