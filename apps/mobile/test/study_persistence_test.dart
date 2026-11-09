import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prepahead_mobile/data/database.dart';
import 'package:prepahead_mobile/data/study_repository.dart';
import 'package:prepahead_mobile/models/study_models.dart';
import 'package:prepahead_mobile/models/student_progress.dart';

void main() {
  test(
    'answers, position, and welcome completion survive reopening SQLite',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'prepahead-db-test-',
      );
      final file = File('${directory.path}/study.sqlite');
      final questions = List.generate(
        4,
        (index) => StudyQuestion(
          id: 'q$index',
          subjectId:
              const [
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
      await repository.syncBundledQuestions(questions);
      final subjects = await repository.availableSubjects();
      expect(subjects, hasLength(4));
      expect(
        subjects.firstWhere((subject) => subject.id == 'use-of-english').name,
        'Use of English',
      );
      final physicsSession = await repository.startSession(
        subjectId: 'physics',
      );
      expect(physicsSession.questions, hasLength(1));
      expect(physicsSession.questions.single.subjectId, 'physics');
      await repository.completeSession(physicsSession.id);
      final session = await repository.startSession(questionLimit: 4);
      await repository.saveAnswer(
        sessionId: session.id,
        questionId: 'q0',
        optionId: 'B',
      );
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
    },
  );

  test('timed exam mode and deadline survive reopening SQLite', () async {
    final directory = await Directory.systemTemp.createTemp(
      'prepahead-timed-test-',
    );
    final file = File('${directory.path}/timed-study.sqlite');
    var database = AppDatabase.forTesting(NativeDatabase(file));
    try {
      var repository = StudyRepository(database);
      const question = StudyQuestion(
        id: 'timed-q1',
        subjectId: 'mathematics',
        topic: 'Algebra',
        prompt: 'What is 1 + 1?',
        options: [
          QuestionOption(id: 'A', text: '1'),
          QuestionOption(id: 'B', text: '2'),
          QuestionOption(id: 'C', text: '3'),
          QuestionOption(id: 'D', text: '4'),
        ],
        correctOptionId: 'B',
        explanation: 'Adding one and one gives two.',
        sourceLabel: 'Original demonstration content',
      );
      await repository.syncBundledQuestions([question]);
      final session = await repository.startSession(
        questionLimit: 1,
        mode: SessionMode.timedMock,
        timeLimit: const Duration(minutes: 10),
      );
      final deadlineAt = session.deadlineAt;
      expect(session.mode, SessionMode.timedMock);
      expect(deadlineAt, isNotNull);
      await repository.saveAnswer(
        sessionId: session.id,
        questionId: question.id,
        optionId: 'B',
      );
      await repository.updateCurrentIndex(sessionId: session.id, index: 0);
      await database.close();

      database = AppDatabase.forTesting(NativeDatabase(file));
      repository = StudyRepository(database);
      final recovered = await repository.loadSession(session.id);

      expect(recovered, isNotNull);
      expect(recovered!.mode, SessionMode.timedMock);
      expect(recovered.deadlineAt, deadlineAt);
      expect(recovered.answers[question.id], 'B');
      expect((await repository.findActiveSession())?.id, session.id);
    } finally {
      await database.close();
      await directory.delete(recursive: true);
    }
  });

  test('timed exams reject answer and position changes after expiry', () async {
    final directory = await Directory.systemTemp.createTemp(
      'prepahead-expired-test-',
    );
    final file = File('${directory.path}/expired-study.sqlite');
    final database = AppDatabase.forTesting(NativeDatabase(file));
    try {
      final repository = StudyRepository(database);
      const question = StudyQuestion(
        id: 'expired-q1',
        subjectId: 'mathematics',
        topic: 'Algebra',
        prompt: 'What is 1 + 1?',
        options: [
          QuestionOption(id: 'A', text: '1'),
          QuestionOption(id: 'B', text: '2'),
          QuestionOption(id: 'C', text: '3'),
          QuestionOption(id: 'D', text: '4'),
        ],
        correctOptionId: 'B',
        explanation: 'Adding one and one gives two.',
        sourceLabel: 'Original demonstration content',
      );
      await repository.syncBundledQuestions([question]);
      final session = await repository.startSession(
        questionLimit: 1,
        mode: SessionMode.timedMock,
        timeLimit: const Duration(minutes: 10),
      );
      await database.customStatement(
        'UPDATE study_sessions SET deadline_at_ms = ? WHERE id = ?',
        [DateTime.now().millisecondsSinceEpoch - 1, session.id],
      );

      await expectLater(
        repository.saveAnswer(
          sessionId: session.id,
          questionId: question.id,
          optionId: 'B',
        ),
        throwsA(isA<StateError>()),
      );
      await expectLater(
        repository.updateCurrentIndex(sessionId: session.id, index: 0),
        throwsA(isA<StateError>()),
      );
    } finally {
      await database.close();
      await directory.delete(recursive: true);
    }
  });

  test(
    'Pomodoro phase and focus-block count survive SQLite reopening',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'prepahead-pomodoro-test-',
      );
      final file = File('${directory.path}/pomodoro.sqlite');
      var database = AppDatabase.forTesting(NativeDatabase(file));
      try {
        var repository = StudyRepository(database);
        const question = StudyQuestion(
          id: 'pomodoro-q1',
          subjectId: 'mathematics',
          topic: 'Algebra',
          prompt: 'What is 1 + 1?',
          options: [
            QuestionOption(id: 'A', text: '1'),
            QuestionOption(id: 'B', text: '2'),
            QuestionOption(id: 'C', text: '3'),
            QuestionOption(id: 'D', text: '4'),
          ],
          correctOptionId: 'B',
          explanation: 'Adding one and one gives two.',
          sourceLabel: 'Original demonstration content',
        );
        await repository.syncBundledQuestions([question]);
        final session = await repository.startSession(
          questionLimit: 1,
          pomodoroPreset: PomodoroPreset.shortStudy,
        );

        expect(session.hasPomodoro, isTrue);
        expect(session.pomodoroPhase, PomodoroPhase.focus);
        expect(session.pomodoroFocusSeconds, 25 * 60);
        expect(session.pomodoroBreakSeconds, 5 * 60);
        expect(session.pomodoroCyclesCompleted, 0);
        expect(
          session.deadlineAt!.difference(session.startedAt),
          const Duration(minutes: 25),
        );
        await expectLater(
          repository.advancePomodoroPhase(sessionId: session.id),
          throwsA(isA<StateError>()),
        );

        await database.customStatement(
          'UPDATE study_sessions SET deadline_at_ms = ? WHERE id = ?',
          [DateTime.now().millisecondsSinceEpoch - 1, session.id],
        );
        await repository.advancePomodoroPhase(sessionId: session.id);
        await database.close();

        database = AppDatabase.forTesting(NativeDatabase(file));
        repository = StudyRepository(database);
        final recoveredBreak = (await repository.loadSession(session.id))!;
        expect(recoveredBreak.pomodoroPhase, PomodoroPhase.breakTime);
        expect(recoveredBreak.pomodoroCyclesCompleted, 1);
        expect(recoveredBreak.pomodoroBreakSeconds, 5 * 60);

        await repository.advancePomodoroPhase(
          sessionId: session.id,
          skipBreak: true,
        );
        final resumedFocus = (await repository.loadSession(session.id))!;
        expect(resumedFocus.pomodoroPhase, PomodoroPhase.focus);
        expect(resumedFocus.pomodoroCyclesCompleted, 1);
        expect(resumedFocus.pomodoroFocusSeconds, 25 * 60);
      } finally {
        await database.close();
        await directory.delete(recursive: true);
      }
    },
  );

  test(
    'unchanged bundled question pack skips import and repairs missing rows',
    () async {
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      try {
        final repository = StudyRepository(database);
        const question = StudyQuestion(
          id: 'startup-q1',
          subjectId: 'mathematics',
          topic: 'Algebra',
          prompt: 'What is 1 + 1?',
          options: [
            QuestionOption(id: 'A', text: '1'),
            QuestionOption(id: 'B', text: '2'),
            QuestionOption(id: 'C', text: '3'),
            QuestionOption(id: 'D', text: '4'),
          ],
          correctOptionId: 'B',
          explanation: 'Adding one and one gives two.',
          sourceLabel: 'Original demonstration content',
        );

        await repository.syncBundledQuestionsIfChanged(
          packSource: 'starter-pack-v1',
          questions: [question],
        );
        expect(await repository.questionCount(), 1);
        final firstFingerprint =
            await (database.select(database.appSettings)..where(
              (table) => table.key.equals('bundled_questions_fingerprint'),
            )).getSingle();

        await repository.syncBundledQuestionsIfChanged(
          packSource: 'starter-pack-v1',
          questions: [question],
        );
        expect(await repository.questionCount(), 1);

        await database.delete(database.questions).go();
        await repository.syncBundledQuestionsIfChanged(
          packSource: 'starter-pack-v1',
          questions: [question],
        );
        expect(await repository.questionCount(), 1);

        await repository.syncBundledQuestionsIfChanged(
          packSource: 'starter-pack-v2',
          questions: [question],
          packVersion: 'v2',
        );
        final latestFingerprint =
            await (database.select(database.appSettings)..where(
              (table) => table.key.equals('bundled_questions_fingerprint'),
            )).getSingle();
        expect(latestFingerprint.value, isNot(firstFingerprint.value));

        await database
            .into(database.questions)
            .insert(
              QuestionsCompanion.insert(
                id: 'stale-question',
                subjectId: 'mathematics',
                topic: 'Legacy topic',
                prompt: 'Stale question',
                optionsJson: '[]',
                correctOptionId: 'A',
                explanation: 'Stale explanation',
                sourceLabel: 'Legacy content',
              ),
            );
        await (database.delete(database.questions)
          ..where((table) => table.id.equals(question.id))).go();
        await repository.syncBundledQuestionsIfChanged(
          packSource: 'starter-pack-v2',
          questions: [question],
        );
        final restoredQuestion =
            await (database.select(database.questions)..where(
              (table) => table.id.equals(question.id),
            )).getSingleOrNull();
        expect(restoredQuestion, isNotNull);
        await (database.delete(database.questions)
          ..where((table) => table.id.equals(question.id))).go();
        expect(await repository.questionCount(), 1);
        expect(
          await repository.isBundledPackVersionSynced(
            packVersion: 'v2',
            minimumQuestionCount: 1,
          ),
          isFalse,
        );
      } finally {
        await database.close();
      }
    },
  );

  test(
    'account switching clears user data but preserves slots and offline cache',
    () async {
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      try {
        final repository = StudyRepository(database);
        await repository.saveStudentProfile(
          const StudentProfile(name: 'Account One', school: 'School One'),
        );
        expect(
          await repository.rememberAccount(
            uid: 'uid-one',
            provider: 'Google',
            email: 'one@example.com',
          ),
          isTrue,
        );
        expect(
          await repository.rememberAccount(
            uid: 'uid-two',
            provider: 'Email and password',
            email: 'two@example.com',
          ),
          isTrue,
        );
        expect(
          await repository.rememberAccount(
            uid: 'uid-three',
            provider: 'Google',
          ),
          isFalse,
        );
        await repository.cacheLeaderboardEntries(
          weekStart: '2026-10-26',
          entries: const [
            {
              'displayName': 'Learner 1',
              'weekStart': '2026-10-26',
              'weeklyXp': 80,
              'currentStreak': 3,
            },
          ],
        );
        final cloudSnapshot = await repository.exportCloudData();

        await repository.clearLocalUserData();

        final clearedProfile = await repository.loadStudentProfile();
        expect(clearedProfile.name, isNull);
        expect(clearedProfile.school, isNull);
        expect(
          (await repository.loadSavedAccounts()).map(
            (account) => account['uid'],
          ),
          containsAll(<String>['uid-one', 'uid-two']),
        );
        expect(
          await repository.loadCachedLeaderboardEntries('2026-10-26'),
          isNotNull,
        );

        await repository.importCloudData(cloudSnapshot);
        final restoredProfile = await repository.loadStudentProfile();
        expect(restoredProfile.name, 'Account One');
        expect(restoredProfile.school, 'School One');
      } finally {
        await database.close();
      }
    },
  );
}
