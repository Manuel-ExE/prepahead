import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prepahead_mobile/data/database.dart';
import 'package:prepahead_mobile/data/study_repository.dart';
import 'package:prepahead_mobile/models/study_models.dart';

StudyQuestion _question({
  required String id,
  required String prompt,
  String topic = 'Algebra',
  String correct = 'B',
}) => StudyQuestion(
  id: id,
  subjectId: 'mathematics',
  topic: topic,
  prompt: prompt,
  options: const [
    QuestionOption(id: 'A', text: 'One'),
    QuestionOption(id: 'B', text: 'Two'),
    QuestionOption(id: 'C', text: 'Three'),
    QuestionOption(id: 'D', text: 'Four'),
  ],
  correctOptionId: correct,
  explanation: 'A short explanation.',
  sourceLabel: 'Original demonstration content',
);

void main() {
  test(
    'bundle sync adds new IDs without rewriting saved question history',
    () async {
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      try {
        final repository = StudyRepository(database);
        final original = _question(id: 'stable-q1', prompt: 'Original prompt');
        final revised = _question(
          id: 'stable-q1',
          prompt: 'Revised prompt',
          correct: 'A',
        );
        final added = _question(
          id: 'new-q2',
          prompt: 'New prompt',
          topic: 'Geometry',
        );

        await repository.syncBundledQuestions([original]);
        final session = await repository.startSession(questionLimit: 1);
        await repository.saveAnswer(
          sessionId: session.id,
          questionId: original.id,
          optionId: 'B',
        );
        await repository.syncBundledQuestions([revised, added]);

        expect(await repository.questionCount(), 2);
        final recovered = await repository.loadSession(session.id);
        expect(recovered!.questions.single.prompt, 'Original prompt');
        expect(recovered.questions.single.correctOptionId, 'B');
        expect(recovered.answers[original.id], 'B');
      } finally {
        await database.close();
      }
    },
  );

  test('a second session is rejected until the first is completed', () async {
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    try {
      final repository = StudyRepository(database);
      await repository.syncBundledQuestions([
        _question(id: 'q1', prompt: 'Question one'),
      ]);
      final first = await repository.startSession(questionLimit: 1);

      await expectLater(
        repository.startSession(questionLimit: 1),
        throwsA(isA<StateError>()),
      );
      expect(
        (await repository.findActiveSessions()).map((session) => session.id),
        [first.id],
      );

      await repository.completeSession(first.id);
      final next = await repository.startSession(questionLimit: 1);
      expect(next.id, isNot(first.id));
    } finally {
      await database.close();
    }
  });

  test(
    'non-positive question limits do not create blocking sessions',
    () async {
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      try {
        final repository = StudyRepository(database);
        await repository.syncBundledQuestions([
          _question(id: 'q1', prompt: 'Question one'),
        ]);

        for (final limit in [0, -1]) {
          await expectLater(
            repository.startSession(questionLimit: limit),
            throwsArgumentError,
          );
        }
        await expectLater(
          repository.startSession(
            topicsBySubject: const <String, Set<String>>{},
          ),
          throwsArgumentError,
        );
        expect(await repository.findActiveSessions(), isEmpty);
        expect(await repository.startSession(questionLimit: 1), isNotNull);
      } finally {
        await database.close();
      }
    },
  );

  test(
    'answers must belong to the session and use a valid option ID',
    () async {
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      try {
        final repository = StudyRepository(database);
        await repository.syncBundledQuestions([
          _question(id: 'algebra-q', prompt: 'Algebra question'),
          _question(
            id: 'geometry-q',
            prompt: 'Geometry question',
            topic: 'Geometry',
          ),
        ]);
        final session = await repository.startSession(
          questionLimit: 1,
          topicsBySubject: const {
            'mathematics': {'Algebra'},
          },
        );
        expect(session.questions.single.id, 'algebra-q');

        await expectLater(
          repository.saveAnswer(
            sessionId: session.id,
            questionId: 'geometry-q',
            optionId: 'A',
          ),
          throwsA(isA<StateError>()),
        );
        await expectLater(
          repository.saveAnswer(
            sessionId: session.id,
            questionId: 'algebra-q',
            optionId: 'not-an-option',
          ),
          throwsArgumentError,
        );
        expect(await database.select(database.sessionAnswers).get(), isEmpty);
      } finally {
        await database.close();
      }
    },
  );

  test('all legacy active sessions remain discoverable for recovery', () async {
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    try {
      final repository = StudyRepository(database);
      final question = _question(id: 'legacy-q1', prompt: 'Question');
      await repository.syncBundledQuestions([question]);
      final now = DateTime.now().millisecondsSinceEpoch;

      for (final entry in [
        ('older-session', now - 100),
        ('newer-session', now),
      ]) {
        await database
            .into(database.studySessions)
            .insert(
              StudySessionsCompanion.insert(
                id: entry.$1,
                startedAtMs: entry.$2,
                updatedAtMs: entry.$2,
              ),
            );
        await database
            .into(database.sessionQuestions)
            .insert(
              SessionQuestionsCompanion.insert(
                sessionId: entry.$1,
                questionId: question.id,
                position: 0,
              ),
            );
      }

      final active = await repository.findActiveSessions();
      expect(active.map((session) => session.id).toList(), [
        'newer-session',
        'older-session',
      ]);
      expect(active.every((session) => session.questions.length == 1), isTrue);
    } finally {
      await database.close();
    }
  });
}
