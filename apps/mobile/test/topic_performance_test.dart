import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prepahead_mobile/data/database.dart';
import 'package:prepahead_mobile/data/study_repository.dart';
import 'package:prepahead_mobile/models/study_models.dart';

StudyQuestion question(String id, String topic, String correct) =>
    StudyQuestion(
      id: id,
      subjectId: 'mathematics',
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
      expect(performance.first.topic, 'Algebra');
      expect(performance.first.isWeak, isTrue);
      expect(performance.last.topic, 'Indices');
      expect(performance.last.isWeak, isFalse);

      // A session filtered to weak topics only draws from those topics.
      final weakTopics = {
        for (final stat in performance.where((stat) => stat.isWeak)) stat.topic,
      };
      final targeted = await repository.startSession(
        questionLimit: 4,
        topics: weakTopics,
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
}
