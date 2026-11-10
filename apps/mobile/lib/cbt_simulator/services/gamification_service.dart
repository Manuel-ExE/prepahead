import 'package:flutter/material.dart';

import '../models/attempt.dart';
import '../models/question.dart';
import 'progress_service.dart';
import 'storage_service.dart';

/// XP awarded per correct answer.
const int xpPerCorrect = 10;

/// Participation XP for finishing an attempt, however it went.
const int xpPerAttempt = 5;

/// Bonus for completing a full JAMB-mode exam.
const int xpJambBonus = 25;

/// What one finished attempt earned the student.
class RewardSummary {
  final int xpGained;
  final List<Achievement> unlocked;

  const RewardSummary({required this.xpGained, required this.unlocked});

  bool get isEmpty => xpGained == 0 && unlocked.isEmpty;
}

/// Context of the attempt being awarded, used by achievement checks.
class AwardContext {
  final bool isJamb;
  final bool isPractice;
  final int correct;
  final int total;

  const AwardContext({
    required this.isJamb,
    required this.isPractice,
    required this.correct,
    required this.total,
  });
}

/// One milestone the student can reach, with an XP reward.
class Achievement {
  final String id;
  final String title;
  final String description;
  final IconData icon;
  final int rewardXp;
  final bool Function(
    ProgressData p,
    List<SavedAttempt> attempts,
    AwardContext ctx,
  )
  check;

  const Achievement({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
    required this.rewardXp,
    required this.check,
  });
}

/// Levels, XP and achievements. Everything is stored through
/// [ProgressService] so it stays fully offline.
class GamificationService {
  /// Total XP needed to reach [level]. Level 1 starts at 0.
  static int xpForLevel(int level) => 100 * (level - 1) * level ~/ 2;

  /// The level a given amount of XP corresponds to.
  static int levelForXp(int xp) {
    var level = 1;
    while (xpForLevel(level + 1) <= xp && level < 100) {
      level++;
    }
    return level;
  }

  static const List<String> _titles = [
    'Rookie',
    'Beginner',
    'Learner',
    'Scholar',
    'Achiever',
    'Expert',
    'Master',
    'Mentor',
    'Champion',
    'Legend',
  ];

  static String titleForLevel(int level) =>
      _titles[(level - 1).clamp(0, _titles.length - 1)];

  /// XP needed on top of the current level to reach the next one.
  static int xpIntoLevel(int xp) {
    final level = levelForXp(xp);
    return xp - xpForLevel(level);
  }

  static int xpForNextLevel(int xp) {
    final level = levelForXp(xp);
    return xpForLevel(level + 1) - xpForLevel(level);
  }

  /// Every milestone the app tracks.
  static List<Achievement> get achievements => _all;

  static Achievement? byId(String id) {
    for (final a in _all) {
      if (a.id == id) return a;
    }
    return null;
  }

  static final List<Achievement> _all = [
    Achievement(
      id: 'first_test',
      title: 'First steps',
      description: 'Finish your first test or practice session',
      icon: Icons.flag,
      rewardXp: 50,
      check: (p, attempts, ctx) => attempts.isNotEmpty,
    ),
    Achievement(
      id: 'five_tests',
      title: 'Warmed up',
      description: 'Complete 5 tests',
      icon: Icons.fitness_center,
      rewardXp: 100,
      check: (p, attempts, ctx) => attempts.length >= 5,
    ),
    Achievement(
      id: 'twenty_tests',
      title: 'Committed',
      description: 'Complete 20 tests',
      icon: Icons.workspace_premium,
      rewardXp: 250,
      check: (p, attempts, ctx) => attempts.length >= 20,
    ),
    Achievement(
      id: 'sharp_75',
      title: 'Sharp shooter',
      description: 'Score 75% or more in any test',
      icon: Icons.gps_fixed,
      rewardXp: 100,
      check: (p, attempts, ctx) => attempts.any((a) => a.scorePct >= 75),
    ),
    Achievement(
      id: 'perfect',
      title: 'Flawless',
      description: 'Score 100% in a test',
      icon: Icons.military_tech,
      rewardXp: 250,
      check: (p, attempts, ctx) => attempts.any((a) => a.scorePct >= 100),
    ),
    Achievement(
      id: 'jamb_sit',
      title: 'JAMB ready',
      description: 'Sit a full JAMB-style exam',
      icon: Icons.school,
      rewardXp: 150,
      check: (p, attempts, ctx) => ctx.isJamb,
    ),
    Achievement(
      id: 'streak_3',
      title: 'Habit forming',
      description: 'Study 3 days in a row',
      icon: Icons.local_fire_department,
      rewardXp: 75,
      check: (p, attempts, ctx) => p.streakBest >= 3,
    ),
    Achievement(
      id: 'streak_7',
      title: 'On fire',
      description: 'Study 7 days in a row',
      icon: Icons.whatshot,
      rewardXp: 150,
      check: (p, attempts, ctx) => p.streakBest >= 7,
    ),
    Achievement(
      id: 'streak_30',
      title: 'Unstoppable',
      description: 'Study 30 days in a row',
      icon: Icons.bolt,
      rewardXp: 500,
      check: (p, attempts, ctx) => p.streakBest >= 30,
    ),
    Achievement(
      id: 'q100',
      title: 'Century',
      description: 'Answer 100 questions',
      icon: Icons.format_list_numbered,
      rewardXp: 75,
      check: (p, attempts, ctx) => p.totalAnswered >= 100,
    ),
    Achievement(
      id: 'q500',
      title: 'Question machine',
      description: 'Answer 500 questions',
      icon: Icons.auto_stories,
      rewardXp: 200,
      check: (p, attempts, ctx) => p.totalAnswered >= 500,
    ),
    Achievement(
      id: 'correct500',
      title: 'Half the battle',
      description: 'Answer 500 questions correctly',
      icon: Icons.verified,
      rewardXp: 250,
      check: (p, attempts, ctx) => p.totalCorrect >= 500,
    ),
    Achievement(
      id: 'master_1',
      title: 'Topic master',
      description: 'Reach Mastered level on any topic',
      icon: Icons.emoji_events,
      rewardXp: 100,
      check:
          (p, attempts, ctx) =>
              p.mastery.values.any((m) => m.level == 'Mastered'),
    ),
    Achievement(
      id: 'master_5',
      title: 'All-rounder',
      description: 'Master 5 different topics',
      icon: Icons.diamond,
      rewardXp: 300,
      check:
          (p, attempts, ctx) =>
              p.mastery.values.where((m) => m.level == 'Mastered').length >= 5,
    ),
    Achievement(
      id: 'pomo_10',
      title: 'Deep worker',
      description: 'Complete 10 pomodoro focus sessions',
      icon: Icons.av_timer,
      rewardXp: 100,
      check: (p, attempts, ctx) => p.pomodoros >= 10,
    ),
    Achievement(
      id: 'bookmark_10',
      title: 'Collector',
      description: 'Bookmark 10 questions',
      icon: Icons.bookmarks,
      rewardXp: 50,
      check: (p, attempts, ctx) => p.bookmarks.length >= 10,
    ),
    Achievement(
      id: 'xp_1000',
      title: 'Point hunter',
      description: 'Earn 1000 XP in total',
      icon: Icons.stars,
      rewardXp: 100,
      check: (p, attempts, ctx) => p.xp >= 1000,
    ),
    Achievement(
      id: 'level_5',
      title: 'Achiever',
      description: 'Reach level 5',
      icon: Icons.trending_up,
      rewardXp: 150,
      check: (p, attempts, ctx) => levelForXp(p.xp) >= 5,
    ),
  ];

  /// Records XP for a finished attempt, updates the study streak and
  /// unlocks any achievements that are now earned (unlock bonuses are
  /// added to the same XP total). Call AFTER recordAnswers so totals
  /// are fresh.
  static Future<RewardSummary> awardAttempt({
    required List<AnswerRecord> records,
    required int correct,
    required bool isJamb,
    required bool isPractice,
  }) async {
    final ctx = AwardContext(
      isJamb: isJamb,
      isPractice: isPractice,
      correct: correct,
      total: records.length,
    );

    var gained = correct * xpPerCorrect + xpPerAttempt;
    if (isJamb) gained += xpJambBonus;
    await ProgressService.addXp(gained);

    final unlocked = <Achievement>[];
    final p = await ProgressService.load();
    final attempts = await StorageService.loadAttempts();
    for (final a in _all) {
      if (p.achievements.containsKey(a.id)) continue;
      if (a.check(p, attempts, ctx)) {
        if (await ProgressService.unlockAchievement(a.id, a.rewardXp)) {
          gained += a.rewardXp;
          unlocked.add(a);
        }
      }
    }
    return RewardSummary(xpGained: gained, unlocked: unlocked);
  }
}
