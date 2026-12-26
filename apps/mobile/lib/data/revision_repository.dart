import 'dart:convert';

import 'package:drift/drift.dart';

import '../models/revision.dart';
import '../models/spaced_repetition.dart';
import '../models/study_models.dart';
import 'content_safety.dart';
import 'database.dart';
import 'mastery_repository.dart';

/// Smart revision: a single, explainable queue of previously attempted
/// questions that still need practice.
///
/// This deliberately reuses the two systems that already exist instead of
/// inventing parallel ones:
///
///  * The **mastery engine** ([MasteryRepository]) supplies the objective,
///    recency-weighted view of how well each question and topic is known.
///  * **Spaced repetition** (`SpacedRepetitionSchedule`, the same SM-2-inspired
///    logic the flashcard deck uses) decides when a question comes back.
///
/// Tailoring is kept local by storing revision schedules under
/// [storageKey] in the existing `AppSettings` table, exactly like the flashcard
/// deck. The flashcard deck's own schedules are never read or written here, so
/// existing flashcard behaviour is untouched.
///
/// Every figure is derived from the immutable `session_answers` log; nothing
/// about a student's answers or sessions is ever rewritten, and no schema
/// migration is required. The queue is fully functional offline.
class RevisionRepository {
  RevisionRepository(this.database, {MasteryRepository? mastery})
    : mastery = mastery ?? MasteryRepository(database);

  final AppDatabase database;
  final MasteryRepository mastery;

  static const String storageKey = 'study_tools_revision_v1';

  /// How strongly recent incorrect answers pull a question up the queue.
  static const double incorrectWeight = 50.0;

  /// Extra weight when the *most recent* attempt was wrong.
  static const double recentIncorrectBonus = 12.0;

  /// A scheduled question that has come due is nudged up…
  static const double dueBonus = 15.0;

  /// …while one that is still fresh is pushed well back, so questions the
  /// student recently answered correctly are not repeated needlessly.
  static const double notDuePenalty = -20.0;

  /// A small nudge for questions with too little evidence to classify yet — they
  /// are surfaced as "needs more data", never as a fabricated mastery level.
  static const double needsMoreDataBonus = 4.0;

  /// Topic weakness (measured mastery of the owning topic).
  static const double weakTopicCriticalBonus = 30.0;
  static const double weakTopicWeakBonus = 18.0;
  static const double weakTopicDevelopingBonus = 6.0;
  static const double weakTopicInsufficientBonus = 10.0;

  /// Below this recency-weighted accuracy a classified question reads as
  /// "low mastery".
  static const double lowMasteryThreshold = 0.6;

  /// Whether a question still needs practice at all. A question that is truly
  /// mastered — classified strong/excellent, answered correctly last time and
  /// not scheduled for review — drops out, which is how correct answers
  /// progressively reduce revision frequency.
  static bool needsPractice({
    required TopicStrength questionLevel,
    required bool lastAttemptCorrect,
    required bool isDue,
  }) {
    final mastered =
        questionLevel == TopicStrength.strong ||
        questionLevel == TopicStrength.excellent;
    return !mastered || isDue || !lastAttemptCorrect;
  }

  /// Deterministic priority score; higher means revise sooner.
  static double priorityFor({
    required double weightedScore,
    required bool lastAttemptCorrect,
    required TopicStrength questionLevel,
    required TopicStrength? topicLevel,
    required bool isScheduled,
    required bool isDue,
  }) {
    var priority = (1 - weightedScore) * incorrectWeight;
    if (!lastAttemptCorrect) priority += recentIncorrectBonus;
    switch (topicLevel) {
      case TopicStrength.critical:
        priority += weakTopicCriticalBonus;
      case TopicStrength.weak:
        priority += weakTopicWeakBonus;
      case TopicStrength.developing:
        priority += weakTopicDevelopingBonus;
      case TopicStrength.insufficientData:
        priority += weakTopicInsufficientBonus;
      case TopicStrength.strong:
      case TopicStrength.excellent:
      case null:
        break;
    }
    if (isScheduled) priority += isDue ? dueBonus : notDuePenalty;
    if (questionLevel == TopicStrength.insufficientData) {
      priority += needsMoreDataBonus;
    }
    return priority;
  }

  /// The reasons a question is in the queue, in a stable order.
  static List<RevisionReason> reasonsFor({
    required int attempts,
    required int correct,
    required bool lastAttemptCorrect,
    required double weightedScore,
    required TopicStrength questionLevel,
    required TopicStrength? topicLevel,
    required bool isScheduled,
    required bool isDue,
  }) {
    final reasons = <RevisionReason>[];
    if (correct < attempts) reasons.add(RevisionReason.incorrect);
    if (!lastAttemptCorrect) reasons.add(RevisionReason.recentIncorrect);
    if (topicLevel == TopicStrength.critical ||
        topicLevel == TopicStrength.weak) {
      reasons.add(RevisionReason.weakTopic);
    }
    if (questionLevel != TopicStrength.insufficientData &&
        weightedScore < lowMasteryThreshold) {
      reasons.add(RevisionReason.lowMastery);
    }
    if (isScheduled && isDue) reasons.add(RevisionReason.dueForRevision);
    if (questionLevel == TopicStrength.insufficientData) {
      reasons.add(RevisionReason.needsMoreData);
    }
    // Never leave an item unexplained.
    if (reasons.isEmpty) reasons.add(RevisionReason.needsMoreData);
    return reasons;
  }

  /// Question IDs to load into a revision session, most urgent first and due
  /// questions ahead of fresh ones. Deterministic for a given queue.
  static List<String> orderedQuestionIds(
    RevisionQueue queue, {
    int limit = 20,
  }) {
    final sorted = [...queue.items]..sort((a, b) {
      if (a.isDue != b.isDue) return a.isDue ? -1 : 1;
      final byPriority = b.priority.compareTo(a.priority);
      if (byPriority != 0) return byPriority;
      return a.questionId.compareTo(b.questionId);
    });
    return [
      for (final item in sorted.take(limit.clamp(1, 100))) item.questionId,
    ];
  }

  /// Builds the revision queue for the current [subjectId]/[topic] scope.
  ///
  /// Mastery is rebuilt from the answer log first, so a stale cached snapshot
  /// can never drive recommendations. Questions blocked from new sessions
  /// (content-safety flags and the 16 academically quarantined IDs) are
  /// excluded; their stored rows, keys and history are left untouched.
  Future<RevisionQueue> buildQueue({
    String? subjectId,
    String? topic,
    int limit = 20,
    int? nowMs,
  }) async {
    final now = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    final snapshot = await mastery.rebuild(nowMs: now);

    final blocked = blockedQuestionIds.toList();
    final exclusion =
        blocked.isEmpty
            ? ''
            : ' AND q.id NOT IN (${List.filled(blocked.length, '?').join(', ')})';
    final rows =
        await database
            .customSelect(
              'SELECT a.question_id AS questionId, '
              'CASE WHEN a.selected_option_id = q.correct_option_id '
              'THEN 1 ELSE 0 END AS correct, '
              'q.subject_id AS subjectId, q.topic AS topic '
              'FROM session_answers AS a '
              'INNER JOIN questions AS q ON q.id = a.question_id '
              'WHERE a.selected_option_id IS NOT NULL'
              '$exclusion '
              'ORDER BY a.updated_at_ms ASC, a.session_id ASC, a.question_id ASC',
              variables: [for (final id in blocked) Variable.withString(id)],
            )
            .get();

    final order = <String>[];
    final subjectByQuestion = <String, String>{};
    final topicByQuestion = <String, String>{};
    final lastCorrectByQuestion = <String, bool>{};
    for (final row in rows) {
      final questionId = row.read<String>('questionId');
      if (!subjectByQuestion.containsKey(questionId)) {
        order.add(questionId);
        subjectByQuestion[questionId] = row.read<String>('subjectId');
        topicByQuestion[questionId] = row.read<String>('topic');
      }
      // Rows are oldest-first, so the last write per question is the latest.
      lastCorrectByQuestion[questionId] = row.read<int>('correct') == 1;
    }

    final questionById = await _loadQuestions(order);
    final schedules = await _readSchedules();
    final items = <RevisionItem>[];
    for (final questionId in order) {
      final question = questionById[questionId];
      if (question == null) continue;
      final questionSubject = subjectByQuestion[questionId]!;
      final questionTopic = topicByQuestion[questionId]!;
      if (subjectId != null && questionSubject != subjectId) continue;
      if (topic != null && questionTopic != topic) continue;

      final questionMastery = snapshot.question(questionId);
      // Mastery is only missing for unreadable rows; skip rather than guess.
      if (questionMastery == null) continue;

      final topicMastery = snapshot.topicMastery(
        questionSubject,
        questionTopic,
      );
      final lastAttemptCorrect = lastCorrectByQuestion[questionId]!;

      final scheduleJson = schedules[questionId];
      final isScheduled = scheduleJson != null;
      final schedule =
          isScheduled ? SpacedRepetitionSchedule.fromJson(scheduleJson) : null;
      final isDue = schedule == null || schedule.isDue(nowMs: now);

      if (!needsPractice(
        questionLevel: questionMastery.level,
        lastAttemptCorrect: lastAttemptCorrect,
        isDue: isDue,
      )) {
        continue;
      }

      items.add(
        RevisionItem(
          question: question,
          priority: priorityFor(
            weightedScore: questionMastery.weightedScore,
            lastAttemptCorrect: lastAttemptCorrect,
            questionLevel: questionMastery.level,
            topicLevel: topicMastery?.level,
            isScheduled: isScheduled,
            isDue: isDue,
          ),
          reasons: reasonsFor(
            attempts: questionMastery.attempts,
            correct: questionMastery.correct,
            lastAttemptCorrect: lastAttemptCorrect,
            weightedScore: questionMastery.weightedScore,
            questionLevel: questionMastery.level,
            topicLevel: topicMastery?.level,
            isScheduled: isScheduled,
            isDue: isDue,
          ),
          mastery: questionMastery,
          topicMastery: topicMastery,
          lastAttemptCorrect: lastAttemptCorrect,
          isDue: isDue,
          dueAtMs: schedule?.dueAtMs,
        ),
      );
    }

    items.sort((a, b) {
      final byPriority = b.priority.compareTo(a.priority);
      if (byPriority != 0) return byPriority;
      return a.questionId.compareTo(b.questionId);
    });

    return RevisionQueue(
      items: items.take(limit < 0 ? 0 : limit).toList(),
      generatedAtMs: now,
    );
  }

  /// Applies the outcomes of a revision session to each question's revision
  /// schedule: a correct answer schedules the next review further out, an
  /// incorrect one brings it straight back. Ids blocked from new sessions are
  /// skipped, and the answer log itself is never modified.
  Future<void> applyRevisionOutcomes(String sessionId) async {
    final rows =
        await database
            .customSelect(
              'SELECT a.question_id AS questionId, a.updated_at_ms AS atMs, '
              'CASE WHEN a.selected_option_id = q.correct_option_id '
              'THEN 1 ELSE 0 END AS correct '
              'FROM session_answers AS a '
              'INNER JOIN questions AS q ON q.id = a.question_id '
              'WHERE a.session_id = ? AND a.selected_option_id IS NOT NULL '
              'ORDER BY a.updated_at_ms ASC, a.question_id ASC',
              variables: [Variable.withString(sessionId)],
            )
            .get();
    if (rows.isEmpty) return;

    await database.transaction(() async {
      final schedules = await _readSchedules();
      for (final row in rows) {
        final questionId = row.read<String>('questionId');
        if (isQuestionBlockedFromSessions(questionId)) continue;
        final atMs = row.read<int>('atMs');
        final correct = row.read<int>('correct') == 1;
        final current =
            schedules.containsKey(questionId)
                ? SpacedRepetitionSchedule.fromJson(schedules[questionId]!)
                : SpacedRepetitionSchedule.newCard(nowMs: atMs);
        schedules[questionId] =
            current
                .review(
                  correct ? RecallRating.good : RecallRating.again,
                  nowMs: atMs,
                )
                .toJson();
      }
      await _writeSchedules(schedules);
    });
  }

  /// The stored revision schedule for [questionId], or null when none exists.
  Future<SpacedRepetitionSchedule?> loadSchedule(String questionId) async {
    final schedules = await _readSchedules();
    final json = schedules[questionId];
    return json == null ? null : SpacedRepetitionSchedule.fromJson(json);
  }

  /// Number of questions currently tracked by smart revision.
  Future<int> scheduledCount() async => (await _readSchedules()).length;

  Future<Map<String, StudyQuestion>> _loadQuestions(List<String> ids) async {
    if (ids.isEmpty) return const {};
    final rows =
        await (database.select(database.questions)
          ..where((table) => table.id.isIn(ids))).get();
    return {for (final row in rows) row.id: StudyQuestion.fromRow(row)};
  }

  Future<Map<String, Map<String, dynamic>>> _readSchedules() async {
    final row =
        await (database.select(database.appSettings)
          ..where((table) => table.key.equals(storageKey))).getSingleOrNull();
    if (row == null) return {};
    try {
      final decoded = jsonDecode(row.value);
      if (decoded is! Map) return {};
      final result = <String, Map<String, dynamic>>{};
      for (final entry in decoded.entries) {
        if (entry.key is String && entry.value is Map) {
          result[entry.key as String] = Map<String, dynamic>.from(
            entry.value as Map,
          );
        }
      }
      return result;
    } on FormatException {
      return {};
    } on TypeError {
      return {};
    }
  }

  Future<void> _writeSchedules(
    Map<String, Map<String, dynamic>> schedules,
  ) async {
    await database
        .into(database.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(
            key: storageKey,
            value: jsonEncode(schedules),
          ),
        );
  }
}
