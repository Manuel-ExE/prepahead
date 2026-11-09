import 'study_models.dart';

/// One completed (or abandoned) study session for the History page.
class HistorySessionSummary {
  const HistorySessionSummary({
    required this.id,
    required this.startedAt,
    required this.updatedAt,
    required this.status,
    required this.mode,
    required this.questionCount,
    required this.correct,
    required this.incorrect,
    required this.unanswered,
    required this.subjectIds,
    required this.topics,
    required this.durationSeconds,
    this.hasPomodoro = false,
    this.pomodoroCyclesCompleted = 0,
  });

  final String id;
  final DateTime startedAt;
  final DateTime updatedAt;
  final String status;
  final SessionMode mode;
  final int questionCount;
  final int correct;
  final int incorrect;
  final int unanswered;
  final List<String> subjectIds;
  final List<String> topics;
  final int durationSeconds;
  final bool hasPomodoro;
  final int pomodoroCyclesCompleted;

  int get answered => correct + incorrect;
  double get accuracy => answered == 0 ? 0 : correct * 100 / answered;

  String get activityLabel {
    if (hasPomodoro) return 'Pomodoro';
    return switch (mode) {
      SessionMode.timedMock => 'Mock exam',
      SessionMode.practice => 'Practice',
    };
  }

  String get subjectsLabel {
    if (subjectIds.isEmpty) return 'Mixed';
    return subjectIds.map(displaySubjectName).join(', ');
  }
}

/// Aggregate analytics computed from session_answers + study_sessions.
class AnalyticsSummary {
  const AnalyticsSummary({
    required this.totalAttempted,
    required this.correct,
    required this.incorrect,
    required this.completedSessions,
    required this.currentStreakDays,
    required this.bestStreakDays,
    required this.totalStudySeconds,
    required this.subjectStats,
    required this.topicStats,
    required this.dailyAttempted,
    required this.weeklyAccuracy,
    required this.monthlyAccuracy,
    this.weeklyTrend = const [],
  });

  final int totalAttempted;
  final int correct;
  final int incorrect;
  final int completedSessions;
  final int currentStreakDays;
  final int bestStreakDays;
  final int totalStudySeconds;
  final List<SubjectPerformance> subjectStats;
  final List<TopicStat> topicStats;

  /// dayKey (yyyy-MM-dd) -> attempted count
  final Map<String, int> dailyAttempted;

  final double weeklyAccuracy;
  final double monthlyAccuracy;

  /// Accuracy per week for the last 8 weeks (oldest first). Empty weeks are
  /// skipped so the chart reflects real activity only.
  final List<WeeklyAccuracy> weeklyTrend;

  double get overallAccuracy =>
      totalAttempted == 0 ? 0 : correct * 100 / totalAttempted;

  /// Approximate average seconds per answered question from total study time.
  double? get averageSecondsPerAnswer {
    if (totalAttempted == 0 || totalStudySeconds <= 0) return null;
    return totalStudySeconds / totalAttempted;
  }

  int get totalStudyMinutes => totalStudySeconds ~/ 60;
}

/// Accuracy for one ISO week, computed from real answers only.
class WeeklyAccuracy {
  const WeeklyAccuracy({
    required this.weekStart,
    required this.attempted,
    required this.accuracy,
  });

  final DateTime weekStart;
  final int attempted;
  final double accuracy;

  String get label {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${weekStart.day} ${months[weekStart.month - 1]}';
  }
}

class SubjectPerformance {
  const SubjectPerformance({
    required this.subjectId,
    required this.attempted,
    required this.correct,
  });

  final String subjectId;
  final int attempted;
  final int correct;

  int get incorrect => attempted - correct;
  double get accuracy => attempted == 0 ? 0 : correct * 100 / attempted;
  String get name => displaySubjectName(subjectId);
}
