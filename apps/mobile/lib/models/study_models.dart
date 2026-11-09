import 'dart:convert';

import '../data/database.dart';

class StudyQuestion {
  const StudyQuestion({
    required this.id,
    required this.subjectId,
    required this.topic,
    required this.prompt,
    required this.options,
    required this.correctOptionId,
    required this.explanation,
    required this.sourceLabel,
    this.topicId,
    this.mappingStatus = 'legacy',
    this.mappingConfidence = 0,
    this.sourceStatus = 'unverified',
    this.mappingReviewStatus = 'pending',
    this.mappingReviewedBy,
    this.mappingReviewedAt,
  });

  final String id;
  final String subjectId;
  final String topic;
  final String prompt;
  final List<QuestionOption> options;
  final String correctOptionId;
  final String explanation;
  final String sourceLabel;
  final String? topicId;
  final String mappingStatus;
  final double mappingConfidence;
  final String sourceStatus;
  final String mappingReviewStatus;
  final String? mappingReviewedBy;
  final String? mappingReviewedAt;

  bool get isCanonicalTopicMapped =>
      topicId != null &&
      topicId!.trim().isNotEmpty &&
      (mappingStatus == 'suggested' || mappingStatus == 'verified');

  bool get isVerifiedTopicMapped =>
      topicId != null &&
      topicId!.trim().isNotEmpty &&
      mappingStatus == 'verified';

  factory StudyQuestion.fromJson(Map<String, dynamic> json) {
    return StudyQuestion(
      id: json['id'] as String,
      subjectId: json['subjectId'] as String,
      // Keep the imported legacy label intact; canonical IDs are persisted
      // separately so old filters and saved attempts remain compatible.
      topic: json['topic'] as String,
      prompt: json['questionText'] as String,
      options: (json['options'] as List<dynamic>)
          .map((item) => QuestionOption.fromJson(item as Map<String, dynamic>))
          .toList(growable: false),
      correctOptionId: json['correctOptionId'] as String,
      explanation: json['explanation'] as String,
      sourceLabel: '${json['source']} (${json['license']})',
      topicId: (json['topicId'] as String?)?.trim(),
      mappingStatus: (json['mappingStatus'] as String?) ?? 'legacy',
      mappingConfidence: (json['mappingConfidence'] as num?)?.toDouble() ?? 0,
      sourceStatus: (json['sourceStatus'] as String?) ?? 'unverified',
      mappingReviewStatus:
          (json['mappingReviewStatus'] as String?) ??
          ((json['mappingStatus'] as String?) == 'verified'
              ? 'approved'
              : 'pending'),
      mappingReviewedBy: (json['mappingReviewedBy'] as String?)?.trim(),
      mappingReviewedAt: (json['mappingReviewedAt'] as String?)?.trim(),
    );
  }

  factory StudyQuestion.fromRow(Question row) {
    final options = (jsonDecode(row.optionsJson) as List<dynamic>)
        .map((item) => QuestionOption.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
    return StudyQuestion(
      id: row.id,
      subjectId: row.subjectId,
      topic: row.topic,
      prompt: row.prompt,
      options: options,
      correctOptionId: row.correctOptionId,
      explanation: row.explanation,
      sourceLabel: row.sourceLabel,
      topicId: row.topicId,
      mappingStatus: row.mappingStatus,
      mappingConfidence: row.mappingConfidence,
      sourceStatus: row.sourceStatus,
    );
  }
}

class QuestionOption {
  const QuestionOption({required this.id, required this.text});

  final String id;
  final String text;

  factory QuestionOption.fromJson(Map<String, dynamic> json) =>
      QuestionOption(id: json['id'] as String, text: json['text'] as String);

  Map<String, String> toJson() => {'id': id, 'text': text};
}

enum SessionMode { practice, timedMock }

enum PomodoroPreset { shortStudy, longStudy }

extension PomodoroPresetValues on PomodoroPreset {
  String get title => switch (this) {
    PomodoroPreset.shortStudy => 'Short study',
    PomodoroPreset.longStudy => 'Long study',
  };

  int get focusMinutes => switch (this) {
    PomodoroPreset.shortStudy => 25,
    PomodoroPreset.longStudy => 50,
  };

  int get breakMinutes => switch (this) {
    PomodoroPreset.shortStudy => 5,
    PomodoroPreset.longStudy => 10,
  };

  int get questionLimit => switch (this) {
    PomodoroPreset.shortStudy => 10,
    PomodoroPreset.longStudy => 20,
  };

  int get focusSeconds => focusMinutes * 60;
  int get breakSeconds => breakMinutes * 60;
}

enum PomodoroPhase { focus, breakTime }

PomodoroPhase? pomodoroPhaseFromStorage(String? value) => switch (value) {
  'focus' => PomodoroPhase.focus,
  'breakTime' => PomodoroPhase.breakTime,
  _ => null,
};

SessionMode sessionModeFromStorage(String value) {
  for (final mode in SessionMode.values) {
    if (mode.name == value) return mode;
  }
  return SessionMode.practice;
}

class SessionSnapshot {
  const SessionSnapshot({
    required this.id,
    required this.questions,
    required this.currentIndex,
    required this.answers,
    required this.status,
    required this.startedAt,
    required this.mode,
    required this.deadlineAt,
    this.flaggedQuestions = const <String>{},
    this.pomodoroFocusSeconds,
    this.pomodoroBreakSeconds,
    this.pomodoroPhase,
    this.pomodoroCyclesCompleted = 0,
  });

  final String id;
  final List<StudyQuestion> questions;
  final int currentIndex;
  final Map<String, String?> answers;
  final String status;
  final DateTime startedAt;
  final SessionMode mode;
  final DateTime? deadlineAt;
  final Set<String> flaggedQuestions;
  final int? pomodoroFocusSeconds;
  final int? pomodoroBreakSeconds;
  final PomodoroPhase? pomodoroPhase;
  final int pomodoroCyclesCompleted;

  bool get hasPomodoro =>
      pomodoroFocusSeconds != null &&
      pomodoroBreakSeconds != null &&
      pomodoroPhase != null;
}

class StudyScore {
  const StudyScore({
    required this.correct,
    required this.incorrect,
    required this.unanswered,
  });

  final int correct;
  final int incorrect;
  final int unanswered;

  int get total => correct + incorrect + unanswered;
  double get percentage => total == 0 ? 0 : correct * 100 / total;
}

/// Official classification bands for topic performance.
/// Minimum attempt threshold avoids noisy conclusions from tiny samples.
enum TopicStrength {
  critical, // < 40%
  weak, // 40–59%
  developing, // 60–74%
  strong, // 75–89%
  excellent, // 90–100%
  insufficientData, // below minimum attempts
}

extension TopicStrengthLabels on TopicStrength {
  String get label => switch (this) {
    TopicStrength.critical => 'Critical',
    TopicStrength.weak => 'Weak',
    TopicStrength.developing => 'Developing',
    TopicStrength.strong => 'Strong',
    TopicStrength.excellent => 'Excellent',
    TopicStrength.insufficientData => 'Not enough data',
  };

  String get reason => switch (this) {
    TopicStrength.critical => 'Accuracy below 40%. Prioritise revision.',
    TopicStrength.weak => 'Accuracy 40–59%. Needs focused practice.',
    TopicStrength.developing => 'Accuracy 60–74%. Improving but not solid yet.',
    TopicStrength.strong => 'Accuracy 75–89%. Solid understanding.',
    TopicStrength.excellent =>
      'Accuracy 90%+. Keep it sharp with light review.',
    TopicStrength.insufficientData =>
      'Fewer than the minimum attempts. Practise more before judging.',
  };

  bool get isPriority =>
      this == TopicStrength.critical || this == TopicStrength.weak;
}

class TopicStat {
  const TopicStat({
    required this.topic,
    required this.subjectId,
    required this.attempted,
    required this.correct,
  });

  final String topic;
  final String subjectId;
  final int attempted;
  final int correct;

  static const int minimumAttemptsForClassification = 5;

  double get accuracy => attempted == 0 ? 0 : correct * 100 / attempted;

  TopicStrength get strength {
    if (attempted < minimumAttemptsForClassification) {
      return TopicStrength.insufficientData;
    }
    final a = accuracy;
    if (a < 40) return TopicStrength.critical;
    if (a < 60) return TopicStrength.weak;
    if (a < 75) return TopicStrength.developing;
    if (a < 90) return TopicStrength.strong;
    return TopicStrength.excellent;
  }

  /// Legacy helper used by existing home cards. Prefer [strength].
  bool get isWeak => strength.isPriority;

  int get incorrect => attempted - correct;
}

class SubjectInfo {
  const SubjectInfo({
    required this.id,
    required this.name,
    required this.questionCount,
  });

  final String id;
  final String name;
  final int questionCount;
}

String displaySubjectName(String subjectId) {
  if (subjectId == 'use-of-english') return 'Use of English';
  if (subjectId == 'christian-religious-studies') {
    return 'Christian Religious Studies';
  }
  return subjectId
      .split('-')
      .map(
        (word) =>
            word.isEmpty
                ? word
                : '${word[0].toUpperCase()}${word.substring(1)}',
      )
      .join(' ');
}

StudyScore calculateScore(
  List<StudyQuestion> questions,
  Map<String, String?> answers,
) {
  var correct = 0;
  var incorrect = 0;
  var unanswered = 0;
  for (final question in questions) {
    final answer = answers[question.id];
    if (answer == null) {
      unanswered++;
    } else if (answer == question.correctOptionId) {
      correct++;
    } else {
      incorrect++;
    }
  }
  return StudyScore(
    correct: correct,
    incorrect: incorrect,
    unanswered: unanswered,
  );
}

Map<String, StudyScore> calculateTopicScores(
  List<StudyQuestion> questions,
  Map<String, String?> answers,
) {
  final byTopic = <String, List<StudyQuestion>>{};
  for (final question in questions) {
    byTopic.putIfAbsent(question.topic, () => []).add(question);
  }
  return {
    for (final entry in byTopic.entries)
      entry.key: calculateScore(entry.value, answers),
  };
}

Map<String, StudyScore> calculateSubjectScores(
  List<StudyQuestion> questions,
  Map<String, String?> answers,
) {
  final bySubject = <String, List<StudyQuestion>>{};
  for (final question in questions) {
    bySubject.putIfAbsent(question.subjectId, () => []).add(question);
  }
  return {
    for (final entry in bySubject.entries)
      entry.key: calculateScore(entry.value, answers),
  };
}
