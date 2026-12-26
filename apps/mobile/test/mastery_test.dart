import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prepahead_mobile/data/academic_quarantine.dart';
import 'package:prepahead_mobile/data/database.dart';
import 'package:prepahead_mobile/data/mastery_repository.dart';
import 'package:prepahead_mobile/data/study_repository.dart';
import 'package:prepahead_mobile/models/mastery.dart';
import 'package:prepahead_mobile/models/study_models.dart';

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

/// Records one attempt straight into the answer log with an explicit timestamp,
/// so recency ordering is fully controlled. Each attempt gets its own session,
/// mirroring how a question is answered at most once per session.
Future<void> _record(
  AppDatabase database,
  String questionId, {
  required bool correct,
  required int atMs,
}) async {
  final sessionId = 'mastery-session-${_sessionSeq++}';
  await database
      .into(database.studySessions)
      .insert(
        StudySessionsCompanion.insert(
          id: sessionId,
          startedAtMs: atMs,
          updatedAtMs: atMs,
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

void main() {
  late AppDatabase database;
  late StudyRepository studies;
  late MasteryRepository mastery;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    studies = StudyRepository(database);
    mastery = MasteryRepository(database);
  });

  tearDown(() => database.close());

  test('an empty answer log yields an empty snapshot', () async {
    final snapshot = await mastery.rebuild();
    expect(snapshot.isEmpty, isTrue);
    expect(snapshot.questions, isEmpty);
    expect(snapshot.topics, isEmpty);
    expect((await mastery.loadSnapshot()).isEmpty, isTrue);
  });

  test('recency weighting: newest attempts dominate', () async {
    await studies.syncBundledQuestions([
      _question('q1', 'Algebra'),
      _question('q2', 'Algebra'),
    ]);
    // q1: wrong then right (recent correct). q2: right then wrong.
    await _record(database, 'q1', correct: false, atMs: 1000);
    await _record(database, 'q1', correct: true, atMs: 2000);
    await _record(database, 'q2', correct: true, atMs: 1000);
    await _record(database, 'q2', correct: false, atMs: 2000);

    final snapshot = await mastery.rebuild();
    final q1 = snapshot.question('q1')!;
    final q2 = snapshot.question('q2')!;
    expect(q1.weightedScore, greaterThan(q2.weightedScore));
    // weight of the newest attempt is 1.0, the previous 0.7.
    expect(q1.weightedScore, closeTo(1.0 / 1.7, 1e-9));
    expect(q2.weightedScore, closeTo(0.7 / 1.7, 1e-9));
  });

  test(
    'a single or double correct answer cannot classify a question',
    () async {
      await studies.syncBundledQuestions([_question('q1', 'Algebra')]);
      await _record(database, 'q1', correct: true, atMs: 1000);
      await _record(database, 'q1', correct: true, atMs: 2000);

      final q1 = (await mastery.rebuild()).question('q1')!;
      expect(q1.attempts, 2);
      expect(q1.weightedScore, closeTo(1.0, 1e-9));
      // Even a perfect score stays unclassified below the attempt threshold.
      expect(q1.level, TopicStrength.insufficientData);
    },
  );

  test('consistent correct answers progress to mastery', () async {
    await studies.syncBundledQuestions([_question('q1', 'Algebra')]);
    for (var i = 0; i < 5; i++) {
      await _record(database, 'q1', correct: true, atMs: 1000 + i);
    }
    final q1 = (await mastery.rebuild()).question('q1')!;
    expect(q1.attempts, 5);
    expect(q1.correct, 5);
    expect(q1.weightedScore, closeTo(1.0, 1e-9));
    expect(q1.level, TopicStrength.excellent);
  });

  test('recent incorrect answers drag mastery back down', () async {
    await studies.syncBundledQuestions([_question('q1', 'Algebra')]);
    for (var i = 0; i < 3; i++) {
      await _record(database, 'q1', correct: true, atMs: 1000 + i);
    }
    await _record(database, 'q1', correct: false, atMs: 2000);
    await _record(database, 'q1', correct: false, atMs: 3000);

    final q1 = (await mastery.rebuild()).question('q1')!;
    expect(q1.attempts, 5);
    expect(q1.correct, 3);
    expect(q1.weightedScore, lessThan(0.4));
    expect(q1.level, TopicStrength.critical);
  });

  test('re-answering one question cannot fake topic mastery', () async {
    await studies.syncBundledQuestions([_question('q1', 'Algebra')]);
    for (var i = 0; i < 10; i++) {
      await _record(database, 'q1', correct: true, atMs: 1000 + i);
    }
    final topic =
        (await mastery.rebuild()).topicMastery('mathematics', 'Algebra')!;
    expect(topic.attempts, 10);
    expect(topic.questions, 1);
    // One question is not enough evidence for a topic, whatever the count.
    expect(topic.level, TopicStrength.insufficientData);
  });

  test(
    'topic mastery classifies only after enough distinct attempts',
    () async {
      await studies.syncBundledQuestions([
        _question('a1', 'Algebra'),
        _question('a2', 'Algebra'),
        _question('a3', 'Algebra'),
      ]);
      for (final id in ['a1', 'a2', 'a3']) {
        await _record(database, id, correct: true, atMs: 1000);
        await _record(database, id, correct: true, atMs: 2000);
      }
      final topic =
          (await mastery.rebuild()).topicMastery('mathematics', 'Algebra')!;
      expect(topic.attempts, 6);
      expect(topic.questions, 3);
      expect(topic.weightedScore, closeTo(1.0, 1e-9));
      expect(topic.level, TopicStrength.excellent);
    },
  );

  test('topic mastery reports improving and declining trends', () async {
    await studies.syncBundledQuestions([
      _question('a1', 'Algebra'),
      _question('a2', 'Algebra'),
      _question('i1', 'Indices'),
      _question('i2', 'Indices'),
    ]);
    // Algebra: earlier wrong, later right.
    await _record(database, 'a1', correct: false, atMs: 1000);
    await _record(database, 'a2', correct: false, atMs: 1001);
    await _record(database, 'a1', correct: true, atMs: 1002);
    await _record(database, 'a2', correct: true, atMs: 1003);
    // Indices: earlier right, later wrong.
    await _record(database, 'i1', correct: true, atMs: 1000);
    await _record(database, 'i2', correct: true, atMs: 1001);
    await _record(database, 'i1', correct: false, atMs: 1002);
    await _record(database, 'i2', correct: false, atMs: 1003);

    final snapshot = await mastery.rebuild();
    expect(
      snapshot.topicMastery('mathematics', 'Algebra')!.trend,
      MasteryTrend.improving,
    );
    expect(
      snapshot.topicMastery('mathematics', 'Indices')!.trend,
      MasteryTrend.declining,
    );
  });

  test('too few attempts to judge reports a stable trend', () async {
    await studies.syncBundledQuestions([_question('q1', 'Algebra')]);
    await _record(database, 'q1', correct: false, atMs: 1000);
    await _record(database, 'q1', correct: true, atMs: 2000);
    final topic =
        (await mastery.rebuild()).topicMastery('mathematics', 'Algebra')!;
    expect(topic.trend, MasteryTrend.stable);
  });

  test('quarantined questions are excluded from mastery', () async {
    final blockedId = academicQuarantineQuestionIds.first;
    await studies.syncBundledQuestions([
      _question('safe', 'Algebra'),
      _question(blockedId, 'Algebra'),
    ]);
    for (var i = 0; i < 5; i++) {
      await _record(database, 'safe', correct: true, atMs: 1000 + i);
      await _record(database, blockedId, correct: false, atMs: 1000 + i);
    }

    final snapshot = await mastery.rebuild();
    expect(snapshot.question(blockedId), isNull);
    expect(snapshot.question('safe')!.attempts, 5);
    final topic = snapshot.topicMastery('mathematics', 'Algebra')!;
    // Only the safe question's attempts are validated.
    expect(topic.questions, 1);
    expect(topic.attempts, 5);
    expect(topic.correct, 5);
  });

  test('existing topic analytics keep working alongside mastery', () async {
    await studies.syncBundledQuestions([
      _question('q1', 'Algebra'),
      _question('q2', 'Algebra'),
    ]);
    await _record(database, 'q1', correct: true, atMs: 1000);
    await _record(database, 'q2', correct: false, atMs: 1001);
    await _record(database, 'q1', correct: true, atMs: 1002);

    // Mastery does not touch the analytics query or the shared bands.
    final stats = await studies.topicPerformance();
    expect(stats, hasLength(1));
    expect(stats.single.topic, 'Algebra');
    expect(stats.single.attempted, 3);
    expect(stats.single.correct, 2);
    expect(
      const TopicStat(
        topic: 't',
        subjectId: 's',
        attempted: 5,
        correct: 4,
      ).strength,
      TopicStrength.strong,
    );
    expect(
      const TopicStat(
        topic: 't',
        subjectId: 's',
        attempted: 4,
        correct: 4,
      ).strength,
      TopicStrength.insufficientData,
    );
  });

  test('snapshot survives a JSON round-trip', () async {
    await studies.syncBundledQuestions([
      _question('q1', 'Algebra'),
      _question('q2', 'Algebra'),
    ]);
    for (var i = 0; i < 3; i++) {
      await _record(database, 'q1', correct: i != 2, atMs: 1000 + i);
      await _record(database, 'q2', correct: true, atMs: 1000 + i);
    }
    final snapshot = await mastery.rebuild(nowMs: 999);
    final restored = MasterySnapshot.fromJson(snapshot.toJson());
    expect(restored.toJson(), snapshot.toJson());
  });

  test('mastery persists after reopening the database', () async {
    final directory = await Directory.systemTemp.createTemp(
      'prepahead-mastery-',
    );
    final file = File('${directory.path}/mastery.sqlite');
    try {
      var scoped = AppDatabase.forTesting(NativeDatabase(file));
      await StudyRepository(
        scoped,
      ).syncBundledQuestions([_question('q1', 'Algebra')]);
      for (var i = 0; i < 5; i++) {
        await _record(scoped, 'q1', correct: true, atMs: 1000 + i);
      }
      final first = await MasteryRepository(scoped).rebuild(nowMs: 12345);
      expect(first.question('q1')!.level, TopicStrength.excellent);
      await scoped.close();

      scoped = AppDatabase.forTesting(NativeDatabase(file));
      try {
        final reopened = MasteryRepository(scoped);
        expect((await reopened.loadSnapshot()).toJson(), first.toJson());
        // Rebuilding on the reopened database is deterministic.
        expect((await reopened.rebuild(nowMs: 12345)).toJson(), first.toJson());
      } finally {
        await scoped.close();
      }
    } finally {
      await directory.delete(recursive: true);
    }
  });
}
