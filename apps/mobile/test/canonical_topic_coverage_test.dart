import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prepahead_mobile/data/database.dart';
import 'package:prepahead_mobile/data/study_repository.dart';
import 'package:prepahead_mobile/data/syllabus.dart';
import 'package:prepahead_mobile/models/study_models.dart';

StudyQuestion canonicalQuestion(String id, String status) => StudyQuestion(
  id: id,
  subjectId: 'mathematics',
  topic: 'Legacy topic label',
  topicId: 'algebra',
  mappingStatus: status,
  mappingConfidence: status == 'verified' ? 1 : .65,
  prompt: id,
  options: const [
    QuestionOption(id: 'A', text: 'One'),
    QuestionOption(id: 'B', text: 'Two'),
    QuestionOption(id: 'C', text: 'Three'),
    QuestionOption(id: 'D', text: 'Four'),
  ],
  correctOptionId: 'A',
  explanation: 'Because.',
  sourceLabel: 'Test source',
);

void main() {
  test(
    'coverage separates canonical availability from verified mastery',
    () async {
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      try {
        final repository = StudyRepository(database);
        await repository.syncBundledQuestions([
          canonicalQuestion('verified', 'verified'),
          canonicalQuestion('suggested', 'suggested'),
          canonicalQuestion('ambiguous', 'ambiguous'),
          canonicalQuestion('unmapped', 'unmapped'),
        ]);
        final session = await repository.startSession(questionLimit: 4);
        await repository.saveAnswer(
          sessionId: session.id,
          questionId: 'verified',
          optionId: 'A',
        );
        await repository.saveAnswer(
          sessionId: session.id,
          questionId: 'suggested',
          optionId: 'A',
        );
        await repository.completeSession(session.id);

        final coverage = await repository.syllabusCoverage([
          const SyllabusSubject(
            id: 'mathematics',
            name: 'Mathematics',
            topics: [SyllabusTopic(id: 'algebra', name: 'Algebra')],
          ),
        ]);
        final entry = coverage.single;
        expect(entry.topicId, 'algebra');
        expect(entry.available, 1);
        expect(entry.suggested, 1);
        expect(entry.ambiguous, 1);
        expect(entry.unmapped, 1);
        expect(entry.attempted, 1);
        expect(entry.correct, 1);
      } finally {
        await database.close();
      }
    },
  );
}
