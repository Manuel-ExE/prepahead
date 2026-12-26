import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prepahead_mobile/data/academic_quarantine.dart';
import 'package:prepahead_mobile/data/database.dart';
import 'package:prepahead_mobile/data/mastery_repository.dart';
import 'package:prepahead_mobile/data/revision_repository.dart';
import 'package:prepahead_mobile/data/study_repository.dart';
import 'package:prepahead_mobile/data/study_tools_repository.dart';
import 'package:prepahead_mobile/models/mastery.dart';
import 'package:prepahead_mobile/models/revision.dart';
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

/// Records one attempt straight into the answer log with an explicit timestamp
/// and returns the session it belongs to. Sessions are marked completed so they
/// never block a later practice session. Nothing here rewrites history.
Future<String> _record(
  AppDatabase database,
  String questionId, {
  required bool correct,
  required int atMs,
}) async {
  final sessionId = 'revision-session-${_sessionSeq++}';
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
  return sessionId;
}

void main() {
  late AppDatabase database;
  late StudyRepository studies;
  late RevisionRepository revision;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    studies = StudyRepository(database);
    revision = RevisionRepository(database);
  });

  tearDown(() => database.close());

  test('incorrect answers are prioritised over correct ones', () async {
    await studies.syncBundledQuestions([
      _question('q1', 'Algebra'),
      _question('q2', 'Geometry'),
    ]);
    for (var i = 0; i < 3; i++) {
      await _record(database, 'q1', correct: true, atMs: 1000 + i);
      await _record(database, 'q2', correct: false, atMs: 1000 + i);
    }

    final queue = await revision.buildQueue();
    expect(queue.items.map((item) => item.questionId), contains('q1'));
    expect(queue.items.first.questionId, 'q2');

    final wrong = queue.items.firstWhere((item) => item.questionId == 'q2');
    final right = queue.items.firstWhere((item) => item.questionId == 'q1');
    expect(wrong.priority, greaterThan(right.priority));
    expect(wrong.reasons, contains(RevisionReason.incorrect));
    expect(wrong.reasons, contains(RevisionReason.recentIncorrect));
    expect(wrong.mastery.level, TopicStrength.critical);
    expect(right.mastery.level, TopicStrength.excellent);
  });

  test('correct answers push the question out and space it further', () async {
    await studies.syncBundledQuestions([_question('q1', 'Algebra')]);
    for (var i = 0; i < 3; i++) {
      await _record(database, 'q1', correct: true, atMs: 1000 + i);
    }

    // A mastered question with no revision schedule is still due once.
    final initial = await revision.buildQueue(nowMs: 5000);
    expect(initial.items.map((item) => item.questionId), contains('q1'));

    // A correct revision answer schedules the next review a day out.
    final firstReview = await _record(
      database,
      'q1',
      correct: true,
      atMs: 6000,
    );
    await revision.applyRevisionOutcomes(firstReview);
    final first = (await revision.loadSchedule('q1'))!;
    expect(first.intervalDays, 1);
    expect(first.dueAtMs, 6000 + const Duration(days: 1).inMilliseconds);

    // Not due yet: the mastered, correctly answered question drops out.
    final spaced = await revision.buildQueue(nowMs: first.dueAtMs - 1);
    expect(spaced.items.map((item) => item.questionId), isNot(contains('q1')));

    // It returns once the interval elapses.
    final whenDue = await revision.buildQueue(nowMs: first.dueAtMs);
    expect(whenDue.items.map((item) => item.questionId), contains('q1'));

    // A second correct answer lengthens the interval further.
    final secondReview = await _record(
      database,
      'q1',
      correct: true,
      atMs: first.dueAtMs + 1000,
    );
    await revision.applyRevisionOutcomes(secondReview);
    final second = (await revision.loadSchedule('q1'))!;
    expect(second.repetitions, 2);
    expect(second.intervalDays, greaterThan(first.intervalDays));
  });

  test(
    'revision scheduling records due dates that respect the outcome',
    () async {
      await studies.syncBundledQuestions([_question('q1', 'Algebra')]);
      final sessionId = await _record(
        database,
        'q1',
        correct: false,
        atMs: 1000,
      );
      await revision.applyRevisionOutcomes(sessionId);

      final schedule = (await revision.loadSchedule('q1'))!;
      // An incorrect answer brings the question back within ten minutes.
      expect(
        schedule.dueAtMs,
        1000 + const Duration(minutes: 10).inMilliseconds,
      );
      expect(schedule.isDue(nowMs: 1000), isFalse);
      expect(schedule.isDue(nowMs: schedule.dueAtMs), isTrue);
      expect(await revision.scheduledCount(), 1);

      final queue = await revision.buildQueue(nowMs: 1000);
      final item = queue.items.firstWhere((entry) => entry.questionId == 'q1');
      expect(item.isDue, isFalse);
      expect(item.reasons, contains(RevisionReason.incorrect));
      expect(item.dueAtMs, schedule.dueAtMs);
    },
  );

  test(
    'weak topics outrank strong topics at the same question level',
    () async {
      await studies.syncBundledQuestions([
        _question('a1', 'Algebra'),
        _question('a2', 'Algebra'),
        _question('g1', 'Geometry'),
        _question('g2', 'Geometry'),
      ]);
      for (var i = 0; i < 3; i++) {
        await _record(database, 'a1', correct: false, atMs: 1000 + i);
        await _record(database, 'a2', correct: false, atMs: 1000 + i);
        await _record(database, 'g1', correct: true, atMs: 1000 + i);
        await _record(database, 'g2', correct: true, atMs: 1000 + i);
      }

      final queue = await revision.buildQueue();
      final weak = queue.items.firstWhere((item) => item.questionId == 'a1');
      final strong = queue.items.firstWhere((item) => item.questionId == 'g1');
      expect(weak.topicMastery!.level, TopicStrength.critical);
      expect(strong.topicMastery!.level, TopicStrength.excellent);
      expect(weak.reasons, contains(RevisionReason.weakTopic));
      expect(weak.priority, greaterThan(strong.priority));
      expect(queue.items.first.questionId, startsWith('a'));

      // The bonus is a pure function of the topic level.
      double priorityFor(TopicStrength topicLevel) =>
          RevisionRepository.priorityFor(
            weightedScore: 0.5,
            lastAttemptCorrect: false,
            questionLevel: TopicStrength.weak,
            topicLevel: topicLevel,
            isScheduled: false,
            isDue: false,
          );
      expect(
        priorityFor(TopicStrength.weak),
        greaterThan(priorityFor(TopicStrength.excellent)),
      );
    },
  );

  test('subject and topic filters narrow the queue', () async {
    await studies.syncBundledQuestions([
      _question('q1', 'Algebra', subjectId: 'mathematics'),
      _question('q2', 'Mechanics', subjectId: 'physics'),
    ]);
    await _record(database, 'q1', correct: false, atMs: 1000);
    await _record(database, 'q2', correct: false, atMs: 1001);

    final all = await revision.buildQueue();
    expect(all.items, hasLength(2));

    final physics = await revision.buildQueue(subjectId: 'physics');
    expect(physics.items.map((item) => item.questionId), ['q2']);

    final algebra = await revision.buildQueue(topic: 'Algebra');
    expect(algebra.items.map((item) => item.questionId), ['q1']);

    final combined = await revision.buildQueue(
      subjectId: 'mathematics',
      topic: 'Mechanics',
    );
    expect(combined.isEmpty, isTrue);
  });

  test(
    'revision session selects due questions first and can be launched',
    () async {
      await studies.syncBundledQuestions([
        _question('q_mastered', 'Algebra'),
        _question('q_not_due', 'Geometry'),
      ]);
      for (var i = 0; i < 3; i++) {
        await _record(database, 'q_mastered', correct: true, atMs: 1000 + i);
        await _record(database, 'q_not_due', correct: false, atMs: 1000 + i);
      }
      // Schedule the weak question a few minutes into the future.
      final scheduledSession = await _record(
        database,
        'q_not_due',
        correct: false,
        atMs: 2000,
      );
      await revision.applyRevisionOutcomes(scheduledSession);

      final queue = await revision.buildQueue(nowMs: 2000);
      final notDue = queue.items.firstWhere(
        (item) => item.questionId == 'q_not_due',
      );
      final due = queue.items.firstWhere(
        (item) => item.questionId == 'q_mastered',
      );
      expect(due.isDue, isTrue);
      expect(notDue.isDue, isFalse);
      // Priority ordering keeps the weak question first…
      expect(queue.items.first.questionId, 'q_not_due');

      // …but session selection surfaces the due question ahead of it.
      final ids = RevisionRepository.orderedQuestionIds(queue, limit: 20);
      expect(ids, ['q_mastered', 'q_not_due']);

      final session = await studies.startSessionForQuestions(questionIds: ids);
      expect(session.questions.map((question) => question.id).toList(), ids);
    },
  );

  test('stale mastery cache can never drive recommendations', () async {
    await studies.syncBundledQuestions([_question('q1', 'Algebra')]);
    for (var i = 0; i < 3; i++) {
      await _record(database, 'q1', correct: false, atMs: 1000 + i);
    }

    // Poison the cache: claim q1 is mastered with no attempts at all.
    const stale = MasterySnapshot(
      generatedAtMs: 1,
      questions: [
        QuestionMastery(
          questionId: 'q1',
          subjectId: 'mathematics',
          topic: 'Algebra',
          attempts: 0,
          correct: 0,
          weightedScore: 1,
          level: TopicStrength.excellent,
        ),
      ],
      topics: [],
    );
    await database
        .into(database.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(
            key: MasteryRepository.storageKey,
            value: jsonEncode(stale.toJson()),
          ),
        );
    expect(
      (await MasteryRepository(database).loadSnapshot()).question('q1')!.level,
      TopicStrength.excellent,
    );

    // Building the queue rebuilds mastery first, so the stale cache is ignored.
    final queue = await revision.buildQueue();
    final item = queue.items.firstWhere((entry) => entry.questionId == 'q1');
    expect(item.mastery.attempts, 3);
    expect(item.mastery.level, TopicStrength.critical);
    // …and the persisted snapshot is refreshed with the real figures.
    expect(
      (await MasteryRepository(database).loadSnapshot())
          .question('q1')!
          .attempts,
      3,
    );
  });

  test('revision schedules persist after reopening the database', () async {
    final directory = await Directory.systemTemp.createTemp('prepahead-rev-');
    final file = File('${directory.path}/revision.sqlite');
    try {
      var scoped = AppDatabase.forTesting(NativeDatabase(file));
      await StudyRepository(
        scoped,
      ).syncBundledQuestions([_question('q1', 'Algebra')]);
      final sessionId = await _record(scoped, 'q1', correct: false, atMs: 1000);
      await RevisionRepository(scoped).applyRevisionOutcomes(sessionId);
      final saved = (await RevisionRepository(scoped).loadSchedule('q1'))!;
      await scoped.close();

      scoped = AppDatabase.forTesting(NativeDatabase(file));
      try {
        final reopened = RevisionRepository(scoped);
        final restored = await reopened.loadSchedule('q1');
        expect(restored, isNotNull);
        expect(restored!.dueAtMs, saved.dueAtMs);
        expect(restored.intervalDays, saved.intervalDays);
        expect(restored.repetitions, saved.repetitions);
        expect(
          (await reopened.buildQueue(
            nowMs: 2000,
          )).items.map((item) => item.questionId),
          contains('q1'),
        );
      } finally {
        await scoped.close();
      }
    } finally {
      await directory.delete(recursive: true);
    }
  });

  test(
    'all quarantined questions are excluded from queue and scheduling',
    () async {
      await studies.syncBundledQuestions([
        for (final id in academicQuarantineQuestionIds)
          _question(id, 'Algebra'),
        _question('safe_q', 'Algebra'),
      ]);
      for (final id in academicQuarantineQuestionIds) {
        for (var i = 0; i < 3; i++) {
          await _record(database, id, correct: false, atMs: 1000 + i);
        }
      }
      for (var i = 0; i < 3; i++) {
        await _record(database, 'safe_q', correct: false, atMs: 1000 + i);
      }

      final ids =
          (await revision.buildQueue()).items
              .map((item) => item.questionId)
              .toSet();
      for (final id in academicQuarantineQuestionIds) {
        expect(ids.contains(id), isFalse, reason: '$id must be quarantined');
      }
      expect(ids.contains('safe_q'), isTrue);

      // Scheduling also refuses to create a schedule for a blocked question.
      final blockedId = academicQuarantineQuestionIds.first;
      final sessionId = await _record(
        database,
        blockedId,
        correct: false,
        atMs: 5000,
      );
      await revision.applyRevisionOutcomes(sessionId);
      expect(await revision.loadSchedule(blockedId), isNull);
      expect(await revision.scheduledCount(), 0);
    },
  );

  test('empty and insufficient-data states are honest', () async {
    final empty = await revision.buildQueue();
    expect(empty.isEmpty, isTrue);
    expect(empty.totalCandidates, 0);
    expect(empty.dueCount, 0);
    expect(empty.hasDue, isFalse);

    await studies.syncBundledQuestions([_question('q1', 'Algebra')]);
    await _record(database, 'q1', correct: true, atMs: 1000);

    final queue = await revision.buildQueue();
    expect(queue.items, hasLength(1));
    final item = queue.items.single;
    // One attempt is not enough to classify anything.
    expect(item.mastery.attempts, 1);
    expect(item.mastery.level, TopicStrength.insufficientData);
    expect(item.topicMastery!.level, TopicStrength.insufficientData);
    expect(item.reasons, contains(RevisionReason.needsMoreData));
    expect(item.reasons, isNot(contains(RevisionReason.weakTopic)));
    expect(item.reasons, isNot(contains(RevisionReason.lowMastery)));
  });

  test('revision coexists with flashcards and analytics', () async {
    await studies.syncBundledQuestions([
      _question('q1', 'Algebra'),
      _question('q2', 'Algebra'),
    ]);
    final tools = StudyToolsRepository(database);
    await tools.addFlashcard('q1', nowMs: 1000);
    final flashcardBefore = (await tools.loadAllFlashcards()).single;
    expect(flashcardBefore.question.id, 'q1');

    await _record(database, 'q1', correct: false, atMs: 1500);
    final sessionId = await _record(database, 'q2', correct: false, atMs: 2000);
    await revision.buildQueue(nowMs: 3000);
    await revision.applyRevisionOutcomes(sessionId);

    // The flashcard deck and its schedule are untouched by revision.
    expect(await tools.flashcardCount(), 1);
    final flashcardAfter = (await tools.loadAllFlashcards()).single;
    expect(flashcardAfter.question.id, 'q1');
    expect(flashcardAfter.schedule.dueAtMs, flashcardBefore.schedule.dueAtMs);

    // Revision keeps its own schedule under a separate key.
    expect(await revision.loadSchedule('q2'), isNotNull);
    expect(await revision.loadSchedule('q1'), isNull);

    // Existing analytics still work.
    final stats = await studies.topicPerformance();
    expect(stats.single.topic, 'Algebra');
    expect(stats.single.attempted, 2);
  });
}
