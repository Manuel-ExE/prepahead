import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prepahead_mobile/data/academic_quarantine.dart';
import 'package:prepahead_mobile/data/achievements_repository.dart';
import 'package:prepahead_mobile/data/database.dart';
import 'package:prepahead_mobile/data/mastery_repository.dart';
import 'package:prepahead_mobile/data/revision_repository.dart';
import 'package:prepahead_mobile/data/study_repository.dart';
import 'package:prepahead_mobile/data/study_tools_repository.dart';
import 'package:prepahead_mobile/features/achievements.dart';
import 'package:prepahead_mobile/models/achievements.dart';
import 'package:prepahead_mobile/models/mastery.dart';
import 'package:prepahead_mobile/models/spaced_repetition.dart';
import 'package:prepahead_mobile/models/study_models.dart';
import 'package:prepahead_mobile/models/student_progress.dart';

/// Every fixture question answers "B"; a wrong attempt picks "A".
StudyQuestion _question(
  String id,
  String topic, {
  String subjectId = 'mathematics',
}) => StudyQuestion(
  id: id,
  subjectId: subjectId,
  topic: topic,
  prompt: 'Question $id',
  options: const [
    QuestionOption(id: 'A', text: 'One'),
    QuestionOption(id: 'B', text: 'Two'),
    QuestionOption(id: 'C', text: 'Three'),
    QuestionOption(id: 'D', text: 'Four'),
  ],
  correctOptionId: 'B',
  explanation: 'Because.',
  sourceLabel: 'PrepAhead test fixture',
);

var _sessionSeq = 0;

/// Records one attempt straight into the answer log with an explicit timestamp.
/// Each attempt gets its own completed session, mirroring a finished set.
Future<void> _record(
  AppDatabase database,
  String questionId, {
  required bool correct,
  required int atMs,
}) async {
  final sessionId = 'achv-session-${_sessionSeq++}';
  await database
      .into(database.studySessions)
      .insert(
        StudySessionsCompanion.insert(
          id: sessionId,
          startedAtMs: atMs,
          updatedAtMs: atMs,
          status: const Value('completed'),
        ),
      );
  await database
      .into(database.sessionAnswers)
      .insert(
        SessionAnswersCompanion.insert(
          sessionId: sessionId,
          questionId: questionId,
          selectedOptionId: Value(correct ? 'B' : 'A'),
          updatedAtMs: atMs,
        ),
      );
}

/// Seeds [count] distinct questions into the smart-revision store, exercising
/// the same `study_tools_revision_v1` key the revision repository reads.
Future<void> _seedRevision(AppDatabase database, int count) async {
  final schedules = <String, Object?>{};
  for (var i = 0; i < count; i++) {
    schedules['r$i'] = SpacedRepetitionSchedule.newCard(nowMs: 1000).toJson();
  }
  await database
      .into(database.appSettings)
      .insertOnConflictUpdate(
        AppSettingsCompanion.insert(
          key: RevisionRepository.storageKey,
          value: jsonEncode(schedules),
        ),
      );
}

StudyProgress _progress({
  int xp = 0,
  int weeklyXp = 0,
  int streakDays = 0,
  int bestStreakDays = 0,
  int streakBonusXp = 0,
  int completedSessions = 0,
  int correctAnswers = 0,
}) => StudyProgress(
  xp: xp,
  weeklyXp: weeklyXp,
  streakDays: streakDays,
  bestStreakDays: bestStreakDays,
  streakBonusXp: streakBonusXp,
  completedSessions: completedSessions,
  correctAnswers: correctAnswers,
);

AchievementProgress _find(AchievementsSummary summary, String id) =>
    summary.achievements.firstWhere((achievement) => achievement.id == id);

void _useLargeSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(1200, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  late AppDatabase database;
  late StudyRepository studies;
  late MasteryRepository mastery;
  late AchievementsRepository achievements;

  setUp(() {
    _sessionSeq = 0;
    database = AppDatabase.forTesting(NativeDatabase.memory());
    studies = StudyRepository(database);
    mastery = MasteryRepository(database);
    achievements = AchievementsRepository(
      database,
      studies: studies,
      mastery: mastery,
    );
  });

  tearDown(() => database.close());

  group('XP and level compatibility', () {
    test('level boundaries reuse the existing home momentum rule', () {
      expect(AchievementsRepository.xpPerLevel, 100);
      expect(AchievementsRepository.levelForXp(0), 1);
      expect(AchievementsRepository.levelForXp(99), 1);
      expect(AchievementsRepository.levelForXp(100), 2);
      expect(AchievementsRepository.levelForXp(400), 5);
      expect(AchievementsRepository.xpForLevel(5), 400);
      expect(AchievementsRepository.xpForLevel(10), 900);
    });

    test('level achievements unlock at the exact XP boundary', () async {
      final below = await achievements.evaluate(
        progress: _progress(xp: 399),
        nowMs: 1000,
      );
      expect(_find(below, 'level_5').earned, isFalse);
      expect(_find(below, 'level_5').progress, closeTo(399 / 400, 1e-9));
      expect(_find(below, 'level_5').progressLabel, '399 / 400 XP');

      final at = await achievements.evaluate(
        progress: _progress(xp: 400),
        nowMs: 2000,
      );
      expect(_find(at, 'level_5').earned, isTrue);
      expect(_find(at, 'level_5').newlyUnlocked, isTrue);
      expect(_find(at, 'level_10').earned, isFalse);
      expect(_find(at, 'level_10').progress, closeTo(400 / 900, 1e-9));
    });

    test(
      'XP is derived exactly as before and evaluate leaves it intact',
      () async {
        await studies.syncBundledQuestions([_question('a1', 'Algebra')]);
        for (var i = 0; i < 3; i++) {
          await _record(database, 'a1', correct: true, atMs: 1000 + i);
        }

        final progress = await studies.loadStudyProgress();
        expect(
          progress.xp,
          progress.correctAnswers * 10 +
              progress.completedSessions * 25 +
              progress.streakBonusXp,
        );

        final summary = await achievements.evaluate(nowMs: 1);
        expect(
          _find(summary, 'level_5').progressLabel,
          '${progress.xp} / 400 XP',
        );
        // Evaluating achievements never perturbs the derived progress figures.
        final after = await studies.loadStudyProgress();
        expect(after.xp, progress.xp);
        expect(after.completedSessions, progress.completedSessions);
        expect(after.bestStreakDays, progress.bestStreakDays);
      },
    );
  });

  group('unlock behaviour', () {
    test('the first finished set unlocks "First steps"', () async {
      final empty = await achievements.evaluate(nowMs: 0);
      expect(empty.hasHistory, isFalse);
      expect(empty.newlyUnlocked, isEmpty);
      expect(_find(empty, 'first_session').earned, isFalse);
      expect(_find(empty, 'first_session').progressLabel, '0 / 1 set');

      await studies.syncBundledQuestions([_question('a1', 'Algebra')]);
      await _record(database, 'a1', correct: true, atMs: 1000);

      final summary = await achievements.evaluate(nowMs: 5000);
      expect(summary.hasHistory, isTrue);
      final first = _find(summary, 'first_session');
      expect(first.earned, isTrue);
      expect(first.newlyUnlocked, isTrue);
      expect(first.unlockedAtMs, 5000);
      expect(summary.newlyUnlocked.map((a) => a.id), contains('first_session'));
    });

    test('session and streak eligibility thresholds are exact', () async {
      final nine = await achievements.evaluate(
        progress: _progress(completedSessions: 9),
        nowMs: 1,
      );
      expect(_find(nine, 'first_session').earned, isTrue);
      expect(_find(nine, 'sessions_regular').earned, isFalse);
      expect(_find(nine, 'sessions_regular').progress, closeTo(0.9, 1e-9));
      expect(_find(nine, 'sessions_regular').progressLabel, '9 / 10 sets');

      final ten = await achievements.evaluate(
        progress: _progress(completedSessions: 10),
        nowMs: 2,
      );
      expect(_find(ten, 'sessions_regular').earned, isTrue);

      final streak2 = await achievements.evaluate(
        progress: _progress(bestStreakDays: 2),
        nowMs: 3,
      );
      expect(_find(streak2, 'streak_bronze').earned, isFalse);
      expect(_find(streak2, 'streak_bronze').progressLabel, '2 / 3 days');

      final streak3 = await achievements.evaluate(
        progress: _progress(bestStreakDays: 3),
        nowMs: 4,
      );
      expect(_find(streak3, 'streak_bronze').earned, isTrue);
      expect(_find(streak3, 'streak_silver').earned, isFalse);

      final streak7 = await achievements.evaluate(
        progress: _progress(bestStreakDays: 7),
        nowMs: 5,
      );
      expect(_find(streak7, 'streak_silver').earned, isTrue);
      expect(_find(streak7, 'streak_gold').earned, isFalse);

      final streak14 = await achievements.evaluate(
        progress: _progress(bestStreakDays: 14),
        nowMs: 6,
      );
      expect(_find(streak14, 'streak_gold').earned, isTrue);
    });

    test('re-evaluating never awards an achievement twice', () async {
      final first = await achievements.evaluate(
        progress: _progress(completedSessions: 1),
        nowMs: 1000,
      );
      expect(_find(first, 'first_session').newlyUnlocked, isTrue);
      expect(_find(first, 'first_session').unlockedAtMs, 1000);

      final second = await achievements.evaluate(
        progress: _progress(completedSessions: 1),
        nowMs: 9000,
      );
      expect(_find(second, 'first_session').earned, isTrue);
      expect(_find(second, 'first_session').newlyUnlocked, isFalse);
      // The original unlock time is preserved, not overwritten.
      expect(_find(second, 'first_session').unlockedAtMs, 1000);
      expect(second.newlyUnlocked, isEmpty);
    });

    test('an earned achievement survives a later dip in the figure', () async {
      await achievements.evaluate(
        progress: _progress(xp: 500, completedSessions: 12, bestStreakDays: 8),
        nowMs: 1000,
      );
      final stored = await achievements.loadUnlocked();
      expect(
        stored.keys,
        containsAll(<String>['level_5', 'sessions_regular', 'streak_silver']),
      );

      final after = await achievements.evaluate(
        progress: _progress(),
        nowMs: 2000,
      );
      expect(_find(after, 'level_5').earned, isTrue);
      expect(_find(after, 'sessions_regular').earned, isTrue);
      expect(_find(after, 'streak_silver').earned, isTrue);
      expect(_find(after, 'level_5').unlockedAtMs, 1000);
      expect(after.newlyUnlocked, isEmpty);
    });
  });

  group('mastery achievements', () {
    test(
      'insufficient evidence never counts as demonstrated mastery',
      () async {
        await studies.syncBundledQuestions([_question('a1', 'Algebra')]);
        for (var i = 0; i < 3; i++) {
          await _record(database, 'a1', correct: true, atMs: 1000 + i);
        }

        final snapshot = await mastery.rebuild();
        expect(snapshot.question('a1')!.level, TopicStrength.excellent);
        // One distinct question can never classify a topic.
        expect(
          snapshot.topicMastery('mathematics', 'Algebra')!.level,
          TopicStrength.insufficientData,
        );

        final summary = await achievements.evaluate(nowMs: 1000);
        expect(_find(summary, 'mastery_strong').earned, isFalse);
        expect(_find(summary, 'mastery_excellent').earned, isFalse);
        expect(_find(summary, 'mastery_improving').earned, isFalse);
        expect(
          _find(summary, 'mastery_strong').progressLabel,
          'No classified topics yet',
        );
      },
    );

    test(
      'quarantined questions never contribute to mastery achievements',
      () async {
        final quarantined = academicQuarantineQuestionIds.first;
        await studies.syncBundledQuestions([
          _question(quarantined, 'Quarantine'),
          _question('safe', 'Safe'),
        ]);
        for (var i = 0; i < 4; i++) {
          await _record(database, quarantined, correct: true, atMs: 1000 + i);
        }

        final snapshot = await mastery.rebuild();
        expect(snapshot.topicMastery('mathematics', 'Quarantine'), isNull);

        final summary = await achievements.evaluate(nowMs: 1000);
        expect(_find(summary, 'mastery_strong').earned, isFalse);
        expect(_find(summary, 'mastery_excellent').earned, isFalse);
      },
    );

    test(
      'strong but not excellent topic unlocks only the strong award',
      () async {
        await studies.syncBundledQuestions([
          _question('a1', 'Algebra'),
          _question('a2', 'Algebra'),
        ]);
        // a1 perfect; a2 mixed with recent corrections → topic ≈ 88.8% = strong.
        for (var i = 0; i < 3; i++) {
          await _record(database, 'a1', correct: true, atMs: 1000 + i);
        }
        await _record(database, 'a2', correct: false, atMs: 2000);
        await _record(database, 'a2', correct: true, atMs: 3000);
        await _record(database, 'a2', correct: true, atMs: 4000);
        await mastery.rebuild();

        final summary = await achievements.evaluate(nowMs: 1000);
        expect(_find(summary, 'mastery_strong').earned, isTrue);
        expect(_find(summary, 'mastery_excellent').earned, isFalse);
      },
    );

    test('a perfect topic unlocks the excellent award too', () async {
      await studies.syncBundledQuestions([
        _question('g1', 'Geometry'),
        _question('g2', 'Geometry'),
      ]);
      for (var i = 0; i < 3; i++) {
        await _record(database, 'g1', correct: true, atMs: 1000 + i);
        await _record(database, 'g2', correct: true, atMs: 100 + i);
      }
      await mastery.rebuild();

      final summary = await achievements.evaluate(nowMs: 1000);
      expect(_find(summary, 'mastery_strong').earned, isTrue);
      expect(_find(summary, 'mastery_excellent').earned, isTrue);
    });

    test('an improving topic unlocks the improving award', () async {
      await studies.syncBundledQuestions([
        _question('t1', 'Trigonometry'),
        _question('t2', 'Trigonometry'),
      ]);
      await _record(database, 't1', correct: false, atMs: 1000);
      await _record(database, 't2', correct: false, atMs: 2000);
      await _record(database, 't1', correct: true, atMs: 3000);
      await _record(database, 't2', correct: true, atMs: 4000);
      await _record(database, 't1', correct: true, atMs: 5000);
      await _record(database, 't2', correct: true, atMs: 6000);

      final snapshot = await mastery.rebuild();
      expect(
        snapshot.topicMastery('mathematics', 'Trigonometry')!.trend,
        MasteryTrend.improving,
      );

      final summary = await achievements.evaluate(nowMs: 1000);
      expect(_find(summary, 'mastery_improving').earned, isTrue);
      expect(_find(summary, 'mastery_improving').progressLabel, 'Unlocked');
    });

    test('repeated incorrect guessing earns no mastery award', () async {
      await studies.syncBundledQuestions([
        _question('a1', 'Algebra'),
        _question('a2', 'Algebra'),
      ]);
      for (var i = 0; i < 5; i++) {
        await _record(database, 'a1', correct: false, atMs: 1000 + i);
        await _record(database, 'a2', correct: false, atMs: 2000 + i);
      }
      await mastery.rebuild();

      final summary = await achievements.evaluate(nowMs: 1);
      expect(_find(summary, 'mastery_strong').earned, isFalse);
      expect(_find(summary, 'mastery_excellent').earned, isFalse);
      expect(_find(summary, 'mastery_improving').earned, isFalse);
    });
  });

  group('revision and flashcard achievements', () {
    test('smart revision awards reflect the revision schedule', () async {
      final before = await achievements.evaluate(nowMs: 1);
      expect(_find(before, 'revision_first').earned, isFalse);

      await _seedRevision(database, 1);
      final one = await achievements.evaluate(nowMs: 2);
      expect(_find(one, 'revision_first').earned, isTrue);
      expect(_find(one, 'revision_regular').earned, isFalse);
      expect(_find(one, 'revision_regular').progress, closeTo(1 / 25, 1e-9));
      expect(_find(one, 'revision_regular').progressLabel, '1 / 25 questions');

      await _seedRevision(database, 25);
      final many = await achievements.evaluate(nowMs: 3);
      expect(_find(many, 'revision_regular').earned, isTrue);
    });

    test('flashcard awards follow reviewed cards, not added ones', () async {
      await studies.syncBundledQuestions([_question('f1', 'Cards')]);
      final tools = StudyToolsRepository(database);

      final before = await achievements.evaluate(nowMs: 1);
      expect(_find(before, 'flashcard_first').earned, isFalse);

      await tools.addFlashcard('f1', nowMs: 1000);
      final addedOnly = await achievements.evaluate(nowMs: 2);
      // A card that has only been created, never reviewed, does not count.
      expect(_find(addedOnly, 'flashcard_first').earned, isFalse);

      await tools.rateFlashcard('f1', RecallRating.good, nowMs: 2000);
      final reviewed = await achievements.evaluate(nowMs: 3);
      expect(_find(reviewed, 'flashcard_first').earned, isTrue);
      expect(_find(reviewed, 'flashcard_regular').earned, isFalse);
    });

    test('reviewing 25 cards unlocks the regular deck award', () async {
      await studies.syncBundledQuestions([
        for (var i = 0; i < 25; i++) _question('f$i', 'Cards'),
      ]);
      final tools = StudyToolsRepository(database);
      for (var i = 0; i < 25; i++) {
        await tools.addFlashcard('f$i', nowMs: 1000);
        await tools.rateFlashcard('f$i', RecallRating.good, nowMs: 1001);
      }

      final summary = await achievements.evaluate(nowMs: 1);
      expect(_find(summary, 'flashcard_first').earned, isTrue);
      expect(_find(summary, 'flashcard_regular').earned, isTrue);
    });
  });

  group('progress and state', () {
    test('locked achievements report honest progress and next up', () async {
      final summary = await achievements.evaluate(
        progress: _progress(completedSessions: 5, bestStreakDays: 2),
        nowMs: 1,
      );

      final regular = _find(summary, 'sessions_regular');
      expect(regular.earned, isFalse);
      expect(regular.progress, closeTo(0.5, 1e-9));
      expect(regular.progressLabel, '5 / 10 sets');

      final bronze = _find(summary, 'streak_bronze');
      expect(bronze.progress, closeTo(2 / 3, 1e-9));
      expect(bronze.progressLabel, '2 / 3 days');

      final nextUp = summary.nextUp;
      expect(nextUp, isNotNull);
      expect(nextUp!.earned, isFalse);
      expect(nextUp.id, 'streak_bronze');
    });

    test(
      'achievement state is stored apart from revision and flashcards',
      () async {
        await studies.syncBundledQuestions([_question('a1', 'Algebra')]);
        await _record(database, 'a1', correct: true, atMs: 1000);
        await _seedRevision(database, 2);
        await StudyToolsRepository(database).addFlashcard('a1', nowMs: 1000);

        await achievements.evaluate(nowMs: 1);

        final rows = await database.select(database.appSettings).get();
        final byKey = {for (final row in rows) row.key: row.value};
        expect(
          AchievementsRepository.storageKey,
          'study_tools_achievements_v1',
        );
        expect(
          AchievementsRepository.storageKey,
          isNot(RevisionRepository.storageKey),
        );
        expect(byKey.keys, contains(AchievementsRepository.storageKey));
        expect(byKey.keys, contains(RevisionRepository.storageKey));
        expect(byKey.keys, contains('study_tools_flashcards_v1'));
        // The revision store is untouched by achievement evaluation.
        expect(
          jsonDecode(byKey[RevisionRepository.storageKey]!) as Map,
          hasLength(2),
        );
      },
    );
  });

  group('AchievementsCard', () {
    testWidgets('renders an honest empty state before any history', (
      tester,
    ) async {
      _useLargeSurface(tester);
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: AchievementsCard(summary: AchievementsSummary.empty),
            ),
          ),
        ),
      );

      expect(find.text('Achievements'), findsOneWidget);
      expect(find.textContaining('No achievements yet'), findsOneWidget);
      expect(find.text('Earned'), findsNothing);
      expect(find.text('In progress'), findsNothing);
    });

    testWidgets('shows earned and locked achievements with their progress', (
      tester,
    ) async {
      _useLargeSurface(tester);
      const earned = AchievementProgress(
        definition: AchievementDefinition(
          id: 'first_session',
          title: 'First steps',
          requirement: 'Finish your first practice set.',
          category: 'sessions',
        ),
        earned: true,
        unlockedAtMs: 1000,
        progress: 1,
        progressLabel: 'Unlocked',
        newlyUnlocked: false,
      );
      const locked = AchievementProgress(
        definition: AchievementDefinition(
          id: 'streak_bronze',
          title: 'Three in a row',
          requirement: 'Study on 3 days in a row.',
          category: 'streaks',
        ),
        earned: false,
        unlockedAtMs: null,
        progress: 0.6667,
        progressLabel: '2 / 3 days',
        newlyUnlocked: false,
      );
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: AchievementsCard(
                summary: AchievementsSummary(
                  achievements: [earned, locked],
                  generatedAtMs: 1,
                  hasHistory: true,
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.text('1 / 2'), findsOneWidget);
      expect(find.text('First steps'), findsOneWidget);
      expect(find.text('Unlocked'), findsOneWidget);
      expect(find.text('Three in a row'), findsOneWidget);
      expect(find.text('Study on 3 days in a row.'), findsOneWidget);
      expect(find.textContaining('Next up: Three in a row'), findsOneWidget);
      expect(find.text('2 / 3 days'), findsWidgets);
    });

    testWidgets('the unlock notice is restrained and skips empty awards', (
      tester,
    ) async {
      _useLargeSurface(tester);
      const unlocked = AchievementProgress(
        definition: AchievementDefinition(
          id: 'first_session',
          title: 'First steps',
          requirement: 'Finish your first practice set.',
          category: 'sessions',
        ),
        earned: true,
        unlockedAtMs: 1000,
        progress: 1,
        progressLabel: 'Unlocked',
        newlyUnlocked: true,
      );

      late BuildContext captured;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) {
                captured = context;
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );

      showAchievementUnlockedNotice(captured, const []);
      await tester.pump();
      expect(find.byType(SnackBar), findsNothing);

      showAchievementUnlockedNotice(captured, const [unlocked]);
      await tester.pump();
      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.textContaining('Achievement unlocked'), findsOneWidget);

      // Let the snack bar retire so no timer is left pending.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
    });
  });

  test('unlocks survive reopening the database without duplicating', () async {
    final directory = await Directory.systemTemp.createTemp(
      'prepahead-achievements-',
    );
    final file = File('${directory.path}/achievements.sqlite');
    var database = AppDatabase.forTesting(NativeDatabase(file));
    try {
      await StudyRepository(
        database,
      ).syncBundledQuestions([_question('a1', 'Algebra')]);
      await _record(database, 'a1', correct: true, atMs: 1000);
      var repository = AchievementsRepository(
        database,
        studies: StudyRepository(database),
      );

      final first = await repository.evaluate(nowMs: 1111);
      expect(_find(first, 'first_session').earned, isTrue);
      expect(_find(first, 'first_session').newlyUnlocked, isTrue);
      await database.close();

      database = AppDatabase.forTesting(NativeDatabase(file));
      repository = AchievementsRepository(
        database,
        studies: StudyRepository(database),
      );
      final reopened = await repository.evaluate(nowMs: 9999);
      expect(_find(reopened, 'first_session').earned, isTrue);
      expect(_find(reopened, 'first_session').unlockedAtMs, 1111);
      expect(_find(reopened, 'first_session').newlyUnlocked, isFalse);
      expect(reopened.newlyUnlocked, isEmpty);
      expect((await repository.loadUnlocked())['first_session'], 1111);
    } finally {
      await database.close();
      await directory.delete(recursive: true);
    }
  });
}
