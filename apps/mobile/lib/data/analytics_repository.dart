import 'package:drift/drift.dart';

import '../models/history_models.dart';
import '../models/study_models.dart';
import 'academic_quarantine.dart';
import 'database.dart';
import 'study_repository.dart';

/// Shared analytics / history queries over the same Drift tables used by
/// practice, Weak Areas, and cloud sync. Never invents statistics.
///
/// Questions whose answer key is academically quarantined
/// (`academicQuarantineQuestionIds`) are excluded from every *validated* figure
/// — attempts, correct counts, accuracy and topic aggregates — so a disputed
/// key can never move a score. The original answers and stored session results
/// are left untouched; only the derived figures change.
class AnalyticsRepository {
  AnalyticsRepository(this.database, this.studyRepository);

  final AppDatabase database;
  final StudyRepository studyRepository;

  /// `AND q.id NOT IN (?, ?, …)` fragment that drops quarantined questions.
  /// Empty when nothing is quarantined.
  static String get _quarantineFilter {
    if (academicQuarantineQuestionIds.isEmpty) return '';
    final placeholders = List.filled(
      academicQuarantineQuestionIds.length,
      '?',
    ).join(', ');
    return ' AND q.id NOT IN ($placeholders)';
  }

  static List<Variable<Object>> get _quarantineVariables => [
    for (final id in academicQuarantineQuestionIds) Variable.withString(id),
  ];

  /// Lists completed and abandoned sessions newest-first for History.
  Future<List<HistorySessionSummary>> listHistorySessions({
    SessionMode? modeFilter,
    String? subjectId,
    DateTime? from,
    DateTime? to,
  }) async {
    final sessions =
        await (database.select(database.studySessions)
              ..where((t) => t.status.isIn(['completed', 'abandoned']))
              ..orderBy([(t) => OrderingTerm.desc(t.updatedAtMs)]))
            .get();

    final summaries = <HistorySessionSummary>[];
    for (final session in sessions) {
      final mode = sessionModeFromStorage(session.mode);
      if (modeFilter != null && mode != modeFilter) continue;

      final started = DateTime.fromMillisecondsSinceEpoch(session.startedAtMs);
      final updated = DateTime.fromMillisecondsSinceEpoch(session.updatedAtMs);
      if (from != null && updated.isBefore(from)) continue;
      if (to != null && updated.isAfter(to)) continue;

      final links =
          await (database.select(database.sessionQuestions)
            ..where((t) => t.sessionId.equals(session.id))).get();
      if (links.isEmpty) continue;

      final questionIds = links.map((l) => l.questionId).toList();
      final questions =
          await (database.select(database.questions)
            ..where((t) => t.id.isIn(questionIds))).get();
      if (subjectId != null &&
          !questions.any((q) => q.subjectId == subjectId)) {
        continue;
      }

      final answers =
          await (database.select(database.sessionAnswers)
            ..where((t) => t.sessionId.equals(session.id))).get();
      final answerMap = {
        for (final a in answers) a.questionId: a.selectedOptionId,
      };

      // Original stored results cover every linked question. The eligible
      // breakdown drops academically quarantined questions from both the
      // numerator and the denominator.
      var correct = 0;
      var incorrect = 0;
      var unanswered = 0;
      var eligibleQuestionCount = 0;
      var eligibleCorrect = 0;
      var eligibleIncorrect = 0;
      var quarantinedQuestionCount = 0;
      final subjects = <String>{};
      final topics = <String>{};
      for (final q in questions) {
        subjects.add(q.subjectId);
        topics.add(q.topic);
        final selected = answerMap[q.id];
        final isQuarantined = academicQuarantineQuestionIds.contains(q.id);
        final answeredCorrectly =
            selected != null && selected == q.correctOptionId;
        if (selected == null) {
          unanswered++;
        } else if (answeredCorrectly) {
          correct++;
        } else {
          incorrect++;
        }
        if (isQuarantined) {
          quarantinedQuestionCount++;
          continue;
        }
        eligibleQuestionCount++;
        if (selected == null) {
          // Counts towards the eligible total but neither correct nor
          // incorrect, so unanswered reduces the timed-mock score only.
        } else if (answeredCorrectly) {
          eligibleCorrect++;
        } else {
          eligibleIncorrect++;
        }
      }

      // F3: a timed exam can only run to its persisted deadline. A submission
      // recorded after the deadline (for example the app was backgrounded past
      // expiry) is capped so history never shows more time than the exam had.
      // Early submissions keep their shorter, real duration. Untimed sessions
      // are unchanged.
      var endMs = session.updatedAtMs;
      final deadlineMs = session.deadlineAtMs;
      if (mode == SessionMode.timedMock &&
          deadlineMs != null &&
          endMs > deadlineMs) {
        endMs = deadlineMs;
      }
      final durationSeconds = ((endMs - session.startedAtMs) / 1000)
          .round()
          .clamp(0, 86400 * 7);

      summaries.add(
        HistorySessionSummary(
          id: session.id,
          startedAt: started,
          updatedAt: updated,
          status: session.status,
          mode: mode,
          questionCount: questions.length,
          correct: correct,
          incorrect: incorrect,
          unanswered: unanswered,
          eligibleQuestionCount: eligibleQuestionCount,
          eligibleCorrect: eligibleCorrect,
          eligibleIncorrect: eligibleIncorrect,
          quarantinedQuestionCount: quarantinedQuestionCount,
          subjectIds: subjects.toList()..sort(),
          topics: topics.toList()..sort(),
          durationSeconds: durationSeconds,
          hasPomodoro:
              session.pomodoroFocusSeconds != null &&
              session.pomodoroBreakSeconds != null,
          pomodoroCyclesCompleted: session.pomodoroCyclesCompleted,
        ),
      );
    }
    return summaries;
  }

  Future<AnalyticsSummary> loadAnalyticsSummary({
    DateTime? from,
    DateTime? to,
  }) async {
    final progress = await studyRepository.loadStudyProgress();
    final topicStats = await studyRepository.topicPerformance();

    final quarantineCount = academicQuarantineQuestionIds.length;

    // Overall answered counts from the same source Weak Areas uses, with
    // quarantined questions removed from both counts.
    final overall =
        await database
            .customSelect(
              'SELECT COUNT(*) AS attempted, '
              'SUM(CASE WHEN a.selected_option_id = q.correct_option_id '
              'THEN 1 ELSE 0 END) AS correct '
              'FROM session_answers AS a '
              'INNER JOIN questions AS q ON q.id = a.question_id '
              'WHERE a.selected_option_id IS NOT NULL'
              '$_quarantineFilter',
              variables: _quarantineVariables,
            )
            .getSingle();
    final totalAttempted = overall.read<int>('attempted');
    final correct = overall.readNullable<int>('correct') ?? 0;
    final incorrect = totalAttempted - correct;

    // Answers excluded from the validated counts because their key is pending
    // academic review. Reported so the UI can explain the exclusion.
    var excludedQuarantinedAttempts = 0;
    if (quarantineCount > 0) {
      final excluded =
          await database
              .customSelect(
                'SELECT COUNT(*) AS excluded '
                'FROM session_answers AS a '
                'INNER JOIN questions AS q ON q.id = a.question_id '
                'WHERE a.selected_option_id IS NOT NULL'
                ' AND q.id IN (${List.filled(quarantineCount, '?').join(', ')})',
                variables: _quarantineVariables,
              )
              .getSingle();
      excludedQuarantinedAttempts = excluded.read<int>('excluded');
    }

    final subjectRows =
        await database
            .customSelect(
              'SELECT q.subject_id AS subjectId, COUNT(*) AS attempted, '
              'SUM(CASE WHEN a.selected_option_id = q.correct_option_id '
              'THEN 1 ELSE 0 END) AS correct '
              'FROM session_answers AS a '
              'INNER JOIN questions AS q ON q.id = a.question_id '
              'WHERE a.selected_option_id IS NOT NULL'
              '$_quarantineFilter '
              'GROUP BY q.subject_id',
              variables: _quarantineVariables,
            )
            .get();
    final subjectStats = [
      for (final row in subjectRows)
        SubjectPerformance(
          subjectId: row.read<String>('subjectId'),
          attempted: row.read<int>('attempted'),
          correct: row.readNullable<int>('correct') ?? 0,
        ),
    ]..sort((a, b) => a.accuracy.compareTo(b.accuracy));

    // Study time from completed sessions only.
    final sessionRows =
        await (database.select(database.studySessions)
          ..where((t) => t.status.equals('completed'))).get();
    var totalStudySeconds = 0;
    for (final s in sessionRows) {
      final secs = ((s.updatedAtMs - s.startedAtMs) / 1000).round();
      if (secs > 0 && secs < 86400 * 7) totalStudySeconds += secs;
    }

    // Daily attempted (last 30 days of activity), quarantined excluded.
    final now = DateTime.now();
    final tzOffsetMs = now.timeZoneOffset.inMilliseconds;
    final dayRows =
        await database
            .customSelect(
              'SELECT (a.updated_at_ms + ?) / 86400000 AS day, COUNT(*) AS n '
              'FROM session_answers AS a '
              'INNER JOIN questions AS q ON q.id = a.question_id '
              'WHERE a.selected_option_id IS NOT NULL'
              '$_quarantineFilter '
              'GROUP BY day',
              variables: [
                Variable.withInt(tzOffsetMs),
                ..._quarantineVariables,
              ],
            )
            .get();
    final daily = <String, int>{};
    for (final row in dayRows) {
      final dayIndex = row.read<int>('day');
      final date = DateTime.fromMillisecondsSinceEpoch(
        dayIndex * 86400000 - tzOffsetMs,
      );
      final key =
          '${date.year.toString().padLeft(4, '0')}-'
          '${date.month.toString().padLeft(2, '0')}-'
          '${date.day.toString().padLeft(2, '0')}';
      daily[key] = row.read<int>('n');
    }

    final weekAgo = now.subtract(const Duration(days: 7));
    final monthAgo = now.subtract(const Duration(days: 30));
    final weeklyAccuracy = await _accuracySince(weekAgo);
    final monthlyAccuracy = await _accuracySince(monthAgo);

    return AnalyticsSummary(
      totalAttempted: totalAttempted,
      correct: correct,
      incorrect: incorrect,
      excludedQuarantinedAttempts: excludedQuarantinedAttempts,
      completedSessions: progress.completedSessions,
      currentStreakDays: progress.streakDays,
      bestStreakDays: progress.bestStreakDays,
      totalStudySeconds: totalStudySeconds,
      subjectStats: subjectStats,
      topicStats: topicStats,
      dailyAttempted: daily,
      weeklyAccuracy: weeklyAccuracy,
      monthlyAccuracy: monthlyAccuracy,
    );
  }

  Future<double> _accuracySince(DateTime since) async {
    final row =
        await database
            .customSelect(
              'SELECT COUNT(*) AS attempted, '
              'SUM(CASE WHEN a.selected_option_id = q.correct_option_id '
              'THEN 1 ELSE 0 END) AS correct '
              'FROM session_answers AS a '
              'INNER JOIN questions AS q ON q.id = a.question_id '
              'WHERE a.selected_option_id IS NOT NULL '
              'AND a.updated_at_ms >= ?'
              '$_quarantineFilter',
              variables: [
                Variable.withInt(since.millisecondsSinceEpoch),
                ..._quarantineVariables,
              ],
            )
            .getSingle();
    final attempted = row.read<int>('attempted');
    if (attempted == 0) return 0;
    final correct = row.readNullable<int>('correct') ?? 0;
    return correct * 100 / attempted;
  }
}
