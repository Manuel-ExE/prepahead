import 'question.dart';

/// One answered question within an attempt.
class AnswerRecord {
  final Question question;
  final int? selectedIndex;

  /// How sure the student was: 'sure', 'guess' or null (not marked).
  final String? confidence;

  const AnswerRecord({
    required this.question,
    required this.selectedIndex,
    this.confidence,
  });

  bool get isCorrect => selectedIndex == question.answerIndex;
  bool get isAnswered => selectedIndex != null;
  bool get isLuckyGuess => confidence == 'guess' && isCorrect;
  bool get isOverconfident => confidence == 'sure' && !isCorrect;
}

/// The full result of one finished test (in memory, this session).
class AttemptResult {
  final DateTime date;
  final List<AnswerRecord> records;
  final int secondsUsed;
  final bool timeUp;

  const AttemptResult({
    required this.date,
    required this.records,
    required this.secondsUsed,
    required this.timeUp,
  });

  int get total => records.length;
  int get correctCount => records.where((r) => r.isCorrect).length;
  double get scorePct =>
      total == 0 ? 0 : (correctCount / total) * 100;
}

/// A finished test saved to device storage (no question objects, just tallies).
class SavedAttempt {
  final DateTime date;
  final int total;
  final int correct;
  final double scorePct;
  final Map<String, List<int>> subjectScores; // subject -> [correct, total]
  final List<String> weakTopics;
  final int luckyGuesses; // marked 'guess' and still correct
  final int overconfident; // marked 'sure' but wrong

  const SavedAttempt({
    required this.date,
    required this.total,
    required this.correct,
    required this.scorePct,
    required this.subjectScores,
    required this.weakTopics,
    this.luckyGuesses = 0,
    this.overconfident = 0,
  });

  Map<String, dynamic> toJson() => {
        'date': date.toIso8601String(),
        'total': total,
        'correct': correct,
        'scorePct': scorePct,
        'subjectScores': subjectScores,
        'weakTopics': weakTopics,
        'luckyGuesses': luckyGuesses,
        'overconfident': overconfident,
      };

  factory SavedAttempt.fromJson(Map<String, dynamic> json) => SavedAttempt(
        date: DateTime.parse(json['date'] as String),
        total: json['total'] as int,
        correct: json['correct'] as int,
        scorePct: (json['scorePct'] as num).toDouble(),
        subjectScores: (json['subjectScores'] as Map<String, dynamic>).map(
          (k, v) => MapEntry(k, List<int>.from(v as List)),
        ),
        weakTopics: List<String>.from(json['weakTopics'] as List),
        luckyGuesses: (json['luckyGuesses'] as num?)?.toInt() ?? 0,
        overconfident: (json['overconfident'] as num?)?.toInt() ?? 0,
      );
}
