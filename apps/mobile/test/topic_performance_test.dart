import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prepahead_mobile/data/database.dart';
import 'package:prepahead_mobile/data/study_repository.dart';
import 'package:prepahead_mobile/models/study_models.dart';

StudyQuestion question(
  String id,
  String topic,
  String correct, {
  String subjectId = 'mathematics',
  String mappingStatus = 'verified',
}) => StudyQuestion(
  id: id,
  subjectId: subjectId,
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
  sourceLabel: 'Original PrepAhead demonstration content',
  topicId: '$subjectId.${topic.toLowerCase()}',
  mappingStatus: mappingStatus,
  mappingConfidence: mappingStatus == 'verified' ? 1 : .65,
);

void main() {
  test(
    'topic performance ranks weak topics first and can target them',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'prepahead-topic-test-',
      );
      final file = File('${directory.path}/study.sqlite');
      final database = AppDatabase.forTesting(NativeDatabase(file));
      final repository = StudyRepository(database);

      await repository.syncBundledQuestions([
        for (var i = 0; i < 4; i++) question('a$i', 'Algebra', 'B'),
        for (var i = 0; i < 4; i++) question('i$i', 'Indices', 'A'),
      ]);

      // Before any practice there is nothing to report.
      expect(await repository.topicPerformance(), isEmpty);

      final session = await repository.startSession(questionLimit: 8);
      await repository.saveAnswer(
        sessionId: session.id,
        questionId: 'a0',
        optionId: 'C',
      ); // wrong
      await repository.saveAnswer(
        sessionId: session.id,
        questionId: 'a1',
        optionId: 'C',
      ); // wrong
      await repository.saveAnswer(
        sessionId: session.id,
        questionId: 'i0',
        optionId: 'A',
      ); // correct
      await repository.saveAnswer(
        sessionId: session.id,
        questionId: 'i1',
        optionId: 'A',
      ); // correct
      await repository.completeSession(session.id);

      final performance = await repository.topicPerformance();
      expect(performance, hasLength(2));
      expect(performance.first.topic, 'mathematics.algebra');
      expect(performance.first.isWeak, isTrue);
      expect(performance.last.topic, 'mathematics.indices');
      expect(performance.last.isWeak, isFalse);

      // A session filtered to weak topics only draws from those topics.
      final weakTopicsBySubject = <String, Set<String>>{};
      for (final stat in performance.where((stat) => stat.isWeak)) {
        weakTopicsBySubject
            .putIfAbsent(stat.subjectId, () => <String>{})
            .add(stat.topic);
      }
      final targeted = await repository.startSession(
        questionLimit: 4,
        topicsBySubject: weakTopicsBySubject,
      );
      expect(targeted.questions, isNotEmpty);
      expect(
        targeted.questions.every((item) => item.topic == 'Algebra'),
        isTrue,
      );

      await database.close();
      await directory.delete(recursive: true);
    },
  );

  test(
    'same-named topics stay separate in stats and targeted practice',
    () async {
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      try {
        final repository = StudyRepository(database);
        await repository.syncBundledQuestions([
          question('math-algebra', 'Algebra', 'B'),
          question('physics-algebra', 'Algebra', 'B', subjectId: 'physics'),
        ]);
        final session = await repository.startSession(questionLimit: 2);
        await repository.saveAnswer(
          sessionId: session.id,
          questionId: 'math-algebra',
          optionId: 'B',
        );
        await repository.saveAnswer(
          sessionId: session.id,
          questionId: 'physics-algebra',
          optionId: 'A',
        );
        await repository.completeSession(session.id);

        final stats = await repository.topicPerformance();
        expect(stats, hasLength(2));
        expect(stats.map((stat) => stat.subjectId).toSet(), {
          'mathematics',
          'physics',
        });
        expect(stats.map((stat) => stat.attempted), everyElement(1));

        final targeted = await repository.startSession(
          questionLimit: 10,
          topicsBySubject: const {
            'mathematics': {'Algebra'},
          },
        );
        expect(targeted.questions, hasLength(1));
        expect(targeted.questions.single.subjectId, 'mathematics');
      } finally {
        await database.close();
      }
    },
  );

  test(
    'legacy and suggested mappings do not count as verified mastery',
    () async {
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      try {
        final repository = StudyRepository(database);
        await repository.syncBundledQuestions([
          question('verified', 'Algebra', 'A'),
          question('suggested', 'Algebra', 'A', mappingStatus: 'suggested'),
          question('legacy', 'Legacy topic', 'A', mappingStatus: 'legacy'),
        ]);
        final session = await repository.startSession(questionLimit: 3);
        for (final id in ['verified', 'suggested', 'legacy']) {
          await repository.saveAnswer(
            sessionId: session.id,
            questionId: id,
            optionId: 'A',
          );
        }
        await repository.completeSession(session.id);

        final stats = await repository.topicPerformance();
        expect(stats, hasLength(1));
        expect(stats.single.topic, 'mathematics.algebra');
        expect(stats.single.attempted, 1);
      } finally {
        await database.close();
      }
    },
  );
}
