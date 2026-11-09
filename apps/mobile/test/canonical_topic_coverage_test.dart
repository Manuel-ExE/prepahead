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

  test('legacy labels and missing IDs never enter canonical mastery', () async {
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    try {
      final repository = StudyRepository(database);
      await repository.syncBundledQuestions([
        canonicalQuestion('verified-math', 'verified'),
        StudyQuestion(
          id: 'legacy-no-id',
          subjectId: 'mathematics',
          topic: 'Algebra',
          topicId: null,
          mappingStatus: 'legacy',
          prompt: 'Legacy',
          options: canonicalQuestion('template', 'legacy').options,
          correctOptionId: 'A',
          explanation: 'Because.',
          sourceLabel: 'Test source',
        ),
        StudyQuestion(
          id: 'verified-physics',
          subjectId: 'physics',
          topic: 'Legacy topic label',
          topicId: 'algebra',
          mappingStatus: 'verified',
          mappingConfidence: 1,
          prompt: 'Physics',
          options: canonicalQuestion('template-physics', 'legacy').options,
          correctOptionId: 'A',
          explanation: 'Because.',
          sourceLabel: 'Test source',
        ),
      ]);
      final session = await repository.startSession(questionLimit: 3);
      for (final question in session.questions) {
        await repository.saveAnswer(
          sessionId: session.id,
          questionId: question.id,
          optionId: 'A',
        );
      }
      await repository.completeSession(session.id);

      final stats = await repository.topicPerformance();
      expect(stats, hasLength(2));
      expect(stats.map((stat) => stat.subjectId).toSet(), {
        'mathematics',
        'physics',
      });
      expect(stats.map((stat) => stat.topic).toSet(), {'algebra'});
    } finally {
      await database.close();
    }
  });
}
