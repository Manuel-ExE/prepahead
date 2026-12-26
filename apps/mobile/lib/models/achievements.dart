/// A permanent achievement definition.
///
/// This is purely declarative: [AchievementsRepository] decides eligibility
/// from the study data that already exists (XP, streaks, measured mastery,
/// smart revision and flashcard reviews), so no second XP or reward economy is
/// introduced here.
class AchievementDefinition {
  const AchievementDefinition({
    required this.id,
    required this.title,
    required this.requirement,
    required this.category,
  });

  /// Stable identity used for persistence. Never reuse an id for a new rule.
  final String id;
  final String title;

  /// Human-readable unlock rule, shown verbatim in the UI.
  final String requirement;

  /// Grouping used for icons and headings: `sessions`, `streaks`, `mastery`,
  /// `revision`, `flashcards` or `levels`.
  final String category;
}

/// One achievement plus the student's current standing against it.
class AchievementProgress {
  const AchievementProgress({
    required this.definition,
    required this.earned,
    required this.unlockedAtMs,
    required this.progress,
    required this.progressLabel,
    required this.newlyUnlocked,
  });

  final AchievementDefinition definition;

  /// True once unlocked — permanently, from that point on.
  final bool earned;

  /// When it was first unlocked, or null while it is still locked.
  final int? unlockedAtMs;

  /// Progress toward the requirement, clamped to `0..1`.
  final double progress;

  /// Compact human label, e.g. `3 / 7 days`.
  final String progressLabel;

  /// True only on the evaluation that unlocked it (drives the one-off notice).
  final bool newlyUnlocked;

  String get id => definition.id;
}

/// The full achievement state at a point in time.
class AchievementsSummary {
  const AchievementsSummary({
    required this.achievements,
    required this.generatedAtMs,
    required this.hasHistory,
  });

  static const AchievementsSummary empty = AchievementsSummary(
    achievements: [],
    generatedAtMs: 0,
    hasHistory: false,
  );

  final List<AchievementProgress> achievements;
  final int generatedAtMs;

  /// Whether the student has any study history at all. Lets the UI be honest
  /// about an empty list instead of implying failure.
  final bool hasHistory;

  int get total => achievements.length;
  int get earnedCount => achievements.where((a) => a.earned).length;
  bool get hasEarned => earnedCount > 0;

  List<AchievementProgress> get earned => [
    for (final achievement in achievements)
      if (achievement.earned) achievement,
  ];

  List<AchievementProgress> get locked => [
    for (final achievement in achievements)
      if (!achievement.earned) achievement,
  ];

  /// Achievements unlocked by the very evaluation that produced this summary.
  List<AchievementProgress> get newlyUnlocked => [
    for (final achievement in achievements)
      if (achievement.newlyUnlocked) achievement,
  ];

  /// The locked achievement closest to completion, for a "next up" prompt.
  AchievementProgress? get nextUp {
    AchievementProgress? best;
    for (final achievement in achievements) {
      if (achievement.earned) continue;
      if (best == null || achievement.progress > best.progress) {
        best = achievement;
      }
    }
    return best;
  }
}
