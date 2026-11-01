import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prepahead_mobile/data/database.dart';
import 'package:prepahead_mobile/data/study_repository.dart';
import 'package:prepahead_mobile/models/study_models.dart';
import 'package:prepahead_mobile/models/student_progress.dart';
import 'package:prepahead_mobile/features/student_goals_screen.dart';

void main() {
  testWidgets('goals form validates score and saves student preferences',
      (tester) async {
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    try {
      final repository = StudyRepository(database);
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => Navigator.of(context).push<void>(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          StudentGoalsScreen(repository: repository),
                    ),
                  ),
                  child: const Text('Open goals'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open goals'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField).first, '450');
      await tester.ensureVisible(find.text('Save my goals'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save my goals'));
      await tester.pumpAndSettle();
      expect(find.text('Enter a score from 0 to 400'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField).first, '285');
      await tester.enterText(
          find.byType(TextFormField).last, 'University of Lagos');
      await tester.ensureVisible(find.text('Save my goals'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save my goals'));
      await tester.pumpAndSettle();

      final goals = await repository.loadStudentGoals();
      expect(goals.targetScore, 285);
      expect(goals.schoolChoice, 'University of Lagos');
    } finally {
      await database.close();
    }
  });

  test('student goals and topic checklists persist locally', () async {
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    try {
      final repository = StudyRepository(database);
      final examDate = DateTime(2027, 4, 17, 15, 30);
      await repository.saveStudentGoals(
        StudentGoals(
          examDate: examDate,
          targetScore: 285,
          schoolChoice: 'University of Lagos',
        ),
      );
      await repository.setTopicConfidence(
        subjectId: 'Mathematics',
        topic: 'Algebra',
        confidence: TopicConfidence.confident,
      );
      await repository.setTopicConfidence(
        subjectId: 'physics',
        topic: 'Waves',
        confidence: TopicConfidence.needsWork,
      );

      final goals = await repository.loadStudentGoals();
      expect(goals.examDate, DateTime(2027, 4, 17));
      expect(goals.targetScore, 285);
      expect(goals.schoolChoice, 'University of Lagos');
      expect(await repository.loadTopicConfidence(), {
        'mathematics|algebra': TopicConfidence.confident,
        'physics|waves': TopicConfidence.needsWork,
      });

      await repository.setTopicConfidence(
        subjectId: 'physics',
        topic: 'Waves',
        confidence: null,
      );
      expect(await repository.loadTopicConfidence(), {
        'mathematics|algebra': TopicConfidence.confident,
      });
      await repository.saveStudentGoals(const StudentGoals());
      final cleared = await repository.loadStudentGoals();
      expect(cleared.examDate, isNull);
      expect(cleared.targetScore, isNull);
      expect(cleared.schoolChoice, isNull);
    } finally {
      await database.close();
    }
  });

  test('study momentum awards XP for correct answers and milestones', () async {
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    try {
      final repository = StudyRepository(database);
      const question = StudyQuestion(
        id: 'momentum-q1',
        subjectId: 'mathematics',
        topic: 'Algebra',
        prompt: 'What is 2 + 2?',
        options: [
          QuestionOption(id: 'A', text: '3'),
          QuestionOption(id: 'B', text: '4'),
        ],
        correctOptionId: 'B',
        explanation: 'Two plus two is four.',
        sourceLabel: 'Original demonstration content',
      );
      await repository.syncBundledQuestions([question]);
      final session = await repository.startSession(questionLimit: 1);
      await repository.saveAnswer(
        sessionId: session.id,
        questionId: question.id,
        optionId: 'B',
      );
      await repository.completeSession(session.id);
      await repository.setTopicConfidence(
        subjectId: question.subjectId,
        topic: question.topic,
        confidence: TopicConfidence.confident,
      );

      final summary = await repository.loadStudyProgress();
      expect(summary.correctAnswers, 1);
      expect(summary.completedSessions, 1);
      expect(summary.xp, 50);
      expect(summary.streakDays, 1);
    } finally {
      await database.close();
    }
  });
}
