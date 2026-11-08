/// Topic-level weakness classification computed from real question attempts.
///
/// A topic is never marked weak because of a single failed exam year; it
/// needs at least [TopicPerformanceThresholds.minAttempts] attempts before
/// accuracy is trusted.

enum WeaknessBand { critical, weak, developing, strong, excellent }

extension WeaknessBandX on WeaknessBand {
  String get label => switch (this) {
    WeaknessBand.critical => 'Critical',
    WeaknessBand.weak => 'Weak',
    WeaknessBand.developing => 'Developing',
    WeaknessBand.strong => 'Strong',
    WeaknessBand.excellent => 'Excellent',
  };

  static WeaknessBand fromAccuracy(double accuracy) {
    if (accuracy < 0.40) return WeaknessBand.critical;
    if (accuracy < 0.60) return WeaknessBand.weak;
    if (accuracy < 0.75) return WeaknessBand.developing;
    if (accuracy < 0.90) return WeaknessBand.strong;
    return WeaknessBand.excellent;
  }
}

abstract final class TopicPerformanceThresholds {
  /// Minimum attempts before a topic's accuracy is considered meaningful.
  static const minAttempts = 5;
}

class TopicPerformance {
  const TopicPerformance({
    required this.subjectId,
    required this.topic,
    required this.attempts,
    required this.correct,
    required this.accuracy,
    required this.averageTimeSeconds,
    required this.recentAccuracy,
    required this.previousAccuracy,
  });

  final String subjectId;
  final String topic;
  final int attempts;
  final int correct;
  final double accuracy;
  final double averageTimeSeconds;
  final double recentAccuracy;
  final double previousAccuracy;

  WeaknessBand get band => WeaknessBandX.fromAccuracy(accuracy);

  /// Positive when the recent half of attempts beats the earlier half.
  double get trend => recentAccuracy - previousAccuracy;

  bool get isPriority =>
      attempts >= TopicPerformanceThresholds.minAttempts &&
      (band == WeaknessBand.critical || band == WeaknessBand.weak);
}
