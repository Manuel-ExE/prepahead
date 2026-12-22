/// A compact SM-2-inspired schedule for question-based flashcards.
///
/// The schedule is kept in local `AppSettings` JSON so this feature does not
/// require a Drift schema migration or generated-code update.
enum RecallRating { again, hard, good, easy }

class SpacedRepetitionSchedule {
  const SpacedRepetitionSchedule({
    required this.dueAtMs,
    required this.intervalDays,
    required this.easeFactor,
    required this.repetitions,
    required this.reviewedAtMs,
  });

  final int dueAtMs;
  final int intervalDays;
  final double easeFactor;
  final int repetitions;
  final int? reviewedAtMs;

  factory SpacedRepetitionSchedule.newCard({int? nowMs}) {
    final now = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    return SpacedRepetitionSchedule(
      dueAtMs: now,
      intervalDays: 0,
      easeFactor: 2.5,
      repetitions: 0,
      reviewedAtMs: null,
    );
  }

  factory SpacedRepetitionSchedule.fromJson(Map<String, dynamic> json) {
    return SpacedRepetitionSchedule(
      dueAtMs: _asInt(json['dueAtMs'], fallback: 0),
      intervalDays: _asInt(json['intervalDays'], fallback: 0),
      easeFactor: _asDouble(json['easeFactor'], fallback: 2.5),
      repetitions: _asInt(json['repetitions'], fallback: 0),
      reviewedAtMs:
          json['reviewedAtMs'] == null
              ? null
              : _asInt(json['reviewedAtMs'], fallback: 0),
    );
  }

  Map<String, Object?> toJson() => {
    'dueAtMs': dueAtMs,
    'intervalDays': intervalDays,
    'easeFactor': easeFactor,
    'repetitions': repetitions,
    'reviewedAtMs': reviewedAtMs,
  };

  bool isDue({int? nowMs}) =>
      dueAtMs <= (nowMs ?? DateTime.now().millisecondsSinceEpoch);

  SpacedRepetitionSchedule review(RecallRating rating, {int? nowMs}) {
    final now = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    var nextEase = easeFactor;
    var nextInterval = intervalDays;
    var nextRepetitions = repetitions;

    switch (rating) {
      case RecallRating.again:
        nextRepetitions = 0;
        nextInterval = 1;
        nextEase = _clampEase(easeFactor - 0.20);
        break;
      case RecallRating.hard:
        nextInterval =
            repetitions == 0 ? 1 : _boundedDays((intervalDays * 1.2).round());
        nextEase = _clampEase(easeFactor - 0.15);
        nextRepetitions = repetitions + 1;
        break;
      case RecallRating.good:
        nextInterval = switch (repetitions) {
          0 => 1,
          1 => 3,
          _ => _boundedDays((intervalDays * easeFactor).round()),
        };
        nextRepetitions = repetitions + 1;
        break;
      case RecallRating.easy:
        nextInterval = switch (repetitions) {
          0 => 4,
          1 => 6,
          _ => _boundedDays((intervalDays * easeFactor * 1.3).round()),
        };
        nextEase = _clampEase(easeFactor + 0.15);
        nextRepetitions = repetitions + 1;
        break;
    }

    nextInterval = _boundedDays(nextInterval);
    final dueAt =
        rating == RecallRating.again
            ? now + const Duration(minutes: 10).inMilliseconds
            : now + Duration(days: nextInterval).inMilliseconds;
    return SpacedRepetitionSchedule(
      dueAtMs: dueAt,
      intervalDays: nextInterval,
      easeFactor: nextEase,
      repetitions: nextRepetitions,
      reviewedAtMs: now,
    );
  }

  static int _boundedDays(int value) => value.clamp(1, 90).toInt();

  static double _clampEase(double value) => value.clamp(1.3, 3.0).toDouble();

  static int _asInt(dynamic value, {required int fallback}) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse('$value') ?? fallback;
  }

  static double _asDouble(dynamic value, {required double fallback}) {
    if (value is num) return value.toDouble();
    return double.tryParse('$value') ?? fallback;
  }
}
