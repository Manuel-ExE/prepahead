import '../models/attempt.dart';
import '../models/question.dart';

/// Performance on one topic within an attempt.
class TopicScore {
  final String subject;
  final String topic;
  final int correct;
  final int total;

  const TopicScore({
    required this.subject,
    required this.topic,
    required this.correct,
    required this.total,
  });

  double get pct => total == 0 ? 0 : (correct / total) * 100;

  String get label {
    if (pct < 50) return 'Weak';
    if (pct < 75) return 'Improving';
    return 'Strong';
  }
}

/// The heart of the app: groups answers by subject and topic and finds
/// where the student is struggling.
class Analyzer {
  /// Pairs each question with the student's selected option.
  /// [confidence] is an optional index-keyed map of 'sure'/'guess' marks.
  static List<AnswerRecord> buildRecords(
    List<Question> questions,
    List<int?> selections, [
    Map<int, String?>? confidence,
  ]) {
    final records = <AnswerRecord>[];
    for (var i = 0; i < questions.length; i++) {
      records.add(
        AnswerRecord(
          question: questions[i],
          selectedIndex: selections[i],
          confidence: confidence?[i],
        ),
      );
    }
    return records;
  }

  /// Per-topic scores, sorted weakest first.
  static List<TopicScore> topicScores(List<AnswerRecord> records) {
    final map = <String, List<int>>{}; // 'subject|topic' -> [correct, total]
    for (final r in records) {
      final key = '${r.question.subject}|${r.question.topic}';
      final entry = map.putIfAbsent(key, () => [0, 0]);
      if (r.isCorrect) entry[0]++;
      entry[1]++;
    }
    final scores =
        map.entries.map((e) {
          final parts = e.key.split('|');
          return TopicScore(
            subject: parts[0],
            topic: parts[1],
            correct: e.value[0],
            total: e.value[1],
          );
        }).toList();
    scores.sort((a, b) => a.pct.compareTo(b.pct));
    return scores;
  }

  /// Topics below [threshold] percent, weakest first.
  static List<TopicScore> weakAreas(
    List<AnswerRecord> records, {
    double threshold = 50,
  }) => topicScores(records).where((t) => t.pct < threshold).toList();

  /// Topics between 50 and 75 percent: passed, but not comfortably.
  static List<TopicScore> improvingAreas(List<AnswerRecord> records) =>
      topicScores(records).where((t) => t.pct >= 50 && t.pct < 75).toList();

  /// Converts a finished attempt into the slim object saved on device.
  static SavedAttempt toSavedAttempt(AttemptResult result) {
    final topics = topicScores(result.records);
    final subjects = <String, List<int>>{};
    for (final r in result.records) {
      final entry = subjects.putIfAbsent(r.question.subject, () => [0, 0]);
      if (r.isCorrect) entry[0]++;
      entry[1]++;
    }
    return SavedAttempt(
      date: result.date,
      total: result.total,
      correct: result.correctCount,
      scorePct: result.scorePct,
      subjectScores: subjects,
      weakTopics:
          topics
              .where((t) => t.pct < 50)
              .map((t) => '${t.topic} (${t.subject}) ${t.pct.round()}%')
              .toList(),
      luckyGuesses: result.records.where((r) => r.isLuckyGuess).length,
      overconfident: result.records.where((r) => r.isOverconfident).length,
    );
  }
}
