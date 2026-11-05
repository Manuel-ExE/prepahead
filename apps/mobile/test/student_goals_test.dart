import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prepahead_mobile/data/database.dart';
import 'package:prepahead_mobile/data/study_repository.dart';
import 'package:prepahead_mobile/models/study_models.dart';
import 'package:prepahead_mobile/models/student_progress.dart';
import 'package:prepahead_mobile/features/student_goals_screen.dart';

void main() {
  testWidgets('goals form validates score and saves student preferences', (
    tester,
  ) async {
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    try {
      final repository = StudyRepository(database);
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder:
                (context) => Scaffold(
                  body: Center(
                    child: TextButton(
                      onPressed:
                          () => Navigator.of(context).push<void>(
                            MaterialPageRoute<void>(
                              builder:
                                  (_) => StudentGoalsScreen(
                                    repository: repository,
                                  ),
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
        find.byType(TextFormField).last,
        'University of Lagos',
      );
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
      expect(summary.weeklyXp, 35);
      expect(summary.bestStreakDays, 1);
      expect(summary.streakBonusXp, 0);
    } finally {
      await database.close();
    }
  });

  test(
    'weekly set bonus requires an answer updated during the same week',
    () async {
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      try {
        final repository = StudyRepository(database);
        const question = StudyQuestion(
          id: 'weekly-old-answer-q1',
          subjectId: 'mathematics',
          topic: 'Algebra',
          prompt: 'What is 5 + 5?',
          options: [
            QuestionOption(id: 'A', text: '10'),
            QuestionOption(id: 'B', text: '11'),
          ],
          correctOptionId: 'A',
          explanation: 'Five plus five is ten.',
          sourceLabel: 'Original demonstration content',
        );
        await repository.syncBundledQuestions([question]);
        final session = await repository.startSession(questionLimit: 1);
        await repository.saveAnswer(
          sessionId: session.id,
          questionId: question.id,
          optionId: 'A',
        );
        final now = DateTime.now();
        final weekStartMs =
            DateTime(now.year, now.month, now.day)
                .subtract(Duration(days: now.weekday - DateTime.monday))
                .millisecondsSinceEpoch;
        await (database.update(database.sessionAnswers)..where(
          (table) => table.sessionId.equals(session.id),
        )).write(SessionAnswersCompanion(updatedAtMs: Value(weekStartMs - 1)));
        await repository.completeSession(session.id);

        final progress = await repository.loadStudyProgress();
        expect(progress.completedSessions, 1);
        expect(progress.correctAnswers, 1);
        expect(progress.weeklyXp, 0);
      } finally {
        await database.close();
      }
    },
  );

  test(
    'streak milestone rewards remain unlocked after the active streak ends',
    () async {
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      try {
        await database
            .into(database.appSettings)
            .insert(
              AppSettingsCompanion.insert(key: 'best_streak_days', value: '7'),
            );
        final progress = await StudyRepository(database).loadStudyProgress();

        expect(progress.streakDays, 0);
        expect(progress.bestStreakDays, 7);
        expect(progress.streakBonusXp, 100);
        expect(progress.xp, 100);
        expect(
          progress.unlockedStreakRewards.map((reward) => reward.daysRequired),
          [3, 7],
        );
        expect(progress.nextStreakReward?.daysRequired, 14);
        expect(StreakReward.bonusXpForBestStreak(30), 550);
      } finally {
        await database.close();
      }
    },
  );

  test(
    'answer edits preserve earlier study activity dates for the streak',
    () async {
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      try {
        final repository = StudyRepository(database);
        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        final yesterday = today.subtract(const Duration(days: 1));
        String key(DateTime date) =>
            '${date.year.toString().padLeft(4, '0')}-'
            '${date.month.toString().padLeft(2, '0')}-'
            '${date.day.toString().padLeft(2, '0')}';
        await database
            .into(database.appSettings)
            .insert(
              AppSettingsCompanion.insert(
                key: 'study_activity_dates',
                value: jsonEncode([key(yesterday)]),
              ),
            );
        const question = StudyQuestion(
          id: 'streak-ledger-q1',
          subjectId: 'mathematics',
          topic: 'Algebra',
          prompt: 'What is 3 + 3?',
          options: [
            QuestionOption(id: 'A', text: '6'),
            QuestionOption(id: 'B', text: '7'),
          ],
          correctOptionId: 'A',
          explanation: 'Three plus three is six.',
          sourceLabel: 'Original demonstration content',
        );
        await repository.syncBundledQuestions([question]);
        final session = await repository.startSession(questionLimit: 1);
        await repository.saveAnswer(
          sessionId: session.id,
          questionId: question.id,
          optionId: 'B',
        );

        final progress = await repository.loadStudyProgress();
        expect(progress.streakDays, 2);
        expect(progress.bestStreakDays, 2);
      } finally {
        await database.close();
      }
    },
  );

  test(
    'leaderboard preferences save locally and mark pending opt-out deletion',
    () async {
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      try {
        final repository = StudyRepository(database);
        final alias = repository.createLeaderboardAlias();
        expect(alias, matches(RegExp(r'^Learner-[A-F0-9]{4}$')));

        await repository.saveLeaderboardPreferences(
          optedIn: true,
          displayName: alias,
        );
        var preferences = await repository.loadLeaderboardPreferences();
        expect(preferences.optedIn, isTrue);
        expect(preferences.displayName, alias);
        expect(preferences.optOutPending, isFalse);
        final publicEntryId = preferences.publicEntryId;
        expect(publicEntryId, matches(RegExp(r'^[0-9a-fA-F-]{36}$')));

        await repository.saveLeaderboardPreferences(
          optedIn: false,
          displayName: alias,
        );
        preferences = await repository.loadLeaderboardPreferences();
        expect(preferences.optedIn, isFalse);
        expect(preferences.optOutPending, isTrue);
        expect(preferences.publicEntryId, publicEntryId);
        await repository.clearLeaderboardOptOutPending();
        expect(
          (await repository.loadLeaderboardPreferences()).optOutPending,
          isFalse,
        );
      } finally {
        await database.close();
      }
    },
  );
}
