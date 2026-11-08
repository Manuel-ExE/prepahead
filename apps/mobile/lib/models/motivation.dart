/// Personalized motivational feedback derived from actual performance data.
/// Messages rotate so the same encouragement is not repeated constantly.
class MotivationalFeedback {
  MotivationalFeedback._();

  static final List<String> _excellent = [
    'Excellent work, {name}! You are making great progress. Keep it up!',
    'You scored {score}%! Your hard work is paying off, {name}.',
  ];
  static final List<String> _improved = [
    'You are improving, {name}! This attempt is better than your previous one.',
  ];
  static final List<String> _effort = [
    'Good effort, {name}! Every question you attempt is a chance to learn.',
  ];
  static final List<String> _poor = [
    'Do not give up, {name}. Your mistakes show exactly what to work on next.',
  ];
  static final List<String> _sessionDone = [
    'Study session completed, {name}! Another step towards your JAMB goal.',
  ];

  static int _cursor = 0;

  static String _pick(List<String> options, String name, int? score) {
    final template = options[_cursor++ % options.length];
    return template
        .replaceAll('{name}', name)
        .replaceAll('{score}', score?.toString() ?? '');
  }

  /// [accuracy] is 0..1 for the session, [previousAccuracy] the prior one.
  static String forSessionResult({
    required String name,
    required double accuracy,
    double? previousAccuracy,
  }) {
    final score = (accuracy * 100).round();
    if (previousAccuracy != null && accuracy > previousAccuracy + 0.02) {
      return _pick(_improved, name, score);
    }
    if (accuracy >= 0.9) return _pick(_excellent, name, score);
    if (accuracy >= 0.6) return _pick(_effort, name, score);
    return _pick(_poor, name, score);
  }

  static String forSessionComplete(String name) =>
      _pick(_sessionDone, name, null);

  static String greeting(String name, DateTime now) {
    final hour = now.hour;
    if (hour < 12) return 'Good morning, $name!';
    if (hour < 17) return 'Good afternoon, $name!';
    return 'Good evening, $name!';
  }
}
