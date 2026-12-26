import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prepahead_mobile/data/academic_quarantine.dart';
import 'package:prepahead_mobile/data/database.dart';
import 'package:prepahead_mobile/data/mastery_repository.dart';
import 'package:prepahead_mobile/data/study_dashboard_repository.dart';
import 'package:prepahead_mobile/data/study_repository.dart';
import 'package:prepahead_mobile/data/study_tools_repository.dart';
import 'package:prepahead_mobile/features/home_screen.dart';
import 'package:prepahead_mobile/features/revision_screen.dart';
import 'package:prepahead_mobile/features/study_dashboard.dart';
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
/// Sessions are marked completed so they never block a later practice session.
Future<void> _record(
  AppDatabase database,
  String questionId, {
  required bool correct,
  required int atMs,
}) async {
  final sessionId = 'dashboard-session-${_sessionSeq++}';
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

/// A mastery engine that counts how many times a rebuild runs, to prove a
/// single dashboard load never rebuilds mastery twice.
class _CountingMastery extends MasteryRepository {
  _CountingMastery(super.database);

  int rebuilds = 0;

  @override
  Future<MasterySnapshot> rebuild({int? nowMs}) {
    rebuilds++;
    return super.rebuild(nowMs: nowMs);
  }
}

const _progress = StudyProgress(
  xp: 120,
  weeklyXp: 40,
  streakDays: 4,
  bestStreakDays: 6,
  streakBonusXp: 10,
  completedSessions: 5,
  correctAnswers: 9,
);

StudyDashboardSummary _summary({
  bool hasHistory = true,
  MasteryOverview mastery = MasteryOverview.empty,
  List<StudyDashboardWeakTopic> weakTopics = const [],
  StudyDashboardRevision revision = StudyDashboardRevision.empty,
  StudyDashboardFlashcards flashcards = StudyDashboardFlashcards.empty,
  int bookmarks = 0,
  StudyProgress progress = _progress,
}) => StudyDashboardSummary(
  generatedAtMs: 1,
  hasHistory: hasHistory,
  mastery: mastery,
  weakTopics: weakTopics,
  revision: revision,
  flashcards: flashcards,
  bookmarks: bookmarks,
  progress: progress,
);

void _useLargeSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(1200, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _pumpUntil(WidgetTester tester, Finder finder) async {
  for (var attempt = 0; attempt < 60 && finder.evaluate().isEmpty; attempt++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(finder, findsOneWidget);
}

void main() {
  late AppDatabase database;
  late StudyRepository studies;
  late StudyDashboardRepository dashboard;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    studies = StudyRepository(database);
    dashboard = StudyDashboardRepository(database, studies: studies);
  });

  tearDown(() => database.close());

  group('StudyDashboardRepository', () {
    test('no study history produces an honest empty summary', () async {
      // No questions at all.
      final empty = await dashboard.loadSummary();
      expect(empty.hasHistory, isFalse);
      expect(empty.mastery.hasEvidence, isFalse);
      expect(empty.mastery.hasSufficientEvidence, isFalse);
      expect(empty.mastery.averageAccuracy, isNull);
      expect(empty.weakTopics, isEmpty);
      expect(empty.revision.hasQueue, isFalse);
      expect(empty.revision.dueCount, 0);
      expect(empty.flashcards.total, 0);
      expect(empty.flashcards.due, 0);
      expect(empty.bookmarks, 0);
      expect(empty.progress.streakDays, 0);

      // Questions available but never attempted is still "no history".
      await studies.syncBundledQuestions([_question('q1', 'Algebra')]);
      final untouched = await dashboard.loadSummary();
      expect(untouched.hasHistory, isFalse);
      expect(untouched.mastery.hasEvidence, isFalse);
      expect(untouched.mastery.averageAccuracy, isNull);
    });

    test('insufficient mastery evidence is not reported as weakness', () async {
      await studies.syncBundledQuestions([_question('q1', 'Algebra')]);
      await _record(database, 'q1', correct: true, atMs: 1000);

      final summary = await dashboard.loadSummary();
      expect(summary.hasHistory, isTrue);
      expect(summary.mastery.hasEvidence, isTrue);
      expect(summary.mastery.hasSufficientEvidence, isFalse);
      // Never fabricate a percentage when nothing is classifiable.
      expect(summary.mastery.averageAccuracy, isNull);
      expect(summary.mastery.classifiedTopics, 0);
      expect(summary.mastery.insufficientTopics, 1);
      expect(summary.weakTopics, isEmpty);
    });

    test(
      'valid mastery data produces an average and classifications',
      () async {
        await studies.syncBundledQuestions([
          _question('a1', 'Algebra'),
          _question('a2', 'Algebra'),
        ]);
        for (var i = 0; i < 3; i++) {
          await _record(database, 'a1', correct: true, atMs: 1000 + i);
          await _record(database, 'a2', correct: true, atMs: 100 + i);
        }

        final summary = await dashboard.loadSummary();
        expect(summary.mastery.hasSufficientEvidence, isTrue);
        expect(summary.mastery.measuredTopics, 1);
        expect(summary.mastery.classifiedTopics, 1);
        expect(summary.mastery.strongTopics, 1);
        expect(summary.mastery.weakTopics, 0);
        expect(summary.mastery.insufficientTopics, 0);
        expect(summary.mastery.averageAccuracy, closeTo(100, 0.001));
        expect(summary.weakTopics, isEmpty);
      },
    );

    test('weak topics are recommended weakest first', () async {
      await studies.syncBundledQuestions([
        _question('a1', 'Algebra'),
        _question('a2', 'Algebra'),
        _question('t1', 'Trigonometry'),
        _question('t2', 'Trigonometry'),
        _question('g1', 'Geometry'),
        _question('g2', 'Geometry'),
      ]);
      // Algebra: everything wrong → critical (0%).
      for (var i = 0; i < 3; i++) {
        await _record(database, 'a1', correct: false, atMs: 1000 + i);
        await _record(database, 'a2', correct: false, atMs: 100 + i);
        // Trigonometry: two wrong then a correct → weak (~46%).
        await _record(database, 't1', correct: i == 2, atMs: 1000 + i);
        await _record(database, 't2', correct: i == 2, atMs: 100 + i);
        // Geometry: everything right → strong.
        await _record(database, 'g1', correct: true, atMs: 1000 + i);
        await _record(database, 'g2', correct: true, atMs: 100 + i);
      }

      final summary = await dashboard.loadSummary();
      expect(summary.weakTopics, hasLength(2));
      expect(summary.weakTopics.first.topic, 'Algebra');
      expect(summary.weakTopics.first.level, TopicStrength.critical);
      expect(summary.weakTopics.first.accuracy, closeTo(0, 0.001));
      expect(summary.weakTopics[1].topic, 'Trigonometry');
      expect(summary.weakTopics[1].level, TopicStrength.weak);
      // Strong topics are never recommended.
      expect(
        summary.weakTopics.map((topic) => topic.topic),
        isNot(contains('Geometry')),
      );
      // Ordered ascending by measured accuracy.
      expect(
        summary.weakTopics.first.accuracy,
        lessThan(summary.weakTopics[1].accuracy),
      );
    });

    test('quarantined questions never reach validated metrics', () async {
      await studies.syncBundledQuestions([
        for (final id in academicQuarantineQuestionIds)
          _question(id, 'Quarantine'),
        _question('safe_q', 'Safe'),
      ]);
      for (final id in academicQuarantineQuestionIds) {
        for (var i = 0; i < 3; i++) {
          await _record(database, id, correct: false, atMs: 1000 + i);
        }
      }
      for (var i = 0; i < 3; i++) {
        await _record(database, 'safe_q', correct: false, atMs: 1000 + i);
      }

      // Seed a flashcard schedule directly for a quarantined question.
      final tools = StudyToolsRepository(database);
      await tools.addFlashcard('safe_q', nowMs: 1000);
      await database
          .into(database.appSettings)
          .insertOnConflictUpdate(
            AppSettingsCompanion.insert(
              key: 'study_tools_flashcards_v1',
              value: jsonEncode({
                'safe_q':
                    SpacedRepetitionSchedule.newCard(nowMs: 1000).toJson(),
                academicQuarantineQuestionIds.first:
                    SpacedRepetitionSchedule.newCard(nowMs: 1000).toJson(),
              }),
            ),
          );

      final summary = await dashboard.loadSummary(nowMs: 2000);
      expect(
        summary.weakTopics.map((topic) => topic.topic),
        isNot(contains('Quarantine')),
      );
      expect(summary.mastery.measuredTopics, 1);
      expect(summary.revision.candidates, 1);
      // The blocked flashcard schedule is excluded from the deck count.
      expect(summary.flashcards.total, 1);
    });

    test('existing progress and streak are passed through unchanged', () async {
      await studies.syncBundledQuestions([_question('a1', 'Algebra')]);
      for (var i = 0; i < 3; i++) {
        await _record(database, 'a1', correct: true, atMs: 1000 + i);
      }
      // Seed a two-day streak ending today.
      final today = DateTime.now();
      final yesterday = today.subtract(const Duration(days: 1));
      await database
          .into(database.appSettings)
          .insertOnConflictUpdate(
            AppSettingsCompanion.insert(
              key: 'study_activity_dates',
              value: jsonEncode([
                today.toIso8601String(),
                yesterday.toIso8601String(),
              ]),
            ),
          );

      final expected = await studies.loadStudyProgress();
      final summary = await dashboard.loadSummary();
      expect(summary.progress.streakDays, 2);
      expect(summary.progress.streakDays, expected.streakDays);
      expect(summary.progress.xp, expected.xp);
      expect(summary.progress.completedSessions, expected.completedSessions);
      expect(summary.progress.bestStreakDays, expected.bestStreakDays);
    });

    test('due flashcard count is the full count, not a capped query', () async {
      await studies.syncBundledQuestions([
        for (var i = 0; i < 26; i++) _question('c$i', 'Cards'),
      ]);
      const now = 500000;
      final tools = StudyToolsRepository(database);
      for (var i = 0; i < 26; i++) {
        await tools.addFlashcard('c$i', nowMs: now);
      }
      // Push one card a day into the future so it is not due right now.
      await tools.rateFlashcard('c0', RecallRating.good, nowMs: now);

      // The capped review query only sees twenty…
      expect((await tools.loadDueFlashcards(nowMs: now)).length, 20);

      // …but the dashboard reports the true totals.
      final summary = await dashboard.loadSummary(nowMs: now);
      expect(summary.flashcards.total, 26);
      expect(summary.flashcards.due, 25);
      expect(summary.flashcards.due, greaterThan(20));
    });

    test('a single load rebuilds mastery exactly once', () async {
      final counting = _CountingMastery(database);
      final countingDashboard = StudyDashboardRepository(
        database,
        studies: studies,
        mastery: counting,
      );
      await studies.syncBundledQuestions([_question('q1', 'Algebra')]);
      await _record(database, 'q1', correct: false, atMs: 1000);

      final summary = await countingDashboard.loadSummary();
      expect(counting.rebuilds, 1);
      expect(summary.mastery.hasEvidence, isTrue);
    });
  });

  group('StudyDashboard widget', () {
    testWidgets('renders an honest empty state with no history', (
      tester,
    ) async {
      _useLargeSurface(tester);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: StudyDashboard(
                summary: _summary(hasHistory: false, progress: _progress),
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('fills in as you study'), findsOneWidget);
      expect(find.text('Smart revision'), findsNothing);
    });

    testWidgets('revision, flashcard and bookmark actions fire callbacks', (
      tester,
    ) async {
      _useLargeSurface(tester);
      var revision = 0;
      var flashcards = 0;
      var bookmarks = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: StudyDashboard(
                summary: _summary(
                  revision: const StudyDashboardRevision(
                    candidates: 7,
                    dueCount: 3,
                    scheduledCount: 2,
                  ),
                  flashcards: const StudyDashboardFlashcards(total: 4, due: 1),
                  bookmarks: 2,
                ),
                onOpenRevision: () async => revision++,
                onOpenFlashcards: () async => flashcards++,
                onOpenBookmarks: () async => bookmarks++,
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Start revision'));
      await tester.tap(find.text('Review'));
      await tester.tap(find.text('Open'));
      await tester.pump();
      expect(revision, 1);
      expect(flashcards, 1);
      expect(bookmarks, 1);
      expect(find.textContaining('3 due now'), findsOneWidget);
    });

    testWidgets('tapping a weak topic launches practice for it', (
      tester,
    ) async {
      _useLargeSurface(tester);
      String? subjectId;
      String? topic;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: StudyDashboard(
                summary: _summary(
                  weakTopics: const [
                    StudyDashboardWeakTopic(
                      subjectId: 'physics',
                      topic: 'Mechanics',
                      level: TopicStrength.weak,
                      accuracy: 45,
                      attempts: 6,
                      trend: MasteryTrend.declining,
                    ),
                  ],
                ),
                onPractiseTopic: (subject, value) async {
                  subjectId = subject;
                  topic = value;
                },
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.textContaining('Mechanics'));
      await tester.pump();
      expect(subjectId, 'physics');
      expect(topic, 'Mechanics');
    });

    testWidgets('rebuilding the widget performs no repeated work', (
      tester,
    ) async {
      _useLargeSurface(tester);
      var actions = 0;
      final summary = _summary(
        revision: const StudyDashboardRevision(
          candidates: 2,
          dueCount: 1,
          scheduledCount: 0,
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: StudyDashboard(
                summary: summary,
                onOpenRevision: () async => actions++,
              ),
            ),
          ),
        ),
      );
      // Several frames without interaction must not trigger the action.
      for (var i = 0; i < 5; i++) {
        await tester.pump();
      }
      expect(actions, 0);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('Home dashboard opens the smart revision screen', (tester) async {
    _useLargeSurface(tester);
    await studies.syncBundledQuestions([
      _question('a1', 'Algebra'),
      _question('a2', 'Algebra'),
    ]);
    for (var i = 0; i < 3; i++) {
      await _record(database, 'a1', correct: false, atMs: 1000 + i);
      await _record(database, 'a2', correct: false, atMs: 100 + i);
    }

    await tester.pumpWidget(
      MaterialApp(home: PrepAheadHome(repository: studies)),
    );
    await _pumpUntil(tester, find.text('Start revision'));

    await tester.ensureVisible(find.text('Start revision'));
    await tester.tap(find.text('Start revision'));
    await tester.pumpAndSettle();

    expect(find.byType(RevisionScreen), findsOneWidget);
  });
}
