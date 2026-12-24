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
}
