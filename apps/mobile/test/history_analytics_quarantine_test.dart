import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prepahead_mobile/data/analytics_repository.dart';
import 'package:prepahead_mobile/data/database.dart';
import 'package:prepahead_mobile/data/study_repository.dart';
import 'package:prepahead_mobile/models/history_models.dart';
import 'package:prepahead_mobile/models/study_models.dart';

/// A question whose answer key is NOT academically quarantined.
StudyQuestion _question(String id, {String correct = 'B'}) => StudyQuestion(
  id: id,
  subjectId: 'mathematics',
  topic: 'Algebra',
  prompt: 'Prompt $id',
  options: const [
    QuestionOption(id: 'A', text: 'One'),
    QuestionOption(id: 'B', text: 'Two'),
    QuestionOption(id: 'C', text: 'Three'),
    QuestionOption(id: 'D', text: 'Four'),
  ],
  correctOptionId: correct,
  explanation: 'Because.',
  sourceLabel: 'Original demonstration content',
);

// Real quarantined IDs from `academicQuarantineQuestionIds`.
const _quarantinedA = 'mathematics_44';
const _quarantinedB = 'chemistry_3';
const _eligibleA = 'mathematics_1';
const _eligibleB = 'mathematics_2';

Future<void> _insertSession(
  AppDatabase db, {
  required String id,
  required String mode,
  required int startedAtMs,
  required int updatedAtMs,
  int? deadlineAtMs,
  required List<(String id, String? answer)> entries,
}) async {
  await db
      .into(db.studySessions)
      .insert(
        StudySessionsCompanion.insert(
          id: id,
          startedAtMs: startedAtMs,
          updatedAtMs: updatedAtMs,
          status: const Value('completed'),
          mode: Value(mode),
          deadlineAtMs: Value<int?>(deadlineAtMs),
        ),
      );
  var position = 0;
  for (final entry in entries) {
    await db
        .into(db.sessionQuestions)
        .insert(
          SessionQuestionsCompanion.insert(
            sessionId: id,
            questionId: entry.$1,
            position: position++,
          ),
        );
    if (entry.$2 != null) {
      await db
          .into(db.sessionAnswers)
          .insert(
            SessionAnswersCompanion.insert(
              sessionId: id,
              questionId: entry.$1,
              selectedOptionId: Value<String?>(entry.$2),
              updatedAtMs: updatedAtMs,
            ),
          );
    }
  }
}

void main() {
  late AppDatabase db;
  late StudyRepository study;
  late AnalyticsRepository analytics;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    study = StudyRepository(db);
    analytics = AnalyticsRepository(db, study);
    await study.syncBundledQuestions([
      _question(_eligibleA),
      _question(_eligibleB),
      _question(_quarantinedA),
      _question(_quarantinedB),
    ]);
  });

  tearDown(() async {
    await db.close();
  });

  HistorySessionSummary only(List<HistorySessionSummary> list, String id) =>
      list.singleWhere((s) => s.id == id);

  test(
    'mixed session excludes quarantined questions from validated scores',
    () async {
      // Eligible: 1 correct, 1 incorrect. Quarantined: 1 correct (disputed key).
      await _insertSession(
        db,
        id: 'mixed',
        mode: SessionMode.timedMock.name,
        startedAtMs: 1000000,
        updatedAtMs: 1000000 + 60000,
        entries: [
          (_eligibleA, 'A'), // incorrect (correct key is B)
          (_eligibleB, 'B'), // correct
          (_quarantinedA, 'B'), // correct but pending review -> excluded
        ],
      );

      final summary = only(await analytics.listHistorySessions(), 'mixed');

      // Original stored results stay intact, covering every linked question.
      expect(summary.questionCount, 3);
      expect(summary.correct, 2);
      expect(summary.incorrect, 1);

      // Validated figures drop the quarantined question from numerator and
      // denominator.
      expect(summary.eligibleQuestionCount, 2);
      expect(summary.eligibleCorrect, 1);
      expect(summary.eligibleIncorrect, 1);
      expect(summary.quarantinedQuestionCount, 1);
      expect(summary.hasQuarantinedQuestions, isTrue);
      expect(summary.eligibleScorePercent, 50); // 1 / 2 eligible
      expect(summary.eligibleAccuracyPercent, 50); // 1 / 2 eligible answered
    },
  );

  test(
    'changing a quarantined answer never moves the validated score',
    () async {
      await _insertSession(
        db,
        id: 'right',
        mode: SessionMode.timedMock.name,
        startedAtMs: 1000000,
        updatedAtMs: 1000000 + 60000,
        entries: [
          (_eligibleA, 'A'),
          (_eligibleB, 'B'),
          (_quarantinedA, 'B'), // matches the disputed stored key
        ],
      );
      await _insertSession(
        db,
        id: 'wrong',
        mode: SessionMode.timedMock.name,
        startedAtMs: 1000000,
        updatedAtMs: 1000000 + 60000,
        entries: [
          (_eligibleA, 'A'),
          (_eligibleB, 'B'),
          (_quarantinedA, 'C'), // differs from the disputed stored key
        ],
      );

      final list = await analytics.listHistorySessions();
      final right = only(list, 'right');
      final wrong = only(list, 'wrong');

      expect(right.eligibleCorrect, wrong.eligibleCorrect);
      expect(right.eligibleQuestionCount, wrong.eligibleQuestionCount);
      expect(right.eligibleScorePercent, wrong.eligibleScorePercent);
      expect(right.eligibleAccuracyPercent, wrong.eligibleAccuracyPercent);
    },
  );

  test('all-quarantined session reports no validated score', () async {
    await _insertSession(
      db,
      id: 'quarantined',
      mode: SessionMode.practice.name,
      startedAtMs: 1000000,
      updatedAtMs: 1000000 + 60000,
      entries: [(_quarantinedA, 'B'), (_quarantinedB, 'B')],
    );

    final summary = only(await analytics.listHistorySessions(), 'quarantined');
    expect(summary.eligibleQuestionCount, 0);
    expect(summary.hasEligibleQuestions, isFalse);
    expect(summary.eligibleScorePercent, isNull);
    expect(summary.eligibleAccuracyPercent, isNull);
    expect(summary.quarantinedQuestionCount, 2);

    // Nothing validated is left, and the excluded attempts are reported.
    final analyticsSummary = await analytics.loadAnalyticsSummary();
    expect(analyticsSummary.totalAttempted, 0);
    expect(analyticsSummary.excludedQuarantinedAttempts, 2);
  });

  test('one correct and one unanswered eligible question', () async {
    // Score uses eligible total (2); accuracy uses eligible answered (1).
    await _insertSession(
      db,
      id: 'partial',
      mode: SessionMode.timedMock.name,
      startedAtMs: 1000000,
      updatedAtMs: 1000000 + 60000,
      entries: [
        (_eligibleA, 'B'), // correct
        (_eligibleB, null), // unanswered
      ],
    );

    final summary = only(await analytics.listHistorySessions(), 'partial');
    expect(summary.eligibleQuestionCount, 2);
    expect(summary.eligibleCorrect, 1);
    expect(summary.eligibleAnswered, 1);
    expect(summary.eligibleUnanswered, 1);
    expect(summary.eligibleScorePercent, 50); // 1 / 2 eligible
    expect(summary.eligibleAccuracyPercent, 100); // 1 / 1 answered

    // No eligible answered question => accuracy is withheld (zero denominator).
    await _insertSession(
      db,
      id: 'none-answered',
      mode: SessionMode.practice.name,
      startedAtMs: 1000000,
      updatedAtMs: 1000000 + 60000,
      entries: [(_eligibleA, null), (_eligibleB, null)],
    );
    final none = only(await analytics.listHistorySessions(), 'none-answered');
    expect(none.eligibleScorePercent, 0);
    expect(none.eligibleAccuracyPercent, isNull);
  });

  test('all-time and topic analytics exclude quarantined attempts', () async {
    await _insertSession(
      db,
      id: 'a',
      mode: SessionMode.practice.name,
      startedAtMs: 1000000,
      updatedAtMs: 1000000 + 60000,
      entries: [
        (_eligibleA, 'B'), // correct
        (_eligibleB, 'A'), // incorrect
        (_quarantinedA, 'B'), // excluded
        (_quarantinedB, 'A'), // excluded
      ],
    );

    final summary = await analytics.loadAnalyticsSummary();
    expect(summary.totalAttempted, 2); // only eligible answers
    expect(summary.correct, 1);
    expect(summary.incorrect, 1);
    expect(summary.excludedQuarantinedAttempts, 2);

    final topic = await study.topicPerformance();
    expect(topic, hasLength(1));
    expect(topic.single.attempted, 2);
    expect(topic.single.correct, 1);
  });

  test(
    'historical timed duration is capped at the persisted deadline',
    () async {
      const start = 5000000;
      const duration = 1200; // seconds
      const deadline = start + duration * 1000;

      // Early submission keeps its shorter, real duration.
      await _insertSession(
        db,
        id: 'early',
        mode: SessionMode.timedMock.name,
        startedAtMs: start,
        updatedAtMs: start + 300000,
        deadlineAtMs: deadline,
        entries: [(_eligibleA, 'B')],
      );
      // Normal expiry runs the full exam length.
      await _insertSession(
        db,
        id: 'expiry',
        mode: SessionMode.timedMock.name,
        startedAtMs: start,
        updatedAtMs: deadline,
        deadlineAtMs: deadline,
        entries: [(_eligibleA, 'B')],
      );
      // Delayed submission after backgrounding is capped at the deadline.
      await _insertSession(
        db,
        id: 'late',
        mode: SessionMode.timedMock.name,
        startedAtMs: start,
        updatedAtMs: start + 2000000,
        deadlineAtMs: deadline,
        entries: [(_eligibleA, 'B')],
      );
      // Untimed sessions keep their elapsed duration unchanged.
      await _insertSession(
        db,
        id: 'untimed',
        mode: SessionMode.practice.name,
        startedAtMs: start,
        updatedAtMs: start + 5000000,
        entries: [(_eligibleA, 'B')],
      );

      final list = await analytics.listHistorySessions();
      expect(only(list, 'early').durationSeconds, 300);
      expect(only(list, 'expiry').durationSeconds, duration);
      expect(only(list, 'late').durationSeconds, duration);
      expect(only(list, 'untimed').durationSeconds, 5000);
    },
  );
}
