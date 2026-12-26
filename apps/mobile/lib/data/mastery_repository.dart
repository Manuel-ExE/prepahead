import 'dart:convert';
import 'dart:math' as math;

import 'package:drift/drift.dart';

import '../models/mastery.dart';
import '../models/study_models.dart';
import 'academic_quarantine.dart';
import 'database.dart';

/// Objective, offline mastery engine.
///
/// Everything here is derived from the immutable `session_answers` log — no
/// answer or session row is ever written or rewritten — so mastery is
/// explainable, deterministic and reproducible, and the saved figure is only a
/// cache of that derivation.
///
/// Design choices, all of which keep mastery stable and fair:
///
///  * **Recency-weighted.** Inside a question's own history the newest attempt
///    counts fully and each older attempt counts [recencyDecay] as much. Order
///    comes from the attempt sequence, never from wall-clock gaps, so a student
///    who studies intermittently is not decayed for inactivity.
///  * **Minimum attempts.** A question needs [minimumAttemptsPerQuestion]
///    attempts and a topic needs [minimumAttemptsPerTopic] attempts across at
///    least [minimumQuestionsPerTopic] distinct questions before either can be
///    classified. One correct answer can never establish mastery.
///  * **No repeated-question inflation.** A topic scores the *average of its
///    distinct questions*, so grinding the same question cannot inflate it.
///  * **Quarantine-safe.** Questions whose key is academically quarantined are
///    excluded from the validated figures (their stored answers are untouched),
///    matching `AnalyticsRepository` and `topicPerformance`.
///
/// The result is stored as JSON under [storageKey] using the existing
/// `AppSettings` mechanism, so no schema migration is required.
class MasteryRepository {
  MasteryRepository(this.database);

  final AppDatabase database;

  static const String storageKey = 'study_tools_mastery_v1';

  /// Fixed fraction applied per older attempt. Attempt-ordered, not
  /// clock-based, so inactivity never decays mastery.
  static const double recencyDecay = 0.7;

  /// A question needs at least this many attempts before it can be classified.
  static const int minimumAttemptsPerQuestion = 3;

  /// A topic needs at least this many attempts… (matches the existing band gate)
  static const int minimumAttemptsPerTopic =
      TopicStat.minimumAttemptsForClassification;

  /// …across at least this many distinct questions. This second gate is what
  /// stops re-answering one question from faking topic mastery.
  static const int minimumQuestionsPerTopic = 2;

  /// Trend needs at least this many attempts to compare older vs newer halves.
  static const int minimumAttemptsForTrend = 4;

  /// Score delta between the halves needed before a direction is reported.
  static const double trendThreshold = 0.10;

  /// Recency-weighted accuracy in `[0, 1]` for a question's attempts, which
  /// must already be ordered oldest-first.
  static double weightedScore(List<MasteryAttempt> attemptsOldestFirst) {
    if (attemptsOldestFirst.isEmpty) return 0;
    final n = attemptsOldestFirst.length;
    var weightSum = 0.0;
    var weightedCorrect = 0.0;
    for (var i = 0; i < n; i++) {
      final weight = math.pow(recencyDecay, n - 1 - i).toDouble();
      weightSum += weight;
      if (attemptsOldestFirst[i].correct) weightedCorrect += weight;
    }
    return weightSum == 0 ? 0 : weightedCorrect / weightSum;
  }

  /// Mastery for a single question from its attempt history (oldest-first).
  static QuestionMastery questionMastery({
    required String questionId,
    required String subjectId,
    required String topic,
    required List<MasteryAttempt> attemptsOldestFirst,
  }) {
    final correct = attemptsOldestFirst.where((a) => a.correct).length;
    final score = weightedScore(attemptsOldestFirst);
    return QuestionMastery(
      questionId: questionId,
      subjectId: subjectId,
      topic: topic,
      attempts: attemptsOldestFirst.length,
      correct: correct,
      weightedScore: score,
      level: strengthFromAccuracy(
        score * 100,
        attempts: attemptsOldestFirst.length,
        minimumAttempts: minimumAttemptsPerQuestion,
      ),
    );
  }

  /// Topic mastery, averaging the distinct questions so repeats cannot inflate
  /// it. [questions] are the per-question masteries for the topic;
  /// [attemptsOldestFirst] is every attempt in the topic in order.
  static TopicMastery topicMastery({
    required List<QuestionMastery> questions,
    required List<MasteryAttempt> attemptsOldestFirst,
  }) {
    final attempts = attemptsOldestFirst.length;
    final correct = attemptsOldestFirst.where((a) => a.correct).length;
    final score =
        questions.isEmpty
            ? 0.0
            : questions.fold<double>(0, (sum, q) => sum + q.weightedScore) /
                questions.length;
    final eligible =
        attempts >= minimumAttemptsPerTopic &&
        questions.length >= minimumQuestionsPerTopic;
    return TopicMastery(
      subjectId: questions.first.subjectId,
      topic: questions.first.topic,
      questions: questions.length,
      attempts: attempts,
      correct: correct,
      weightedScore: score,
      level:
          eligible
              ? strengthFromAccuracy(
                score * 100,
                attempts: attempts,
                minimumAttempts: minimumAttemptsPerTopic,
              )
              : TopicStrength.insufficientData,
      trend: trend(attemptsOldestFirst),
    );
  }

  /// Improving / stable / declining from the older vs newer half of a topic's
  /// attempts. Too few attempts to judge reports [MasteryTrend.stable].
  static MasteryTrend trend(List<MasteryAttempt> attemptsOldestFirst) {
    if (attemptsOldestFirst.length < minimumAttemptsForTrend) {
      return MasteryTrend.stable;
    }
    final mid = attemptsOldestFirst.length ~/ 2;
    final delta =
        weightedScore(attemptsOldestFirst.sublist(mid)) -
        weightedScore(attemptsOldestFirst.sublist(0, mid));
    if (delta >= trendThreshold) return MasteryTrend.improving;
    if (delta <= -trendThreshold) return MasteryTrend.declining;
    return MasteryTrend.stable;
  }

  /// Recomputes mastery from the answer log, persists it under [storageKey] and
  /// returns it. Deterministic: the same log always yields the same snapshot.
  Future<MasterySnapshot> rebuild({int? nowMs}) async {
    final quarantineIds = academicQuarantineQuestionIds.toList();
    final exclusion =
        quarantineIds.isEmpty
            ? ''
            : ' AND q.id NOT IN (${List.filled(quarantineIds.length, '?').join(', ')})';
    final rows =
        await database
            .customSelect(
              'SELECT a.question_id AS questionId, a.updated_at_ms AS atMs, '
              'CASE WHEN a.selected_option_id = q.correct_option_id '
              'THEN 1 ELSE 0 END AS correct, '
              'q.subject_id AS subjectId, q.topic AS topic '
              'FROM session_answers AS a '
              'INNER JOIN questions AS q ON q.id = a.question_id '
              'WHERE a.selected_option_id IS NOT NULL'
              '$exclusion '
              'ORDER BY a.updated_at_ms ASC, a.session_id ASC, a.question_id ASC',
              variables: [
                for (final id in quarantineIds) Variable.withString(id),
              ],
            )
            .get();

    final attemptsByQuestion = <String, List<MasteryAttempt>>{};
    final subjectByQuestion = <String, String>{};
    final topicByQuestion = <String, String>{};
    final questionOrder = <String>[];
    final attemptsByTopic = <String, List<MasteryAttempt>>{};

    for (final row in rows) {
      final questionId = row.read<String>('questionId');
      final subjectId = row.read<String>('subjectId');
      final topic = row.read<String>('topic');
      final attempt = MasteryAttempt(
        correct: row.read<int>('correct') == 1,
        atMs: row.read<int>('atMs'),
      );
      final forQuestion = attemptsByQuestion.putIfAbsent(questionId, () {
        questionOrder.add(questionId);
        subjectByQuestion[questionId] = subjectId;
        topicByQuestion[questionId] = topic;
        return <MasteryAttempt>[];
      });
      forQuestion.add(attempt);
      attemptsByTopic
          .putIfAbsent(topicKey(subjectId, topic), () => <MasteryAttempt>[])
          .add(attempt);
    }

    final questionMasteries = [
      for (final questionId in questionOrder)
        questionMastery(
          questionId: questionId,
          subjectId: subjectByQuestion[questionId]!,
          topic: topicByQuestion[questionId]!,
          attemptsOldestFirst: attemptsByQuestion[questionId]!,
        ),
    ]..sort((a, b) => a.questionId.compareTo(b.questionId));

    final questionsByTopic = <String, List<QuestionMastery>>{};
    for (final question in questionMasteries) {
      questionsByTopic
          .putIfAbsent(
            topicKey(question.subjectId, question.topic),
            () => <QuestionMastery>[],
          )
          .add(question);
    }
    final topicMasteries = [
      for (final entry in questionsByTopic.entries)
        topicMastery(
          questions: entry.value,
          attemptsOldestFirst: attemptsByTopic[entry.key]!,
        ),
    ]..sort((a, b) {
      final bySubject = a.subjectId.compareTo(b.subjectId);
      return bySubject != 0 ? bySubject : a.topic.compareTo(b.topic);
    });

    final snapshot = MasterySnapshot(
      generatedAtMs: nowMs ?? DateTime.now().millisecondsSinceEpoch,
      questions: questionMasteries,
      topics: topicMasteries,
    );
    await database
        .into(database.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(
            key: storageKey,
            value: jsonEncode(snapshot.toJson()),
          ),
        );
    return snapshot;
  }

  /// Reads the last persisted snapshot, or [MasterySnapshot.empty] when none
  /// has been written yet.
  Future<MasterySnapshot> loadSnapshot() async {
    final row =
        await (database.select(database.appSettings)
          ..where((table) => table.key.equals(storageKey))).getSingleOrNull();
    if (row == null) return MasterySnapshot.empty;
    try {
      return MasterySnapshot.fromJson(
        (jsonDecode(row.value) as Map).cast<String, Object?>(),
      );
    } on Object {
      return MasterySnapshot.empty;
    }
  }
}
