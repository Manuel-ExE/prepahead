import 'package:flutter_test/flutter_test.dart';
import 'package:prepahead_mobile/models/assessment_analytics.dart';
import 'package:prepahead_mobile/models/study_models.dart';

StudyQuestion _question(
  String id,
  String subject,
  String topic,
  String correct,
) =>
    StudyQuestion(
      id: id,
      subjectId: subject,
      topic: topic,
      prompt: 'Question $id',
      options: const [
        QuestionOption(id: 'A', text: 'One'),
        QuestionOption(id: 'B', text: 'Two'),
        QuestionOption(id: 'C', text: 'Three'),
        QuestionOption(id: 'D', text: 'Four'),
      ],
      correctOptionId: correct,
      explanation: 'Because.',
      sourceLabel: 'Original demonstration content',
    );

void main() {
  test('short and long study presets expose distinct Pomodoro rhythms', () {
    expect(PomodoroPreset.shortStudy.focusMinutes, 25);
    expect(PomodoroPreset.shortStudy.breakMinutes, 5);
    expect(PomodoroPreset.shortStudy.questionLimit, 10);
    expect(PomodoroPreset.longStudy.focusMinutes, 50);
    expect(PomodoroPreset.longStudy.breakMinutes, 10);
    expect(PomodoroPreset.longStudy.questionLimit, 20);
  });

  test('session analytics separates same-named topics across subjects', () {
    final questions = [
      _question('m1', 'mathematics', 'Algebra', 'A'),
      _question('m2', 'mathematics', 'Algebra', 'A'),
      _question('m3', 'mathematics', 'Algebra', 'A'),
      _question('m4', 'mathematics', 'Algebra', 'A'),
      _question('p1', 'physics', 'Algebra', 'B'),
      _question('p2', 'physics', 'Algebra', 'B'),
    ];

    final result = calculateAssessmentAnalytics(questions, {
      'm1': 'A',
      'm2': 'A',
      'm3': 'D',
      'm4': 'A',
      'p1': 'D',
    });

    expect(result.score.correct, 3);
    expect(result.score.incorrect, 2);
    expect(result.score.unanswered, 1);
    expect(result.topics, hasLength(2));

    final mathematics =
        result.topics.singleWhere((stat) => stat.subjectName == 'Mathematics');
    final physics =
        result.topics.singleWhere((stat) => stat.subjectName == 'Physics');
    expect(mathematics.accuracy, closeTo(0.75, 0.001));
    expect(mathematics.signal, SkillSignal.strength);
    expect(mathematics.isEarlySignal, isFalse);
    expect(physics.signal, SkillSignal.needsWork);
    expect(physics.isEarlySignal, isTrue);
    expect(result.strongestTopic, mathematics);
    expect(result.focusTopic, physics);
  });

  test('unanswered dimensions are not misreported as weak or strong', () {
    final result = calculateAssessmentAnalytics(
      [_question('q1', 'chemistry', 'Moles', 'A')],
      const {},
    );

    expect(result.topics.single.signal, SkillSignal.notMeasured);
    expect(result.strongestTopic, isNull);
    expect(result.focusTopic, isNull);
  });
}
