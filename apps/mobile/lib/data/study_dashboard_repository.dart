import '../models/mastery.dart';
import '../models/study_models.dart';
import '../models/student_progress.dart';
import 'database.dart';
import 'mastery_repository.dart';
import 'revision_repository.dart';
import 'study_repository.dart';
import 'study_tools_repository.dart';

/// How many revision candidates a dashboard snapshot will look at. The queue
/// is already ordered most-urgent-first, so a generous cap keeps the summary
/// counts accurate without loading an unbounded list.
const int _dashboardQueueLimit = 1000;

/// A single weak-topic recommendation drawn from the measured mastery engine.
class StudyDashboardWeakTopic {
  const StudyDashboardWeakTopic({
    required this.subjectId,
    required this.topic,
    required this.level,
    required this.accuracy,
    required this.attempts,
    required this.trend,
  });

  final String subjectId;
  final String topic;

  /// The existing classification band (critical/weak/developing/…), never a
  /// value invented for the dashboard.
  final TopicStrength level;

  /// Recency-weighted accuracy as a percentage in `[0, 100]`.
  final double accuracy;
  final int attempts;
  final MasteryTrend trend;
}

/// The measured-mastery overview. Figures are only surfaced once the engine
/// has enough evidence to classify a topic; otherwise the dashboard says so
/// rather than fabricating a percentage.
class MasteryOverview {
  const MasteryOverview({
    required this.measuredTopics,
    required this.classifiedTopics,
    required this.weakTopics,
    required this.strongTopics,
    required this.insufficientTopics,
    required this.averageAccuracy,
  });

  /// Topics with any recorded evidence at all.
  final int measuredTopics;

  /// Topics with enough attempts and distinct questions to be classified.
  final int classifiedTopics;

  /// Classified topics at critical or weak.
  final int weakTopics;

  /// Classified topics at strong or excellent.
  final int strongTopics;

  /// Topics still below the minimum evidence threshold.
  final int insufficientTopics;

  /// Average recency-weighted accuracy (%) across classified topics, or null
  /// when nothing can be classified yet — never a fabricated number.
  final double? averageAccuracy;

  bool get hasEvidence => measuredTopics > 0;
  bool get hasSufficientEvidence => classifiedTopics > 0;

  static const MasteryOverview empty = MasteryOverview(
    measuredTopics: 0,
    classifiedTopics: 0,
    weakTopics: 0,
    strongTopics: 0,
    insufficientTopics: 0,
    averageAccuracy: null,
  );
}

/// Smart-revision queue summary. Uses the same counts the revision screen
/// shows, so the two never disagree beyond the queue cap.
class StudyDashboardRevision {
  const StudyDashboardRevision({
    required this.candidates,
    required this.dueCount,
    required this.scheduledCount,
  });

  /// Questions currently in the revision queue.
  final int candidates;

  /// Questions available to revise right now.
  final int dueCount;

  /// Questions smart revision has a review schedule for.
  final int scheduledCount;

  bool get hasQueue => candidates > 0;
  bool get hasDue => dueCount > 0;

  static const StudyDashboardRevision empty = StudyDashboardRevision(
    candidates: 0,
    dueCount: 0,
    scheduledCount: 0,
  );
}

/// Flashcard deck summary. [due] is the full due count, not the length of a
/// capped review query.
class StudyDashboardFlashcards {
  const StudyDashboardFlashcards({required this.total, required this.due});

  /// Every saved flashcard.
  final int total;

  /// Flashcards due for review right now.
  final int due;

  static const StudyDashboardFlashcards empty = StudyDashboardFlashcards(
    total: 0,
    due: 0,
  );
}

/// A read-only view model for the Study Dashboard. Assembled entirely from the
/// existing mastery, revision, flashcard, bookmark and progress repositories,
/// so the dashboard never introduces a parallel analytics engine.
class StudyDashboardSummary {
  const StudyDashboardSummary({
    required this.generatedAtMs,
    required this.hasHistory,
    required this.mastery,
    required this.weakTopics,
    required this.revision,
    required this.flashcards,
    required this.bookmarks,
    required this.progress,
  });

  final int generatedAtMs;

  /// True once the student has any recorded study activity.
  final bool hasHistory;

  final MasteryOverview mastery;

  /// Weak-topic recommendations, weakest first.
  final List<StudyDashboardWeakTopic> weakTopics;
  final StudyDashboardRevision revision;
  final StudyDashboardFlashcards flashcards;

  /// Number of bookmarked questions.
  final int bookmarks;

  /// Unchanged study progress (XP, weekly XP, streak and best streak).
  final StudyProgress progress;

  static const StudyDashboardSummary empty = StudyDashboardSummary(
    generatedAtMs: 0,
    hasHistory: false,
    mastery: MasteryOverview.empty,
    weakTopics: [],
    revision: StudyDashboardRevision.empty,
    flashcards: StudyDashboardFlashcards.empty,
    bookmarks: 0,
    progress: StudyProgress(
      xp: 0,
      weeklyXp: 0,
      streakDays: 0,
      bestStreakDays: 0,
      streakBonusXp: 0,
      completedSessions: 0,
      correctAnswers: 0,
    ),
  );
}

/// Assembles [StudyDashboardSummary] from the repositories that already exist.
///
/// Mastery is rebuilt exactly once per load: [RevisionRepository.buildQueue]
/// recomputes mastery from the immutable answer log and persists it, and the
/// overview then reads that same snapshot with [MasteryRepository.loadSnapshot]
/// instead of triggering a second rebuild.
class StudyDashboardRepository {
  factory StudyDashboardRepository(
    AppDatabase database, {
    StudyRepository? studies,
    MasteryRepository? mastery,
    RevisionRepository? revision,
    StudyToolsRepository? tools,
  }) {
    // One mastery instance is shared with the revision repository so a single
    // load rebuilds mastery exactly once.
    final masteryRepository = mastery ?? MasteryRepository(database);
    return StudyDashboardRepository._(
      database,
      studies: studies ?? StudyRepository(database),
      mastery: masteryRepository,
      revision:
          revision ?? RevisionRepository(database, mastery: masteryRepository),
      tools: tools ?? StudyToolsRepository(database),
    );
  }

  StudyDashboardRepository._(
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

  /// Loads the dashboard view model. Pass [nowMs] in tests for determinism.
  Future<StudyDashboardSummary> loadSummary({int? nowMs}) async {
    final now = nowMs ?? DateTime.now().millisecondsSinceEpoch;

    // Builds the revision queue, which rebuilds mastery from the answer log and
    // persists it — so the snapshot read below is that single rebuild, not a
    // second one.
    final queue = await revision.buildQueue(
      limit: _dashboardQueueLimit,
      nowMs: now,
    );

    final results = await Future.wait<Object>([
      mastery.loadSnapshot(),
      studies.loadStudyProgress(),
      studies.bookmarkCount(),
      tools.loadAllFlashcards(),
      revision.scheduledCount(),
    ]);

    final snapshot = results[0] as MasterySnapshot;
    final progress = results[1] as StudyProgress;
    final bookmarkCount = results[2] as int;
    final allCards = results[3] as List<ScheduledStudyCard>;
    final scheduledCount = results[4] as int;

    final allTopics = snapshot.topics;
    final classified = [
      for (final topic in allTopics)
        if (topic.level != TopicStrength.insufficientData) topic,
    ];
    final weak =
        classified
            .where(
              (topic) =>
                  topic.level == TopicStrength.critical ||
                  topic.level == TopicStrength.weak,
            )
            .toList()
          ..sort((a, b) => a.weightedScore.compareTo(b.weightedScore));
    final strong =
        classified
            .where(
              (topic) =>
                  topic.level == TopicStrength.strong ||
                  topic.level == TopicStrength.excellent,
            )
            .length;
    final insufficient = allTopics.length - classified.length;

    double? averageAccuracy;
    if (classified.isNotEmpty) {
      final total = classified.fold<double>(
        0,
        (sum, topic) => sum + topic.weightedScore,
      );
      averageAccuracy = total / classified.length * 100;
    }

    final dueFlashcards =
        allCards.where((card) => card.schedule.isDue(nowMs: now)).length;

    return StudyDashboardSummary(
      generatedAtMs: now,
      hasHistory:
          snapshot.questions.isNotEmpty || progress.completedSessions > 0,
      mastery: MasteryOverview(
        measuredTopics: allTopics.length,
        classifiedTopics: classified.length,
        weakTopics: weak.length,
        strongTopics: strong,
        insufficientTopics: insufficient,
        averageAccuracy: averageAccuracy,
      ),
      weakTopics: [
        for (final topic in weak.take(3))
          StudyDashboardWeakTopic(
            subjectId: topic.subjectId,
            topic: topic.topic,
            level: topic.level,
            accuracy: topic.weightedScore * 100,
            attempts: topic.attempts,
            trend: topic.trend,
          ),
      ],
      revision: StudyDashboardRevision(
        candidates: queue.totalCandidates,
        dueCount: queue.dueCount,
        scheduledCount: scheduledCount,
      ),
      flashcards: StudyDashboardFlashcards(
        total: allCards.length,
        due: dueFlashcards,
      ),
      bookmarks: bookmarkCount,
      progress: progress,
    );
  }
}
