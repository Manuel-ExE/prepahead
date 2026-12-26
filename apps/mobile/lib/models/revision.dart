import 'mastery.dart';
import 'study_models.dart';

/// Why a question was placed in the smart-revision queue.
///
/// A question can carry several reasons at once; the UI lists them all so a
/// recommendation is always explainable. Nothing here is invented: every reason
/// is derived from the immutable answer log via the mastery engine, or from the
/// question's own revision schedule.
enum RevisionReason {
  incorrect,
  recentIncorrect,
  weakTopic,
  lowMastery,
  dueForRevision,
  needsMoreData;

  String get label => switch (this) {
    RevisionReason.incorrect => 'Answered incorrectly before',
    RevisionReason.recentIncorrect => 'Most recent attempt was wrong',
    RevisionReason.weakTopic => 'Topic is a weak area',
    RevisionReason.lowMastery => 'Low measured mastery',
    RevisionReason.dueForRevision => 'Due for revision',
    RevisionReason.needsMoreData => 'Too few attempts to confirm mastery',
  };
}

/// One previously attempted question that still needs practice, with the
/// evidence behind its position in the queue.
class RevisionItem {
  const RevisionItem({
    required this.question,
    required this.priority,
    required this.reasons,
    required this.mastery,
    required this.topicMastery,
    required this.lastAttemptCorrect,
    required this.isDue,
    required this.dueAtMs,
  });

  final StudyQuestion question;

  /// Higher means revise sooner. Deterministic for a given answer log.
  final double priority;

  /// Human-readable, ordered reasons (see [RevisionReason]).
  final List<RevisionReason> reasons;

  final QuestionMastery mastery;

  /// The owning topic's measured mastery, or null when it cannot be built.
  final TopicMastery? topicMastery;

  final bool? lastAttemptCorrect;

  /// True when this question is available to revise now: either it has never
  /// been scheduled, or its schedule has reached its due time.
  final bool isDue;

  final int? dueAtMs;

  String get questionId => question.id;

  int get attempts => mastery.attempts;

  int get correct => mastery.correct;

  /// Compact one-line explanation for the UI.
  String get explanation => reasons.map((reason) => reason.label).join(' · ');
}

/// The ordering of revision work at a point in time.
class RevisionQueue {
  const RevisionQueue({required this.items, required this.generatedAtMs});

  static const RevisionQueue empty = RevisionQueue(items: [], generatedAtMs: 0);

  /// Items needing practice, ordered most-urgent first.
  final List<RevisionItem> items;

  final int generatedAtMs;

  bool get isEmpty => items.isEmpty;

  int get totalCandidates => items.length;

  /// How many items are available to revise right now.
  int get dueCount => items.where((item) => item.isDue).length;

  bool get hasDue => dueCount > 0;
}
