import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import 'database.dart';

/// XP, levels and achievements. XP is append-only via [XpLedger] keyed by a
/// deterministic source id, so cloud sync replays can never double-award.
class GamificationService {
  GamificationService(this.database);

  final AppDatabase database;
  final Uuid _uuid = const Uuid();

  static const levelNames = [
    'Beginner',
    'Explorer',
    'Learner',
    'Scholar',
    'Achiever',
    'Advanced Scholar',
    'Expert',
    'JAMB Champion',
  ];

  /// XP required to reach each level (index 0 = level 1 entry).
  static const levelThresholds = [0, 100, 300, 600, 1000, 1500, 2200, 3000];

  Future<int> totalXp() async {
    final rows = await database.select(database.xpLedger).get();
    return rows.fold<int>(0, (sum, r) => sum + r.amount);
  }

  Future<int> awardXp({
    required int amount,
    required String reason,
    required String sourceId,
  }) async {
    if (amount <= 0) return totalXp();
    await database.into(database.xpLedger).insert(
          XpLedgerCompanion.insert(
            id: sourceId,
            amount: amount,
            reason: reason,
            sourceId: sourceId,
            createdAtMs: DateTime.now().millisecondsSinceEpoch,
          ),
          mode: InsertMode.insertOrIgnore,
        );
    return totalXp();
  }

  Future<LevelInfo> levelInfo() async {
    final xp = await totalXp();
    var level = 1;
    for (var i = 0; i < levelThresholds.length; i++) {
      if (xp >= levelThresholds[i]) level = i + 1;
    }
    final maxLevel = levelThresholds.length;
    final currentBase = levelThresholds[level - 1];
    final nextBase = level < maxLevel ? levelThresholds[level] : xp;
    final progress = level >= maxLevel || nextBase == currentBase
        ? 1.0
        : (xp - currentBase) / (nextBase - currentBase);
    return LevelInfo(
      level: level,
      name: levelNames[level - 1],
      totalXp: xp,
      xpForNext: level < maxLevel ? nextBase - xp : 0,
      progress: progress.clamp(0, 1),
      isMaxLevel: level >= maxLevel,
    );
  }

  Future<bool> unlockAchievement(String code) async {
    final existing = await (database.select(
          database.achievements,
        )..where((t) => t.code.equals(code))).getSingleOrNull();
    if (existing != null) return false;
    await database.into(database.achievements).insert(
          AchievementsCompanion.insert(
            code: code,
            unlockedAtMs: DateTime.now().millisecondsSinceEpoch,
          ),
        );
    return true;
  }

  Future<List<String>> unlockedAchievements() async {
    final rows = await (database.select(
          database.achievements,
        )..orderBy([(t) => OrderingTerm.desc(t.unlockedAtMs)])).get();
    return rows.map((r) => r.code).toList();
  }

  /// Evaluates verified milestones from real activity counts.
  Future<List<String>> evaluateAchievements() async {
    final newlyUnlocked = <String>[];
    final attempts =
        await database.select(database.questionAttempts).get();
    final sessions = await (database.select(
          database.studySessions,
        )..where((t) => t.status.equals('completed'))).get();
    final pomodoros = await (database.select(
          database.pomodoroSessions,
        )..where((t) => t.status.equals('completed'))).get();

    Future<void> check(String code, bool condition) async {
      if (condition && await unlockAchievement(code)) {
        newlyUnlocked.add(code);
      }
    }

    await check('first-practice', sessions.isNotEmpty);
    await check('first-100', attempts.length >= 100);
    if (attempts.isNotEmpty) {
      final correct = attempts.where((a) => a.correct).length;
      if (attempts.length >= 20 && correct / attempts.length >= 0.8) {
        await check('accuracy-star', true);
      }
    }
    final overview = await _streakDays(attempts, pomodoros);
    if (overview >= 3) await check('consistency-champion', true);
    await check(
      'mock-master',
      sessions.where((s) => s.mode == 'exam').length >= 3,
    );
    await check('pomodoro-pro', pomodoros.length >= 5);
    return newlyUnlocked;
  }

  Future<int> _streakDays(
    List<QuestionAttemptRow> attempts,
    List<PomodoroSessionRow> pomodoros,
  ) async {
    final days = <int>{};
    for (final a in attempts) {
      days.add(_dayKey(a.answeredAtMs));
    }
    for (final p in pomodoros) {
      if (p.status == 'completed') days.add(_dayKey(p.startedAtMs));
    }
    if (days.isEmpty) return 0;
    final sorted = days.toList()..sort();
    var longest = 1;
    var run = 1;
    for (var i = 1; i < sorted.length; i++) {
      if (sorted[i] - sorted[i - 1] == 1) {
        run++;
        if (run > longest) longest = run;
      } else {
        run = 1;
      }
    }
    return longest;
  }

  static int _dayKey(int ms) {
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    return DateTime(d.year, d.month, d.day).millisecondsSinceEpoch ~/ 86400000;
  }
}

class LevelInfo {
  const LevelInfo({
    required this.level,
    required this.name,
    required this.totalXp,
    required this.xpForNext,
    required this.progress,
    required this.isMaxLevel,
  });

  final int level;
  final String name;
  final int totalXp;
  final int xpForNext;
  final double progress;
  final bool isMaxLevel;
}
