class StudentGoals {
  const StudentGoals({
    this.examDate,
    this.targetScore,
    this.schoolChoice,
  });

  final DateTime? examDate;
  final int? targetScore;
  final String? schoolChoice;
}

enum TopicConfidence { needsWork, confident }

class StudyProgress {
  const StudyProgress({
    required this.xp,
    required this.streakDays,
    required this.completedSessions,
    required this.correctAnswers,
  });

  final int xp;
  final int streakDays;
  final int completedSessions;
  final int correctAnswers;
}
