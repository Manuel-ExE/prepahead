import 'package:drift/drift.dart';

import '../models/history_models.dart';
import '../models/study_models.dart';
import '../models/student_progress.dart';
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
                ..where((t) => t.sessionId.equals(session.id)))
              .get();
      if (links.isEmpty) continue;

      final questionIds = links.map((l) => l.questionId).toList();
      final questions =
          await (database.select(database.questions)
                ..where((t) => t.id.isIn(questionIds)))
              .get();
      if (subjectId != null &&
          !questions.any((q) => q.subjectId == subjectId)) {
        continue;
      }

      final answers =
          await (database.select(database.sessionAnswers)
                ..where((t) => t.sessionId.equals(session.id)))
              .get();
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

      final durationSeconds =
          ((session.updatedAtMs - session.startedAtMs) / 1000)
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
    final topicStats = await studyRepository.topicPerformance();

    // Overall answered counts from the same source Weak Areas uses.
    final overall =
        await database
            .customSelect(
              'SELECT COUNT(*) AS attempted, '
              'SUM(CASE WHEN a.selected_option_id = q.correct_option_id '
              'THEN 1 ELSE 0 END) AS correct '
              'FROM session_answers AS a '
              'INNER JOIN questions AS q ON q.id = a.question_id '
              'WHERE a.selected_option_id IS NOT NULL',
            )
            .getSingle();
    final totalAttempted = overall.read<int>('attempted');
    final correct = overall.read<int>('correct') ?? 0;
    final incorrect = totalAttempted - correct;

    final subjectRows =
        await database
            .customSelect(
              'SELECT q.subject_id AS subjectId, COUNT(*) AS attempted, '
              'SUM(CASE WHEN a.selected_option_id = q.correct_option_id '
              'THEN 1 ELSE 0 END) AS correct '
              'FROM session_answers AS a '
              'INNER JOIN questions AS q ON q.id = a.question_id '
              'WHERE a.selected_option_id IS NOT NULL '
              'GROUP BY q.subject_id',
            )
            .get();
    final subjectStats =
        [
          for (final row in subjectRows)
            SubjectPerformance(
              subjectId: row.read<String>('subjectId'),
              attempted: row.read<int>('attempted'),
              correct: row.read<int>('correct') ?? 0,
            ),
        ]..sort((a, b) => a.accuracy.compareTo(b.accuracy));

    // Study time from completed sessions only.
    final sessionRows =
        await (database.select(database.studySessions)
              ..where((t) => t.status.equals('completed')))
            .get();
    var totalStudySeconds = 0;
    for (final s in sessionRows) {
      final secs = ((s.updatedAtMs - s.startedAtMs) / 1000).round();
      if (secs > 0 && secs < 86400 * 7) totalStudySeconds += secs;
    }

    // Daily attempted (last 30 days of activity).
    final now = DateTime.now();
    final tzOffsetMs = now.timeZoneOffset.inMilliseconds;
    final dayRows =
        await database
            .customSelect(
              'SELECT (a.updated_at_ms + ?) / 86400000 AS day, COUNT(*) AS n '
              'FROM session_answers AS a '
              'WHERE a.selected_option_id IS NOT NULL '
              'GROUP BY day',
              variables: [Variable.withInt(tzOffsetMs)],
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
              'AND a.updated_at_ms >= ?',
              variables: [Variable.withInt(since.millisecondsSinceEpoch)],
            )
            .getSingle();
    final attempted = row.read<int>('attempted');
    if (attempted == 0) return 0;
    final correct = row.read<int>('correct') ?? 0;
    return correct * 100 / attempted;
  }
}
