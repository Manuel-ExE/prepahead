import 'study_models.dart';

/// One completed (or abandoned) study session for the History page.
///
/// [correct], [incorrect], [unanswered] and [questionCount] are the *original
/// stored results* covering every linked question, exactly as the attempt was
/// saved. They are never recomputed so historical attempts stay intact.
///
/// The `eligible*` values cover only questions whose answer key is not pending
/// human academic review (see `academicQuarantineQuestionIds`). Validated
/// scores and accuracy are derived from these so a disputed key can never move
/// a validated figure.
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
    required this.eligibleQuestionCount,
    required this.eligibleCorrect,
    required this.eligibleIncorrect,
    required this.quarantinedQuestionCount,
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

  /// Every question linked to the session, including those pending review.
  final int questionCount;
  final int correct;
  final int incorrect;
  final int unanswered;

  /// Questions in the session whose answer key is not academically quarantined.
  final int eligibleQuestionCount;
  final int eligibleCorrect;
  final int eligibleIncorrect;

  /// Questions excluded from validated scoring because their stored answer key
  /// is pending human academic review.
  final int quarantinedQuestionCount;

  final List<String> subjectIds;
  final List<String> topics;
  final int durationSeconds;
  final bool hasPomodoro;
  final int pomodoroCyclesCompleted;

  int get answered => correct + incorrect;

  /// Original stored accuracy (all questions). Retained for reference; the
  /// validated figures below are what the UI presents.
  double get accuracy => answered == 0 ? 0 : correct * 100 / answered;

  int get eligibleAnswered => eligibleCorrect + eligibleIncorrect;

  int get eligibleUnanswered =>
      eligibleQuestionCount - eligibleCorrect - eligibleIncorrect;

  bool get hasEligibleQuestions => eligibleQuestionCount > 0;

  bool get hasQuarantinedQuestions => quarantinedQuestionCount > 0;

  /// Timed-mock style score: eligible correct answers out of every eligible
  /// question (answered or not). Null when no eligible question exists.
  double? get eligibleScorePercent =>
      eligibleQuestionCount == 0
          ? null
          : eligibleCorrect * 100 / eligibleQuestionCount;

  /// Answer accuracy: eligible correct answers out of eligible *answered*
  /// questions. Null when nothing eligible was answered.
  double? get eligibleAccuracyPercent =>
      eligibleAnswered == 0 ? null : eligibleCorrect * 100 / eligibleAnswered;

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
    required this.excludedQuarantinedAttempts,
    required this.completedSessions,
    required this.currentStreakDays,
    required this.bestStreakDays,
    required this.totalStudySeconds,
    required this.subjectStats,
    required this.topicStats,
    required this.dailyAttempted,
    required this.weeklyAccuracy,
    required this.monthlyAccuracy,
  });

  /// Eligible answers only: attempts on questions pending academic review are
  /// excluded so [overallAccuracy] never counts a disputed answer key.
  final int totalAttempted;
  final int correct;
  final int incorrect;

  /// Attempts on academically quarantined questions that were excluded from the
  /// validated counts above. Kept so the UI can explain the exclusion.
  final int excludedQuarantinedAttempts;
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

  double get overallAccuracy =>
      totalAttempted == 0 ? 0 : correct * 100 / totalAttempted;

  /// Approximate average seconds per answered question from total study time.
  double? get averageSecondsPerAnswer {
    if (totalAttempted == 0 || totalStudySeconds <= 0) return null;
    return totalStudySeconds / totalAttempted;
  }

  int get totalStudyMinutes => totalStudySeconds ~/ 60;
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
