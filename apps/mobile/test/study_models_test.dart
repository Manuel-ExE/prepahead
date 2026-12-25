import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:prepahead_mobile/data/question_pack_validator.dart';
import 'package:prepahead_mobile/models/study_models.dart';

StudyQuestion sample(String id, String correct, {String topic = 'Algebra'}) =>
    StudyQuestion(
      id: id,
      subjectId: 'mathematics',
      topic: topic,
      prompt: 'Choose an answer',
      options: const [
        QuestionOption(id: 'A', text: 'One'),
        QuestionOption(id: 'B', text: 'Two'),
        QuestionOption(id: 'C', text: 'Three'),
        QuestionOption(id: 'D', text: 'Four'),
      ],
      correctOptionId: correct,
      explanation: 'A short explanation.',
      sourceLabel: 'Original PrepAhead demonstration content',
    );

void main() {
  group('academic review presentation gate', () {
    test('quarantined explanations are not exposed as verified text', () {
      final quarantined = sample('chemistry_3', 'A');
      final ordinary = sample('ordinary-question', 'A');

      expect(quarantined.hasPendingAcademicReview, isTrue);
      expect(quarantined.explanationForDisplay, isNull);
      expect(ordinary.hasPendingAcademicReview, isFalse);
      expect(ordinary.explanationForDisplay, ordinary.explanation);
    });

    test('active sessions with pending IDs cannot resume as scored exams', () {
      SessionSnapshot snapshot(String status, String questionId) =>
          SessionSnapshot(
            id: 'session',
            questions: [sample(questionId, 'A')],
            currentIndex: 0,
            answers: const {},
            status: status,
            startedAt: DateTime.utc(2026),
            mode: SessionMode.timedMock,
            deadlineAt: null,
          );

      expect(
        snapshot('in_progress', 'chemistry_3').requiresReviewBeforeScoredResume,
        isTrue,
      );
      expect(
        snapshot('completed', 'chemistry_3').requiresReviewBeforeScoredResume,
        isFalse,
      );
      expect(
        snapshot(
          'in_progress',
          'ordinary-question',
        ).requiresReviewBeforeScoredResume,
        isFalse,
      );
    });
  });

  group('calculateScore', () {
    test(
      'counts correct, incorrect, and unanswered without fabricating a score',
      () {
        final score = calculateScore(
          [sample('q1', 'A'), sample('q2', 'B'), sample('q3', 'C')],
          {'q1': 'A', 'q2': 'D'},
        );
        expect(score.correct, 1);
        expect(score.incorrect, 1);
        expect(score.unanswered, 1);
        expect(score.total, 3);
        expect(score.percentage, closeTo(100 / 3, 0.001));
      },
    );

    test('returns zero percent for an empty session', () {
      expect(calculateScore([], {}).percentage, 0);
    });
  });

  group('calculateTopicScores', () {
    test('groups scores by topic so weak topics stand out', () {
      final topics = calculateTopicScores(
        [
          sample('q1', 'A', topic: 'Algebra'),
          sample('q2', 'B', topic: 'Algebra'),
          sample('q3', 'A', topic: 'Indices'),
        ],
        {'q1': 'A', 'q2': 'D'},
      );
      expect(topics.keys, containsAll(['Algebra', 'Indices']));
      expect(topics['Algebra']!.correct, 1);
      expect(topics['Algebra']!.incorrect, 1);
      expect(topics['Indices']!.unanswered, 1);
      expect(topics['Indices']!.total, 1);
    });

    test('returns an empty breakdown for an empty session', () {
      expect(calculateTopicScores([], {}), isEmpty);
    });
  });

  group('parseQuestionPack', () {
    Map<String, dynamic> validQuestion(String id) => {
      'id': id,
      'exam': 'JAMB_UTME',
      'subjectId': 'mathematics',
      'topic': 'Algebra',
      'questionType': 'single_choice',
      'questionText': 'What is 1 + 1?',
      'options': [
        {'id': 'A', 'text': '1'},
        {'id': 'B', 'text': '2'},
        {'id': 'C', 'text': '3'},
        {'id': 'D', 'text': '4'},
      ],
      'correctOptionId': 'B',
      'explanation': 'Adding one and one gives two.',
      'source': 'Original PrepAhead demonstration content',
      'license': 'CC BY demonstration content',
      'schemaVersion': 1,
    };

    test('parses a valid four-option original demo question', () {
      final questions = parseQuestionPack(jsonEncode([validQuestion('q1')]));
      expect(questions.single.id, 'q1');
      expect(questions.single.options, hasLength(4));
      expect(
        questions.single.sourceLabel,
        'Original PrepAhead demonstration content '
        '(CC BY demonstration content)',
      );
    });

    test('trims validated text fields before storing them', () {
      final question =
          validQuestion('q1')
            ..['subjectId'] = '  mathematics  '
            ..['topic'] = '  Algebra  '
            ..['questionText'] = '  What is 1 + 1?  '
            ..['explanation'] = '  Adding one and one gives two.  ';

      final parsed = parseQuestionPack(jsonEncode([question])).single;

      expect(parsed.subjectId, 'mathematics');
      expect(parsed.topic, 'Algebra');
      expect(parsed.prompt, 'What is 1 + 1?');
      expect(parsed.explanation, 'Adding one and one gives two.');
    });

    test('rejects an answer key that is not one of the options', () {
      final question = validQuestion('q1')..['correctOptionId'] = 'E';
      expect(
        () => parseQuestionPack(jsonEncode([question])),
        throwsFormatException,
      );
    });

    test('rejects duplicate question identifiers', () {
      expect(
        () => parseQuestionPack(
          jsonEncode([validQuestion('q1'), validQuestion('q1')]),
        ),
        throwsFormatException,
      );
    });

    test('rejects packs with fewer than four options', () {
      final question = validQuestion('q1')..['options'] = [];
      expect(
        () => parseQuestionPack(jsonEncode([question])),
        throwsFormatException,
      );
    });

    test('rejects questions missing a license label', () {
      final question = validQuestion('q1')..remove('license');
      expect(
        () => parseQuestionPack(jsonEncode([question])),
        throwsFormatException,
      );
    });
  });
}
