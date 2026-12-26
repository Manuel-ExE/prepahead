import 'dart:convert';

import '../models/achievements.dart';
import '../models/mastery.dart';
import '../models/study_models.dart';
import '../models/student_progress.dart';
import 'database.dart';
import 'mastery_repository.dart';
import 'revision_repository.dart';
import 'study_repository.dart';
import 'study_tools_repository.dart';

/// Permanent, offline achievements.
///
/// Every rule is derived from study data that already exists — completed
/// sessions, the streak ledger, measured mastery, the smart-revision queue and
/// flashcard reviews — so this introduces no second XP or reward economy. It
/// only remembers *when* an achievement was first earned.
///
/// Guarantees, all of which make the feature safe and deterministic:
///
///  * **Unlock-once, permanent.** An id is written to [_storageKey] the first
///    time its rule is genuinely satisfied and is never removed, so a later dip
///    in the underlying figure cannot revoke it and reopening the app cannot
///    re-award it.
///  * **No duplicate notices.** `newlyUnlocked` is true only on the very
///    evaluation that performs the write.
///  * **Honest mastery.** Mastery rules read the engine's classified topics
///    only; a topic below the minimum-evidence gate can never count as
///    demonstrated mastery. Because the mastery engine already excludes the
///    quarantined question bank, quarantined questions never contribute.
///  * **Meaningful effort.** Counters use distinct, completed work (finished
///    sets, distinct revised questions, distinct reviewed cards, longest
///    streak) rather than raw taps, so repeated guessing earns nothing.
///
/// Unlock timestamps are stored as JSON under [_storageKey] in the existing
/// `AppSettings` table, exactly like the revision and flashcard schedules —
/// but under a key of its own, so achievement state is fully separate from
/// those schedules. No schema migration is required and the feature is fully
/// offline.
class AchievementsRepository {
  factory AchievementsRepository(
    AppDatabase database, {
    StudyRepository? studies,
    MasteryRepository? mastery,
    RevisionRepository? revision,
    StudyToolsRepository? tools,
  }) {
    // One mastery instance is shared with the revision repository so a single
    // read sees the same snapshot the rest of the app rebuilt.
    final masteryRepository = mastery ?? MasteryRepository(database);
    return AchievementsRepository._(
      database,
      studies: studies ?? StudyRepository(database),
      mastery: masteryRepository,
      revision:
          revision ?? RevisionRepository(database, mastery: masteryRepository),
      tools: tools ?? StudyToolsRepository(database),
    );
  }

  AchievementsRepository._(
    this.database, {
    required this.studies,
    required this.mastery,
    required this.revision,
    required this.tools,
  });

  final AppDatabase database;
  final StudyRepository studies;
  final MasteryRepository mastery;
  final RevisionRepository revision;
  final StudyToolsRepository tools;

  /// Versioned key isolating achievement state from every other setting.
  static const String storageKey = 'study_tools_achievements_v1';

  /// XP needed per level — the same rule the Home momentum card uses
  /// (`((xp ~/ 100) + 1) * 100`), reused here rather than reinvented.
  static const int xpPerLevel = 100;

  static int levelForXp(int xp) => xp ~/ xpPerLevel + 1;
  static int xpForLevel(int level) => (level - 1) * xpPerLevel;

  /// Deterministic thresholds. Exposed so tests pin the exact boundaries.
  static const int sessionsFirstGoal = 1;
  static const int sessionsRegularGoal = 10;
  static const int streakBronzeDays = 3;
  static const int streakSilverDays = 7;
  static const int streakGoldDays = 14;
  static const int revisionFirstGoal = 1;
  static const int revisionRegularGoal = 25;
  static const int flashcardFirstGoal = 1;
  static const int flashcardRegularGoal = 25;
  static const int levelFiveGoal = 5;
  static const int levelTenGoal = 10;

  /// Mirrors the shared strength bands in `strengthFromAccuracy`
  /// (strong = 75%+, excellent = 90%+) instead of inventing a parallel scale.
  static const double strongMasteryPercent = 75;
  static const double excellentMasteryPercent = 90;

  /// Evaluates every achievement against current data and returns the full
  /// picture. Pass [progress] when the caller already holds a freshly loaded
  /// [StudyProgress] to avoid recomputing it. Pass [nowMs] in tests.
  Future<AchievementsSummary> evaluate({
    StudyProgress? progress,
    int? nowMs,
  }) async {
    final now = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    final resolvedProgress = progress ?? await studies.loadStudyProgress();
    final snapshot = await mastery.loadSnapshot();
    final revisedQuestions = await revision.scheduledCount();
    final cards = await tools.loadAllFlashcards();
    final reviewedFlashcards =
        cards.where((card) => card.schedule.reviewedAtMs != null).length;

    final inputs = _Inputs(
      completedSessions: resolvedProgress.completedSessions,
      bestStreakDays: resolvedProgress.bestStreakDays,
      xp: resolvedProgress.xp,
      classifiedTopics: _classified(snapshot).length,
      improvingTopics:
          _classified(
            snapshot,
          ).where((topic) => topic.trend == MasteryTrend.improving).length,
      strongTopics: _classified(snapshot).where(_isStrong).length,
      excellentTopics:
          _classified(
            snapshot,
          ).where((topic) => topic.level == TopicStrength.excellent).length,
      bestClassifiedScore: _bestClassifiedScore(snapshot),
      revisedQuestions: revisedQuestions,
      reviewedFlashcards: reviewedFlashcards,
      hasHistory:
          resolvedProgress.completedSessions > 0 ||
          resolvedProgress.correctAnswers > 0 ||
          snapshot.questions.isNotEmpty ||
          revisedQuestions > 0 ||
          cards.isNotEmpty,
    );

    final stored = await loadUnlocked();
    final updated = Map<String, int>.of(stored);
    final results = <AchievementProgress>[];

    for (final rule in _achievementRules) {
      final id = rule.definition.id;
      final alreadyEarned = stored.containsKey(id);
      final metNow = rule.met(inputs);

      int? unlockedAtMs = stored[id];
      var newlyUnlocked = false;
      if (metNow && !alreadyEarned) {
        unlockedAtMs = now;
        updated[id] = now;
        newlyUnlocked = true;
      }
      final earned = alreadyEarned || metNow;

      final target = rule.target(inputs);
      final progress =
          earned
              ? 1.0
              : target <= 0
              ? 1.0
              : (rule.current(inputs) / target).clamp(0.0, 1.0);

      results.add(
        AchievementProgress(
          definition: rule.definition,
          earned: earned,
          unlockedAtMs: unlockedAtMs,
          progress: progress,
          progressLabel: earned ? 'Unlocked' : rule.label(inputs),
          newlyUnlocked: newlyUnlocked,
        ),
      );
    }

    if (updated.length != stored.length) {
      await _writeUnlocked(updated);
    }

    return AchievementsSummary(
      achievements: results,
      generatedAtMs: now,
      hasHistory: inputs.hasHistory,
    );
  }

  /// Reads the persisted unlock timestamps (id → epoch ms).
  Future<Map<String, int>> loadUnlocked() async {
    final row =
        await (database.select(database.appSettings)
          ..where((table) => table.key.equals(storageKey))).getSingleOrNull();
    if (row == null) return {};
    try {
      final decoded = jsonDecode(row.value);
      if (decoded is! Map) return {};
      final result = <String, int>{};
      for (final entry in decoded.entries) {
        final key = entry.key;
        final value = entry.value;
        if (key is String && value is num) {
          result[key] = value.toInt();
        }
      }
      return result;
    } on FormatException {
      return {};
    } on TypeError {
      return {};
    }
  }

  Future<void> _writeUnlocked(Map<String, int> unlocked) async {
    await database
        .into(database.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(
            key: storageKey,
            value: jsonEncode(unlocked),
          ),
        );
  }

  static List<TopicMastery> _classified(MasterySnapshot snapshot) => [
    for (final topic in snapshot.topics)
      if (topic.level != TopicStrength.insufficientData) topic,
  ];

  static bool _isStrong(TopicMastery topic) =>
      topic.level == TopicStrength.strong ||
      topic.level == TopicStrength.excellent;

  static double _bestClassifiedScore(MasterySnapshot snapshot) {
    var best = 0.0;
    for (final topic in _classified(snapshot)) {
      if (topic.weightedScore > best) best = topic.weightedScore;
    }
    return best;
  }
}

/// A single achievement's declarative rule. [met] decides eligibility; the
/// numeric pair feeds the progress bar and [label] describes it in words.
class _Rule {
  const _Rule({
    required this.definition,
    required this.met,
    required this.current,
    required this.target,
    required this.label,
  });

  final AchievementDefinition definition;
  final bool Function(_Inputs inputs) met;
  final double Function(_Inputs inputs) current;
  final double Function(_Inputs inputs) target;
  final String Function(_Inputs inputs) label;
}

/// The metrics every rule reads, computed once per evaluation.
class _Inputs {
  const _Inputs({
    required this.completedSessions,
    required this.bestStreakDays,
    required this.xp,
    required this.classifiedTopics,
    required this.improvingTopics,
    required this.strongTopics,
    required this.excellentTopics,
    required this.bestClassifiedScore,
    required this.revisedQuestions,
    required this.reviewedFlashcards,
    required this.hasHistory,
  });

  final int completedSessions;
  final int bestStreakDays;
  final int xp;
  final int classifiedTopics;
  final int improvingTopics;
  final int strongTopics;
  final int excellentTopics;
  final double bestClassifiedScore;
  final int revisedQuestions;
  final int reviewedFlashcards;
  final bool hasHistory;
}

String _countLabel(int current, int target, String one, String many) {
  final capped = current > target ? target : current;
  return '$capped / $target ${target == 1 ? one : many}';
}

String _masteryPercentLabel(_Inputs inputs, double threshold) {
  if (inputs.classifiedTopics == 0) return 'No classified topics yet';
  final percent = (inputs.bestClassifiedScore * 100).clamp(0, 100);
  return '${percent.round()}% / ${threshold.round()}%';
}

/// The ordered catalogue. Ids are stable and must never be reused for a
/// different rule.
final List<_Rule> _achievementRules = <_Rule>[
  _Rule(
    definition: const AchievementDefinition(
      id: 'first_session',
      title: 'First steps',
      requirement: 'Finish your first practice set.',
      category: 'sessions',
    ),
    met: (i) => i.completedSessions >= AchievementsRepository.sessionsFirstGoal,
    current: (i) => i.completedSessions.toDouble(),
    target: (i) => AchievementsRepository.sessionsFirstGoal.toDouble(),
    label:
        (i) => _countLabel(
          i.completedSessions,
          AchievementsRepository.sessionsFirstGoal,
          'set',
          'sets',
        ),
  ),
  _Rule(
    definition: const AchievementDefinition(
      id: 'sessions_regular',
      title: 'Into the rhythm',
      requirement: 'Finish 10 practice sets.',
      category: 'sessions',
    ),
    met:
        (i) =>
            i.completedSessions >= AchievementsRepository.sessionsRegularGoal,
    current: (i) => i.completedSessions.toDouble(),
    target: (i) => AchievementsRepository.sessionsRegularGoal.toDouble(),
    label:
        (i) => _countLabel(
          i.completedSessions,
          AchievementsRepository.sessionsRegularGoal,
          'set',
          'sets',
        ),
  ),
  _Rule(
    definition: const AchievementDefinition(
      id: 'streak_bronze',
      title: 'Three in a row',
      requirement: 'Study on 3 days in a row.',
      category: 'streaks',
    ),
    met: (i) => i.bestStreakDays >= AchievementsRepository.streakBronzeDays,
    current: (i) => i.bestStreakDays.toDouble(),
    target: (i) => AchievementsRepository.streakBronzeDays.toDouble(),
    label:
        (i) => _countLabel(
          i.bestStreakDays,
          AchievementsRepository.streakBronzeDays,
          'day',
          'days',
        ),
  ),
  _Rule(
    definition: const AchievementDefinition(
      id: 'streak_silver',
      title: 'Week warrior',
      requirement: 'Study on 7 days in a row.',
      category: 'streaks',
    ),
    met: (i) => i.bestStreakDays >= AchievementsRepository.streakSilverDays,
    current: (i) => i.bestStreakDays.toDouble(),
    target: (i) => AchievementsRepository.streakSilverDays.toDouble(),
    label:
        (i) => _countLabel(
          i.bestStreakDays,
          AchievementsRepository.streakSilverDays,
          'day',
          'days',
        ),
  ),
  _Rule(
    definition: const AchievementDefinition(
      id: 'streak_gold',
      title: 'Fortnight focus',
      requirement: 'Study on 14 days in a row.',
      category: 'streaks',
    ),
    met: (i) => i.bestStreakDays >= AchievementsRepository.streakGoldDays,
    current: (i) => i.bestStreakDays.toDouble(),
    target: (i) => AchievementsRepository.streakGoldDays.toDouble(),
    label:
        (i) => _countLabel(
          i.bestStreakDays,
          AchievementsRepository.streakGoldDays,
          'day',
          'days',
        ),
  ),
  _Rule(
    definition: const AchievementDefinition(
      id: 'mastery_improving',
      title: 'On the up',
      requirement: 'Show improving mastery in a topic.',
      category: 'mastery',
    ),
    met: (i) => i.improvingTopics >= 1,
    current: (i) => i.improvingTopics.toDouble(),
    target: (i) => 1,
    label:
        (i) => _countLabel(
          i.improvingTopics,
          1,
          'topic improving',
          'topics improving',
        ),
  ),
  _Rule(
    definition: const AchievementDefinition(
      id: 'mastery_strong',
      title: 'Strong topic',
      requirement: 'Reach strong mastery (75%+) in a topic.',
      category: 'mastery',
    ),
    met: (i) => i.strongTopics >= 1,
    current: (i) => i.bestClassifiedScore * 100,
    target: (i) => AchievementsRepository.strongMasteryPercent,
    label:
        (i) => _masteryPercentLabel(
          i,
          AchievementsRepository.strongMasteryPercent,
        ),
  ),
  _Rule(
    definition: const AchievementDefinition(
      id: 'mastery_excellent',
      title: 'Excellent topic',
      requirement: 'Reach excellent mastery (90%+) in a topic.',
      category: 'mastery',
    ),
    met: (i) => i.excellentTopics >= 1,
    current: (i) => i.bestClassifiedScore * 100,
    target: (i) => AchievementsRepository.excellentMasteryPercent,
    label:
        (i) => _masteryPercentLabel(
          i,
          AchievementsRepository.excellentMasteryPercent,
        ),
  ),
  _Rule(
    definition: const AchievementDefinition(
      id: 'revision_first',
      title: 'Smart start',
      requirement: 'Review a question with smart revision.',
      category: 'revision',
    ),
    met: (i) => i.revisedQuestions >= AchievementsRepository.revisionFirstGoal,
    current: (i) => i.revisedQuestions.toDouble(),
    target: (i) => AchievementsRepository.revisionFirstGoal.toDouble(),
    label:
        (i) => _countLabel(
          i.revisedQuestions,
          AchievementsRepository.revisionFirstGoal,
          'question',
          'questions',
        ),
  ),
  _Rule(
    definition: const AchievementDefinition(
      id: 'revision_regular',
      title: 'Revision regular',
      requirement: 'Review 25 questions with smart revision.',
      category: 'revision',
    ),
    met:
        (i) => i.revisedQuestions >= AchievementsRepository.revisionRegularGoal,
    current: (i) => i.revisedQuestions.toDouble(),
    target: (i) => AchievementsRepository.revisionRegularGoal.toDouble(),
    label:
        (i) => _countLabel(
          i.revisedQuestions,
          AchievementsRepository.revisionRegularGoal,
          'question',
          'questions',
        ),
  ),
  _Rule(
    definition: const AchievementDefinition(
      id: 'flashcard_first',
      title: 'Card sharp',
      requirement: 'Review your first flashcard.',
      category: 'flashcards',
    ),
    met:
        (i) =>
            i.reviewedFlashcards >= AchievementsRepository.flashcardFirstGoal,
    current: (i) => i.reviewedFlashcards.toDouble(),
    target: (i) => AchievementsRepository.flashcardFirstGoal.toDouble(),
    label:
        (i) => _countLabel(
          i.reviewedFlashcards,
          AchievementsRepository.flashcardFirstGoal,
          'card',
          'cards',
        ),
  ),
  _Rule(
    definition: const AchievementDefinition(
      id: 'flashcard_regular',
      title: 'Deck builder',
      requirement: 'Review 25 flashcards.',
      category: 'flashcards',
    ),
    met:
        (i) =>
            i.reviewedFlashcards >= AchievementsRepository.flashcardRegularGoal,
    current: (i) => i.reviewedFlashcards.toDouble(),
    target: (i) => AchievementsRepository.flashcardRegularGoal.toDouble(),
    label:
        (i) => _countLabel(
          i.reviewedFlashcards,
          AchievementsRepository.flashcardRegularGoal,
          'card',
          'cards',
        ),
  ),
  _Rule(
    definition: const AchievementDefinition(
      id: 'level_5',
      title: 'Level 5',
      requirement: 'Reach level 5.',
      category: 'levels',
    ),
    met:
        (i) =>
            i.xp >=
            AchievementsRepository.xpForLevel(
              AchievementsRepository.levelFiveGoal,
            ),
    current: (i) => i.xp.toDouble(),
    target:
        (i) =>
            AchievementsRepository.xpForLevel(
              AchievementsRepository.levelFiveGoal,
            ).toDouble(),
    label:
        (i) =>
            '${i.xp} / '
            '${AchievementsRepository.xpForLevel(AchievementsRepository.levelFiveGoal)} XP',
  ),
  _Rule(
    definition: const AchievementDefinition(
      id: 'level_10',
      title: 'Level 10',
      requirement: 'Reach level 10.',
      category: 'levels',
    ),
    met:
        (i) =>
            i.xp >=
            AchievementsRepository.xpForLevel(
              AchievementsRepository.levelTenGoal,
            ),
    current: (i) => i.xp.toDouble(),
    target:
        (i) =>
            AchievementsRepository.xpForLevel(
              AchievementsRepository.levelTenGoal,
            ).toDouble(),
    label:
        (i) =>
            '${i.xp} / '
            '${AchievementsRepository.xpForLevel(AchievementsRepository.levelTenGoal)} XP',
  ),
];
