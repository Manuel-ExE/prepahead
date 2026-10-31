import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prepahead_mobile/data/database.dart';
import 'package:prepahead_mobile/data/study_repository.dart';
import 'package:prepahead_mobile/models/study_models.dart';

void main() {
  test('answers, position, and welcome completion survive reopening SQLite',
      () async {
    final directory =
        await Directory.systemTemp.createTemp('prepahead-db-test-');
    final file = File('${directory.path}/study.sqlite');
    final questions = List.generate(
      4,
      (index) => StudyQuestion(
        id: 'q$index',
        subjectId: const [
          'mathematics',
          'physics',
          'chemistry',
          'use-of-english',
        ][index],
        topic: 'Algebra',
        prompt: 'Question $index',
        options: const [
          QuestionOption(id: 'A', text: 'One'),
          QuestionOption(id: 'B', text: 'Two'),
          QuestionOption(id: 'C', text: 'Three'),
          QuestionOption(id: 'D', text: 'Four'),
        ],
        correctOptionId: 'B',
        explanation: 'Explanation $index',
        sourceLabel: 'Original demonstration content',
      ),
    );

    var database = AppDatabase.forTesting(NativeDatabase(file));
    var repository = StudyRepository(database);
    expect(await repository.hasCompletedWelcome(), isFalse);
    await repository.seedQuestionsIfEmpty(questions);
    final subjects = await repository.availableSubjects();
    expect(subjects, hasLength(4));
    expect(
        subjects.firstWhere((subject) => subject.id == 'use-of-english').name,
        'Use of English');
    final physicsSession = await repository.startSession(subjectId: 'physics');
    expect(physicsSession.questions, hasLength(1));
    expect(physicsSession.questions.single.subjectId, 'physics');
    final session = await repository.startSession(questionLimit: 4);
    await repository.saveAnswer(
        sessionId: session.id, questionId: 'q0', optionId: 'B');
    await repository.updateCurrentIndex(sessionId: session.id, index: 2);
    await repository.completeWelcome();
    await database.close();

    database = AppDatabase.forTesting(NativeDatabase(file));
    repository = StudyRepository(database);
    final recovered = await repository.loadSession(session.id);

    expect(recovered, isNotNull);
    expect(recovered!.currentIndex, 2);
    expect(recovered.answers['q0'], 'B');
    expect(recovered.questions, hasLength(4));
    expect(await repository.hasCompletedWelcome(), isTrue);
    await database.close();
    await directory.delete(recursive: true);
  });
}
