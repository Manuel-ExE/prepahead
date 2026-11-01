import 'study_models.dart';

enum SkillSignal { strength, needsWork, developing, notMeasured }

extension SkillSignalLabel on SkillSignal {
  String get label => switch (this) {
        SkillSignal.strength => 'Strength',
        SkillSignal.needsWork => 'Needs practice',
        SkillSignal.developing => 'Developing',
        SkillSignal.notMeasured => 'Not measured',
      };
}

class AssessmentSkillStat {
  const AssessmentSkillStat({
    required this.name,
    required this.correct,
    required this.incorrect,
    required this.unanswered,
    this.subjectName,
  });

  final String name;
  final String? subjectName;
  final int correct;
  final int incorrect;
  final int unanswered;

  int get attempted => correct + incorrect;
  int get total => attempted + unanswered;
  double get accuracy => attempted == 0 ? 0 : correct / attempted;
  double get accuracyPercent => accuracy * 100;
  bool get isEarlySignal => attempted > 0 && attempted < 3;

  SkillSignal get signal {
    if (attempted == 0) return SkillSignal.notMeasured;
    if (accuracy >= 0.75) return SkillSignal.strength;
    if (accuracy < 0.50) return SkillSignal.needsWork;
    return SkillSignal.developing;
  }
}

class AssessmentAnalytics {
  const AssessmentAnalytics({
    required this.score,
    required this.subjects,
    required this.topics,
  });

  final StudyScore score;
  final List<AssessmentSkillStat> subjects;
  final List<AssessmentSkillStat> topics;

  AssessmentSkillStat? get strongestTopic =>
      _lastSignal(topics, SkillSignal.strength);
  AssessmentSkillStat? get focusTopic =>
      _firstSignal(topics, SkillSignal.needsWork);

  AssessmentSkillStat? get strongestSubject =>
      _lastSignal(subjects, SkillSignal.strength);

  AssessmentSkillStat? get focusSubject =>
      _firstSignal(subjects, SkillSignal.needsWork);

  AssessmentSkillStat? _firstSignal(
    List<AssessmentSkillStat> stats,
    SkillSignal signal,
  ) {
    for (final stat in stats) {
      if (stat.signal == signal) return stat;
    }
    return null;
  }

  AssessmentSkillStat? _lastSignal(
    List<AssessmentSkillStat> stats,
    SkillSignal signal,
  ) {
    for (final stat in stats.reversed) {
      if (stat.signal == signal) return stat;
    }
    return null;
  }
}

AssessmentAnalytics calculateAssessmentAnalytics(
  List<StudyQuestion> questions,
  Map<String, String?> answers,
) {
  final subjects = <String, _SkillAccumulator>{};
  final topics = <String, _SkillAccumulator>{};
  var correct = 0;
  var incorrect = 0;
  var unanswered = 0;

  for (final question in questions) {
    final selected = answers[question.id];
    final isUnanswered = selected == null;
    final isCorrect = !isUnanswered && selected == question.correctOptionId;
    if (isUnanswered) {
      unanswered++;
    } else if (isCorrect) {
      correct++;
    } else {
      incorrect++;
    }

    final subjectKey = question.subjectId.trim().toLowerCase();
    final topicKey = '$subjectKey|${question.topic.trim().toLowerCase()}';
    subjects
        .putIfAbsent(
          subjectKey,
          () => _SkillAccumulator(displaySubjectName(question.subjectId)),
        )
        .record(isCorrect: isCorrect, isUnanswered: isUnanswered);
    topics
        .putIfAbsent(
          topicKey,
          () => _SkillAccumulator(
            question.topic.trim(),
            subjectName: displaySubjectName(question.subjectId),
          ),
        )
        .record(isCorrect: isCorrect, isUnanswered: isUnanswered);
  }

  List<AssessmentSkillStat> buildStats(
    Map<String, _SkillAccumulator> accumulators,
  ) =>
      [
        for (final entry in accumulators.entries)
          AssessmentSkillStat(
            name: entry.value.name,
            subjectName: entry.value.subjectName,
            correct: entry.value.correct,
            incorrect: entry.value.incorrect,
            unanswered: entry.value.unanswered,
          ),
      ]..sort((a, b) {
          if (a.attempted == 0 && b.attempted > 0) return 1;
          if (b.attempted == 0 && a.attempted > 0) return -1;
          final byAccuracy = a.accuracy.compareTo(b.accuracy);
          return byAccuracy != 0 ? byAccuracy : a.name.compareTo(b.name);
        });

  return AssessmentAnalytics(
    score: StudyScore(
      correct: correct,
      incorrect: incorrect,
      unanswered: unanswered,
    ),
    subjects: buildStats(subjects),
    topics: buildStats(topics),
  );
}

class _SkillAccumulator {
  _SkillAccumulator(this.name, {this.subjectName});

  final String name;
  final String? subjectName;
  int correct = 0;
  int incorrect = 0;
  int unanswered = 0;

  void record({required bool isCorrect, required bool isUnanswered}) {
    if (isUnanswered) {
      unanswered++;
    } else if (isCorrect) {
      correct++;
    } else {
      incorrect++;
    }
  }
}
