import 'package:flutter_test/flutter_test.dart';
import 'package:prepahead_mobile/data/syllabus.dart';

void main() {
  const sample = '''
{
  "schemaVersion": 1,
  "exam": "JAMB_UTME",
  "reviewedAt": "2026-10-31",
  "subjects": [
    {
      "id": "mathematics",
      "name": "Mathematics",
      "topics": [
        { "id": "indices", "name": "Indices" },
        { "id": "sets", "name": "Sets" }
      ]
    }
  ]
}
''';

  test('parses subjects and topics from registry JSON', () {
    final syllabus = parseSyllabus(sample);
    expect(syllabus.schemaVersion, 1);
    expect(syllabus.reviewedAt, '2026-10-31');
    expect(syllabus.subjects, hasLength(1));
    final subject = syllabus.subjects.single;
    expect(subject.id, 'mathematics');
    expect(subject.name, 'Mathematics');
    expect(
      subject.topics.map((topic) => topic.name).toList(),
      containsAll(<String>['Indices', 'Sets']),
    );
  });

  test('rejects malformed syllabus JSON', () {
    expect(() => parseSyllabus('not json'), throwsA(isA<FormatException>()));
    expect(
      () => parseSyllabus('{"other": 1}'),
      throwsA(isA<FormatException>()),
    );
    expect(
      () => parseSyllabus('{"subjects": [{"id": "x"}]}'),
      throwsA(isA<FormatException>()),
    );
  });

  test('coverage getters reflect practice state', () {
    const untouched = TopicCoverage(
      subjectId: 'mathematics',
      subjectName: 'Mathematics',
      topic: 'Indices',
      available: 0,
      attempted: 0,
      correct: 0,
    );
    expect(untouched.hasQuestions, isFalse);
    expect(untouched.practisedRatio, 0);

    const practised = TopicCoverage(
      subjectId: 'mathematics',
      subjectName: 'Mathematics',
      topic: 'Sets',
      available: 4,
      attempted: 4,
      correct: 3,
    );
    expect(practised.hasQuestions, isTrue);
    expect(practised.isAttempted, isTrue);
    expect(practised.practisedRatio, 1);
    expect(practised.accuracy, 75);
  });

  test('untouchedTopics selects available but never attempted topics', () {
    const coverage = [
      TopicCoverage(
        subjectId: 'mathematics',
        subjectName: 'Mathematics',
        topic: 'Indices',
        available: 3,
        attempted: 0,
        correct: 0,
      ),
      TopicCoverage(
        subjectId: 'mathematics',
        subjectName: 'Mathematics',
        topic: 'Sets',
        available: 4,
        attempted: 2,
        correct: 1,
      ),
      TopicCoverage(
        subjectId: 'physics',
        subjectName: 'Physics',
        topic: 'Heat',
        available: 0,
        attempted: 0,
        correct: 0,
      ),
    ];
    final untouched = untouchedTopics(coverage);
    expect(untouched, hasLength(1));
    expect(untouched.single.topic, 'Indices');
    expect(untouched.single.subjectId, 'mathematics');
  });
}
