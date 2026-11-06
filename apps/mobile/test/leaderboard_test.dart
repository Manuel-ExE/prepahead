import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prepahead_mobile/data/firebase_backend_config.dart';
import 'package:prepahead_mobile/data/firestore_leaderboard_service.dart';
import 'package:prepahead_mobile/data/leaderboard_entry.dart';
import 'package:prepahead_mobile/data/database.dart';
import 'package:prepahead_mobile/data/study_repository.dart';
import 'package:prepahead_mobile/features/auth_screen.dart';
import 'package:prepahead_mobile/features/leaderboard_screen.dart';

void main() {
  test('Firebase uses the checked-in Android client defaults', () {
    expect(FirebaseBackendConfig.isConfigured, isTrue);
    expect(FirebaseBackendConfig.options?.projectId, 'prepahead-app');
  });

  test(
    'weekly leaderboard uses ISO Monday date keys across month boundaries',
    () {
      expect(
        FirestoreLeaderboardService.weekKeyFor(DateTime(2026, 11, 1)),
        '2026-10-26',
      );
      expect(
        FirestoreLeaderboardService.weekKeyFor(DateTime(2027, 2, 1)),
        '2027-02-01',
      );
    },
  );

  test('leaderboard entries reject identifying or malformed aliases', () {
    expect(
      () => LeaderboardEntry.validateValues(
        displayName: 'Student@school.com',
        weekStart: '2026-10-26',
        weeklyXp: 20,
        currentStreak: 3,
      ),
      throwsArgumentError,
    );
    expect(
      () => LeaderboardEntry.validateValues(
        displayName: 'Learner 1',
        weekStart: '2026-10-27',
        weeklyXp: 20,
        currentStreak: 3,
      ),
      throwsArgumentError,
    );
    expect(
      () => LeaderboardEntry.validateValues(
        displayName: 'Learner 1',
        weekStart: '2026-10-26',
        weeklyXp: 100001,
        currentStreak: 3,
      ),
      throwsArgumentError,
    );
    expect(
      () => LeaderboardEntry.validateValues(
        displayName: 'Learner 1',
        weekStart: '2026-10-26',
        weeklyXp: 20,
        currentStreak: 3,
      ),
      returnsNormally,
    );
  });

  test(
    'leaderboard publication rejects XP above the enforced rules ceiling',
    () async {
      final service = FirestoreLeaderboardService();
      await expectLater(
        service.publishOptInEntry(
          publicEntryId: '12345678-1234-1234-1234-123456789abc',
          displayName: 'Learner 1',
          weeklyXp: FirestoreLeaderboardService.maxPublishableWeeklyXp + 1,
          currentStreak: 0,
        ),
        throwsArgumentError,
      );
    },
  );

  testWidgets('email auth dialog remains usable with enlarged text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2.5)),
          child: AuthScreen(service: FirestoreLeaderboardService()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Use email and password'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use email and password'));
    await tester.pumpAndSettle();

    expect(find.text('Create a new account'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('unconfigured leaderboard never displays invented rankings', (
    tester,
  ) async {
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    tester.view.physicalSize = const Size(400, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    try {
      await tester.pumpWidget(
        MaterialApp(
          home: LeaderboardScreen(repository: StudyRepository(database)),
        ),
      );
      await tester.pumpAndSettle();
      final offlineNotice = find.textContaining('No online scores are loaded.');

      expect(find.text('Firebase setup required'), findsOneWidget);
      expect(offlineNotice, findsOneWidget);
      expect(
        find.textContaining('does not invent sample rankings'),
        findsOneWidget,
      );
    } finally {
      await database.close();
    }
  });
}
