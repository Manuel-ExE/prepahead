import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prepahead_mobile/data/database.dart';
import 'package:prepahead_mobile/data/offline_policy.dart';
import 'package:prepahead_mobile/data/study_repository.dart';
import 'package:prepahead_mobile/features/auth_screen.dart';
import 'package:prepahead_mobile/features/welcome_screen.dart';
import 'package:prepahead_mobile/main.dart' show PrepAheadRoot;

/// Stage 1 regression tests: PrepAhead must be fully usable offline and must
/// not touch the network at startup.
void main() {
  test('online features are disabled by default', () {
    expect(
      AppFeatures.online,
      isFalse,
      reason:
          'A store build must work in airplane mode. Online sign-in, cloud '
          'sync and the leaderboard are opt-in via '
          '--dart-define=PREPAHEAD_ONLINE_ENABLED=true.',
    );
  });

  testWidgets(
    'a fresh install with no online service opens local onboarding, never sign-in',
    (tester) async {
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = StudyRepository(database);

      await tester.pumpWidget(
        MaterialApp(home: PrepAheadRoot(repository: repository)),
      );
      // The welcome/onboarding gate resolves after a local database read; pump
      // a few frames rather than settling, since the welcome screen animates.
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(
        find.byType(WelcomeScreen),
        findsOneWidget,
        reason: 'A local-first install must reach the welcome flow.',
      );
      expect(
        find.byType(AuthScreen),
        findsNothing,
        reason: 'No sign-in should ever be shown while offline.',
      );
    },
  );

  test('startup and online UI are gated behind the offline flag', () {
    final main = File('lib/main.dart').readAsStringSync();
    // Firebase is never initialised unless a build opts into online features,
    // so a default startup performs no App Check / Firestore network calls.
    expect(
      main,
      contains('_leaderboardService == null && AppFeatures.online'),
      reason: 'Firebase/leaderboard initialisation must be gated on the flag.',
    );

    expect(
      File('lib/features/home_screen.dart').readAsStringSync(),
      contains('AppFeatures.online'),
      reason: 'Leaderboard entry points must be hidden when offline.',
    );

    expect(
      File('lib/features/settings_screen.dart').readAsStringSync(),
      contains('AppFeatures.online'),
      reason:
          'Account and question-pack download sections must be hidden when '
          'offline.',
    );
  });
}
