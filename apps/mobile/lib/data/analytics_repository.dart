import 'package:drift/drift.dart';

import '../models/history_models.dart';
import '../models/study_models.dart';
import 'database.dart';
import 'study_repository.dart';

/// Shared analytics / history queries over the same Drift tables used by
/// practice, Weak Areas, and cloud sync. Never invents statistics.
class AnalyticsRepository {
  AnalyticsRepository(this.database, this.studyRepository);

  final AppDatabase database;
  final StudyRepository studyRepository;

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

      var correct = 0;
      var incorrect = 0;
      var unanswered = 0;
      final subjects = <String>{};
      final topics = <String>{};
      for (final q in questions) {
        subjects.add(q.subjectId);
        topics.add(q.topic);
        final selected = answerMap[q.id];
        if (selected == null) {
          unanswered++;
        } else if (selected == q.correctOptionId) {
          correct++;
        } else {
          incorrect++;
        }
      }

      final durationSeconds = ((session.updatedAtMs - session.startedAtMs) /
              1000)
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

    // Optional date-range filter applied to every answer-based query.
    final dateClause = StringBuffer();
    final dateVars = <Variable>[];
    if (from != null) {
      dateClause.write(' AND a.updated_at_ms >= ?');
      dateVars.add(Variable.withInt(from.millisecondsSinceEpoch));
    }
    if (to != null) {
      dateClause.write(' AND a.updated_at_ms <= ?');
      dateVars.add(Variable.withInt(to.millisecondsSinceEpoch));
    }

    final topicStats =
        from != null || to != null
            ? await _topicPerformanceBetween(from, to)
            : await studyRepository.topicPerformance();

    // Overall answered counts from the same source Weak Areas uses.
    final overall =
        await database
            .customSelect(
              'SELECT COUNT(*) AS attempted, '
              'SUM(CASE WHEN a.selected_option_id = q.correct_option_id '
              'THEN 1 ELSE 0 END) AS correct '
              'FROM session_answers AS a '
              'INNER JOIN questions AS q ON q.id = a.question_id '
              'WHERE a.selected_option_id IS NOT NULL$dateClause',
              variables: dateVars,
            )
            .getSingle();
    final totalAttempted = overall.read<int>('attempted');
    final correct = overall.read<int>('correct');
    final incorrect = totalAttempted - correct;

    final subjectRows =
        await database
            .customSelect(
              'SELECT q.subject_id AS subjectId, COUNT(*) AS attempted, '
              'SUM(CASE WHEN a.selected_option_id = q.correct_option_id '
              'THEN 1 ELSE 0 END) AS correct '
              'FROM session_answers AS a '
              'INNER JOIN questions AS q ON q.id = a.question_id '
              'WHERE a.selected_option_id IS NOT NULL$dateClause '
              'GROUP BY q.subject_id',
              variables: dateVars,
            )
            .get();
    final subjectStats = [
      for (final row in subjectRows)
        SubjectPerformance(
          subjectId: row.read<String>('subjectId'),
          attempted: row.read<int>('attempted'),
          correct: row.read<int>('correct'),
        ),
    ]..sort((a, b) => a.accuracy.compareTo(b.accuracy));

    // Study time from completed sessions only.
    var sessionQuery = database.select(database.studySessions)
      ..where((t) => t.status.equals('completed'));
    if (from != null) {
      sessionQuery =
          sessionQuery..where(
            (t) =>
                t.updatedAtMs.isBiggerOrEqualValue(from.millisecondsSinceEpoch),
          );
    }
    if (to != null) {
      sessionQuery =
          sessionQuery..where(
            (t) =>
                t.updatedAtMs.isSmallerOrEqualValue(to.millisecondsSinceEpoch),
          );
    }
    final sessionRows = await sessionQuery.get();
    var totalStudySeconds = 0;
    for (final s in sessionRows) {
      final secs = ((s.updatedAtMs - s.startedAtMs) / 1000).round();
      if (secs > 0 && secs < 86400 * 7) totalStudySeconds += secs;
    }

    // Daily chart is a calendar window, not the last 14 dates with activity.
    final now = DateTime.now();
    final tzOffsetMs = now.timeZoneOffset.inMilliseconds;
    final today = DateTime(now.year, now.month, now.day);
    final latestWindowStart = today.subtract(const Duration(days: 13));
    final dailyFrom =
        from != null && from.isAfter(latestWindowStart)
            ? from
            : latestWindowStart;
    final dailyTo = to ?? now;
    final dayRows =
        await database
            .customSelect(
              'SELECT (a.updated_at_ms + ?) / 86400000 AS day, COUNT(*) AS n '
              'FROM session_answers AS a '
              'WHERE a.selected_option_id IS NOT NULL '
              'AND a.updated_at_ms >= ? AND a.updated_at_ms <= ? '
              'GROUP BY day',
              variables: [
                Variable.withInt(tzOffsetMs),
                Variable.withInt(dailyFrom.millisecondsSinceEpoch),
                Variable.withInt(dailyTo.millisecondsSinceEpoch),
              ],
            )
            .get();
    final daily = <String, int>{};
    final firstDay = DateTime(dailyFrom.year, dailyFrom.month, dailyFrom.day);
    final lastDay = DateTime(dailyTo.year, dailyTo.month, dailyTo.day);
    for (
      var day = firstDay;
      !day.isAfter(lastDay);
      day = DateTime(day.year, day.month, day.day + 1)
    ) {
      daily[_dateKey(day)] = 0;
    }
    for (final row in dayRows) {
      final dayIndex = row.read<int>('day');
      final date = DateTime.fromMillisecondsSinceEpoch(
        dayIndex * 86400000 - tzOffsetMs,
      );
      daily[_dateKey(date)] = row.read<int>('n');
    }

    final weekAgo = now.subtract(const Duration(days: 7));
    final monthAgo = now.subtract(const Duration(days: 30));
    final weeklyAccuracy = await _accuracySince(weekAgo);
    final monthlyAccuracy = await _accuracySince(monthAgo);
    final weeklyTrend = await _weeklyTrend(weeks: 8);

    return AnalyticsSummary(
      totalAttempted: totalAttempted,
      correct: correct,
      incorrect: incorrect,
      completedSessions: progress.completedSessions,
      currentStreakDays: progress.streakDays,
      bestStreakDays: progress.bestStreakDays,
      totalStudySeconds: totalStudySeconds,
      subjectStats: subjectStats,
      topicStats: topicStats,
      dailyAttempted: daily,
      weeklyAccuracy: weeklyAccuracy,
      monthlyAccuracy: monthlyAccuracy,
      weeklyTrend: weeklyTrend,
    );
  }

  /// Topic stats restricted to answers inside [from]/[to] (either nullable).
  Future<List<TopicStat>> _topicPerformanceBetween(
    DateTime? from,
    DateTime? to,
  ) async {
    final dateClause = StringBuffer();
    final dateVars = <Variable>[];
    if (from != null) {
      dateClause.write(' AND a.updated_at_ms >= ?');
      dateVars.add(Variable.withInt(from.millisecondsSinceEpoch));
    }
    if (to != null) {
      dateClause.write(' AND a.updated_at_ms <= ?');
      dateVars.add(Variable.withInt(to.millisecondsSinceEpoch));
    }
    final rows =
        await database
            .customSelect(
              'SELECT q.subject_id AS subjectId, q.topic AS topic, '
              'COUNT(*) AS attempted, '
              'SUM(CASE WHEN a.selected_option_id = q.correct_option_id '
              'THEN 1 ELSE 0 END) AS correct '
              'FROM session_answers AS a '
              'INNER JOIN questions AS q ON q.id = a.question_id '
              'WHERE a.selected_option_id IS NOT NULL$dateClause '
              'GROUP BY q.subject_id, q.topic',
              variables: dateVars,
            )
            .get();
    return [
      for (final row in rows)
        TopicStat(
          topic: row.read<String>('topic'),
          subjectId: row.read<String>('subjectId'),
          attempted: row.read<int>('attempted'),
          correct: row.read<int>('correct'),
        ),
    ];
  }

  /// Accuracy per ISO week for the last [weeks] weeks, oldest first.
  Future<List<WeeklyAccuracy>> _weeklyTrend({required int weeks}) async {
    final now = DateTime.now();
    final tzOffsetMs = now.timeZoneOffset.inMilliseconds;
    // Week starts on Monday.
    final today = DateTime(now.year, now.month, now.day);
    final currentWeekStart = today.subtract(Duration(days: today.weekday - 1));
    final rows =
        await database
            .customSelect(
              'SELECT ((a.updated_at_ms + ? + 259200000) / 604800000) AS week, '
              'COUNT(*) AS attempted, '
              'SUM(CASE WHEN a.selected_option_id = q.correct_option_id '
              'THEN 1 ELSE 0 END) AS correct '
              'FROM session_answers AS a '
              'INNER JOIN questions AS q ON q.id = a.question_id '
              'WHERE a.selected_option_id IS NOT NULL '
              'GROUP BY week ORDER BY week',
              variables: [Variable.withInt(tzOffsetMs)],
            )
            .get();
    final trend = <WeeklyAccuracy>[];
    for (var i = weeks - 1; i >= 0; i--) {
      final weekStart = currentWeekStart.subtract(Duration(days: 7 * i));
      final weekStartMs = weekStart.millisecondsSinceEpoch + tzOffsetMs;
      // Unix time weeks begin on Thursday; shift three days to align on Monday.
      final weekIndex = (weekStartMs + 259200000) ~/ 604800000;
      final match =
          rows.where((r) => r.read<int>('week') == weekIndex).toList();
      final attempted = match.isEmpty ? 0 : match.first.read<int>('attempted');
      if (attempted == 0) continue;
      final correct = match.first.read<int>('correct');
      trend.add(
        WeeklyAccuracy(
          weekStart: weekStart,
          attempted: attempted,
          accuracy: correct * 100 / attempted,
        ),
      );
    }
    return trend;
  }

  String _dateKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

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
              'AND a.updated_at_ms >= ?',
              variables: [Variable.withInt(since.millisecondsSinceEpoch)],
            )
            .getSingle();
    final attempted = row.read<int>('attempted');
    if (attempted == 0) return 0;
    final correct = row.read<int>('correct');
    return correct * 100 / attempted;
  }
}
