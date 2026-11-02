class StudentProfile {
  const StudentProfile({this.name, this.school});

  final String? name;
  final String? school;
}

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

class StreakReward {
  const StreakReward({
    required this.daysRequired,
    required this.bonusXp,
    required this.title,
    required this.badge,
  });

  final int daysRequired;
  final int bonusXp;
  final String title;
  final String badge;

  static const milestones = [
    StreakReward(
      daysRequired: 3,
      bonusXp: 25,
      title: 'Study spark',
      badge: 'SPARK',
    ),
    StreakReward(
      daysRequired: 7,
      bonusXp: 75,
      title: 'Week warrior',
      badge: '7 DAY',
    ),
    StreakReward(
      daysRequired: 14,
      bonusXp: 150,
      title: 'Fortnight focus',
      badge: '14 DAY',
    ),
    StreakReward(
      daysRequired: 30,
      bonusXp: 300,
      title: 'Consistency champion',
      badge: '30 DAY',
    ),
  ];

  static int bonusXpForBestStreak(int bestStreakDays) => milestones
      .where((reward) => bestStreakDays >= reward.daysRequired)
      .fold(0, (total, reward) => total + reward.bonusXp);

  static List<StreakReward> unlockedFor(int bestStreakDays) =>
      List.unmodifiable(milestones.where(
        (reward) => bestStreakDays >= reward.daysRequired,
      ));

  static StreakReward? nextFor(int bestStreakDays) {
    for (final reward in milestones) {
      if (bestStreakDays < reward.daysRequired) return reward;
    }
    return null;
  }
}

class StudyProgress {
  const StudyProgress({
    required this.xp,
    required this.weeklyXp,
    required this.streakDays,
    required this.bestStreakDays,
    required this.streakBonusXp,
    required this.completedSessions,
    required this.correctAnswers,
  });

  final int xp;
  final int weeklyXp;
  final int streakDays;
  final int bestStreakDays;
  final int streakBonusXp;
  final int completedSessions;
  final int correctAnswers;

  List<StreakReward> get unlockedStreakRewards =>
      StreakReward.unlockedFor(bestStreakDays);

  StreakReward? get nextStreakReward => StreakReward.nextFor(bestStreakDays);
}

class LeaderboardPreferences {
  const LeaderboardPreferences({
    required this.optedIn,
    required this.displayName,
    required this.optOutPending,
    required this.publicEntryId,
  });

  final bool optedIn;
  final String? displayName;
  final bool optOutPending;
  final String publicEntryId;
}
