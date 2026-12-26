import 'study_models.dart';

/// One recorded attempt at a question. Only the outcome and the time matter to
/// the mastery engine, and both come straight from the immutable
/// `session_answers` log — nothing here is ever written back to it.
class MasteryAttempt {
  const MasteryAttempt({required this.correct, required this.atMs});

  final bool correct;
  final int atMs;
}

/// Objective, per-question mastery derived from the answer log.
///
/// [weightedScore] is a recency-weighted accuracy in `[0, 1]` where the most
/// recent attempt counts fully and each earlier attempt counts a fixed fraction
/// less (see `masteryRecencyDecay`). It is deliberately *not* influenced by
/// wall-clock gaps, so a student who studies intermittently is not punished.
/// [level] reuses the same bands as topic analytics via [strengthFromAccuracy],
/// and stays [TopicStrength.insufficientData] until [minimumAttemptsPerQuestion]
/// attempts exist — a single correct answer can never establish mastery.
class QuestionMastery {
  const QuestionMastery({
    required this.questionId,
    required this.subjectId,
    required this.topic,
    required this.attempts,
    required this.correct,
    required this.weightedScore,
    required this.level,
  });

  final String questionId;
  final String subjectId;
  final String topic;
  final int attempts;
  final int correct;

  /// Recency-weighted accuracy in `[0, 1]`; recent attempts dominate.
  final double weightedScore;

  final TopicStrength level;

  double get weightedAccuracy => weightedScore * 100;

  Map<String, Object?> toJson() => {
    's': subjectId,
    't': topic,
    'a': attempts,
    'c': correct,
    'w': weightedScore,
    'l': level.name,
  };

  factory QuestionMastery.fromJson(
    String questionId,
    Map<String, Object?> json,
  ) {
    return QuestionMastery(
      questionId: questionId,
      subjectId: json['s']! as String,
      topic: json['t']! as String,
      attempts: json['a']! as int,
      correct: json['c']! as int,
      weightedScore: (json['w']! as num).toDouble(),
      level: TopicStrength.values.byName(json['l']! as String),
    );
  }
}

/// Whether a topic is getting stronger or weaker over time, from comparing the
/// recency-weighted accuracy of the older half of its attempts with the newer
/// half. [stable] also covers the case where there are too few attempts to
/// judge a direction.
enum MasteryTrend {
  improving,
  stable,
  declining;

  String get label => switch (this) {
    MasteryTrend.improving => 'Improving',
    MasteryTrend.stable => 'Stable',
    MasteryTrend.declining => 'Declining',
  };
}

/// Objective topic mastery: the average of its distinct questions' per-question
/// mastery, so re-answering one question many times cannot inflate the topic.
class TopicMastery {
  const TopicMastery({
    required this.subjectId,
    required this.topic,
    required this.questions,
    required this.attempts,
    required this.correct,
    required this.weightedScore,
    required this.level,
    required this.trend,
  });

  final String subjectId;
  final String topic;

  /// Number of distinct questions attempted in this topic.
  final int questions;
  final int attempts;
  final int correct;
  final double weightedScore;
  final TopicStrength level;
  final MasteryTrend trend;

  double get weightedAccuracy => weightedScore * 100;

  /// Stable key used for lookups and persistence.
  String get key => topicKey(subjectId, topic);

  Map<String, Object?> toJson() => {
    's': subjectId,
    't': topic,
    'q': questions,
    'a': attempts,
    'c': correct,
    'w': weightedScore,
    'l': level.name,
    'd': trend.name,
  };

  factory TopicMastery.fromJson(Map<String, Object?> json) {
    return TopicMastery(
      subjectId: json['s']! as String,
      topic: json['t']! as String,
      questions: json['q']! as int,
      attempts: json['a']! as int,
      correct: json['c']! as int,
      weightedScore: (json['w']! as num).toDouble(),
      level: TopicStrength.values.byName(json['l']! as String),
      trend: MasteryTrend.values.byName(json['d']! as String),
    );
  }
}

String topicKey(String subjectId, String topic) =>
    '${subjectId.toLowerCase()}|${topic.toLowerCase()}';

/// An immutable, serialisable view of measured mastery at a point in time.
///
/// It is fully derived from the answer log, so rebuilding it always reproduces
/// the same figures; persisting it is only a cache for fast reads.
class MasterySnapshot {
  const MasterySnapshot({
    required this.generatedAtMs,
    required this.questions,
    required this.topics,
  });

  static const int version = 1;

  static const MasterySnapshot empty = MasterySnapshot(
    generatedAtMs: 0,
    questions: [],
    topics: [],
  );

  final int generatedAtMs;
  final List<QuestionMastery> questions;
  final List<TopicMastery> topics;

  bool get isEmpty => questions.isEmpty;

  Map<String, QuestionMastery> get questionsById => {
    for (final question in questions) question.questionId: question,
  };

  Map<String, TopicMastery> get topicsByKey => {
    for (final topic in topics) topic.key: topic,
  };

  QuestionMastery? question(String questionId) => questionsById[questionId];

  TopicMastery? topicMastery(String subjectId, String topic) =>
      topicsByKey[topicKey(subjectId, topic)];

  Map<String, Object?> toJson() => {
    'version': version,
    'generatedAtMs': generatedAtMs,
    'questions': {
      for (final question in questions) question.questionId: question.toJson(),
    },
    'topics': {for (final topic in topics) topic.key: topic.toJson()},
  };

  factory MasterySnapshot.fromJson(Map<String, Object?> json) {
    final rawQuestions =
        (json['questions'] as Map<String, Object?>?) ?? const {};
    final rawTopics = (json['topics'] as Map<String, Object?>?) ?? const {};
    return MasterySnapshot(
      generatedAtMs: (json['generatedAtMs'] as num?)?.toInt() ?? 0,
      questions: [
        for (final entry in rawQuestions.entries)
          QuestionMastery.fromJson(
            entry.key,
            (entry.value! as Map).cast<String, Object?>(),
          ),
      ],
      topics: [
        for (final entry in rawTopics.entries)
          TopicMastery.fromJson((entry.value! as Map).cast<String, Object?>()),
      ],
    );
  }
}
