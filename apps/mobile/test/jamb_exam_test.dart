import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prepahead_mobile/data/academic_quarantine.dart';
import 'package:prepahead_mobile/data/database.dart';
import 'package:prepahead_mobile/data/study_repository.dart';
import 'package:prepahead_mobile/features/full_utme_setup_screen.dart';
import 'package:prepahead_mobile/features/mock_exam_screen.dart';
import 'package:prepahead_mobile/features/mock_results_screen.dart';
import 'package:prepahead_mobile/features/mock_setup_screen.dart';
import 'package:prepahead_mobile/models/study_models.dart';
import 'package:prepahead_mobile/widgets/question_renderer.dart';

StudyQuestion _question(String id, String subjectId) => StudyQuestion(
  id: id,
  subjectId: subjectId,
  topic: 'Core',
  prompt: 'What is 1 + 1?',
  options: const [
    QuestionOption(id: 'A', text: '1'),
    QuestionOption(id: 'B', text: '2'),
  ],
  correctOptionId: 'B',
  explanation: 'One plus one is two.',
  sourceLabel: 'Original demonstration content',
);

Future<void> _pumpUntil(WidgetTester tester, Finder finder) async {
  for (var attempt = 0; attempt < 40 && finder.evaluate().isEmpty; attempt++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(finder, findsOneWidget);
}

Future<StudyRepository> _repositoryWithQuestions() async {
  final database = AppDatabase.forTesting(NativeDatabase.memory());
  final repository = StudyRepository(database);
  await repository.syncBundledQuestions([
    for (var i = 0; i < 3; i++) _question('eng-$i', 'use-of-english'),
    for (var i = 0; i < 2; i++) _question('math-$i', 'mathematics'),
  ]);
  return repository;
}

void main() {
  test('full JAMB quotas draw grouped questions per subject', () async {
    final repository = await _repositoryWithQuestions();
    final session = await repository.startSession(
      subjectQuotas: const {'use-of-english': 2, 'mathematics': 1},
      mode: SessionMode.timedMock,
      timeLimit: const Duration(minutes: 120),
    );

    expect(session.questions, hasLength(3));
    expect(
      session.questions.take(2).map((question) => question.subjectId),
      everyElement('use-of-english'),
    );
    expect(session.questions.last.subjectId, 'mathematics');
    expect(session.mode, SessionMode.timedMock);
    expect(
      session.deadlineAt!.difference(session.startedAt),
      const Duration(minutes: 120),
    );
  });

  test('subject quotas reject when fewer questions are available', () async {
    final repository = await _repositoryWithQuestions();
    await expectLater(
      repository.startSession(
        subjectQuotas: const {'mathematics': 10},
        mode: SessionMode.timedMock,
        timeLimit: const Duration(minutes: 10),
      ),
      throwsA(isA<StateError>()),
    );
  });

  test('subject quotas reject invalid combinations', () async {
    final repository = await _repositoryWithQuestions();

    expect(
      () => repository.startSession(
        subjectQuotas: const {},
        mode: SessionMode.timedMock,
        timeLimit: const Duration(minutes: 10),
      ),
      throwsArgumentError,
    );
    expect(
      () => repository.startSession(
        subjectQuotas: const {'mathematics': 0},
        mode: SessionMode.timedMock,
        timeLimit: const Duration(minutes: 10),
      ),
      throwsArgumentError,
    );
    expect(
      () => repository.startSession(
        subjectQuotas: const {'mathematics': 1},
        questionLimit: 5,
        mode: SessionMode.timedMock,
        timeLimit: const Duration(minutes: 10),
      ),
      throwsArgumentError,
    );
  });

  test('subject quotas fail clearly for subjects without questions', () async {
    final repository = await _repositoryWithQuestions();

    await expectLater(
      repository.startSession(
        subjectQuotas: const {'chemistry': 5},
        mode: SessionMode.timedMock,
        timeLimit: const Duration(minutes: 10),
      ),
      throwsStateError,
    );
  });

  test('omitting questionLimit keeps the historical default of 10', () async {
    final repository = await _repositoryWithQuestions();
    final session = await repository.startSession();

    expect(session.questions, hasLength(5));
  });

  test('review flags persist, toggle, and reject invalid updates', () async {
    final repository = await _repositoryWithQuestions();
    final session = await repository.startSession(
      questionLimit: 3,
      mode: SessionMode.timedMock,
      timeLimit: const Duration(minutes: 20),
    );

    await repository.setFlagged(
      sessionId: session.id,
      questionId: session.questions[0].id,
      flagged: true,
    );
    var snapshot = await repository.loadSession(session.id);
    expect(snapshot!.flaggedQuestions, {session.questions[0].id});

    await repository.setFlagged(
      sessionId: session.id,
      questionId: session.questions[0].id,
      flagged: false,
    );
    snapshot = await repository.loadSession(session.id);
    expect(snapshot!.flaggedQuestions, isEmpty);

    await repository.setFlagged(
      sessionId: session.id,
      questionId: session.questions[1].id,
      flagged: true,
    );
    await expectLater(
      repository.setFlagged(
        sessionId: session.id,
        questionId: 'not-in-session',
        flagged: true,
      ),
      throwsStateError,
    );

    await repository.completeSession(session.id);
    await expectLater(
      repository.setFlagged(
        sessionId: session.id,
        questionId: session.questions[1].id,
        flagged: false,
      ),
      throwsStateError,
    );
    snapshot = await repository.loadSession(session.id);
    expect(snapshot!.flaggedQuestions, {session.questions[1].id});
  });

  test('subject score breakdowns split multi-subject exams', () async {
    final repository = await _repositoryWithQuestions();
    final session = await repository.startSession(
      subjectQuotas: const {'use-of-english': 2, 'mathematics': 1},
      mode: SessionMode.timedMock,
      timeLimit: const Duration(minutes: 120),
    );
    await repository.saveAnswer(
      sessionId: session.id,
      questionId: session.questions[0].id,
      optionId: 'B',
    );

    final snapshot = await repository.loadSession(session.id);
    final subjectScores = calculateSubjectScores(
      snapshot!.questions,
      snapshot.answers,
    );

    expect(subjectScores.keys, ['use-of-english', 'mathematics']);
    expect(subjectScores['use-of-english']!.correct, 1);
    expect(subjectScores['use-of-english']!.total, 2);
    expect(subjectScores['mathematics']!.unanswered, 1);
  });

  testWidgets('tapping the flag button flags the current question', (
    tester,
  ) async {
    final now = DateTime.now();
    final session = SessionSnapshot(
      id: 'flag-session',
      questions: [_question('flag-q1', 'use-of-english')],
      currentIndex: 0,
      answers: const {},
      status: 'in_progress',
      startedAt: now,
      mode: SessionMode.timedMock,
      deadlineAt: now.add(const Duration(minutes: 20)),
    );
    final repository = _FlagFakeRepository(session);

    await tester.pumpWidget(
      MaterialApp(
        home: MockExamScreen(
          repository: repository,
          sessionId: session.id,
          durationSeconds: 1200,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byTooltip('Flag for review'));
    await tester.pump();

    expect(repository.flagCount, 1);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('mock setup starts a timed mock with a persistent deadline', (
    tester,
  ) async {
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    final repository = StudyRepository(database);
    await repository.syncBundledQuestions([
      for (var i = 0; i < 10; i++) _question('mock-setup-$i', 'use-of-english'),
    ]);

    await tester.pumpWidget(
      MaterialApp(home: MockSetupScreen(repository: repository)),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('Start exam'), 200);
    await tester.tap(find.text('Start exam'));
    await tester.pumpAndSettle();

    final active = await repository.findActiveSession();
    expect(active, isNotNull);
    expect(active!.mode, SessionMode.timedMock);
    expect(active.deadlineAt, isNotNull);
    expect(
      active.deadlineAt!.difference(active.startedAt),
      const Duration(minutes: 20),
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await database.close();
  });

  testWidgets('mini mock cannot start when the selected pool is too small', (
    tester,
  ) async {
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    final repository = StudyRepository(database);
    await repository.syncBundledQuestions([
      for (var i = 0; i < 9; i++) _question('short-pool-$i', 'mathematics'),
    ]);

    await tester.pumpWidget(
      MaterialApp(home: MockSetupScreen(repository: repository)),
    );
    await tester.pumpAndSettle();

    expect(
      find.text(
        '9 eligible questions are available for this selection; 10 are required.',
      ),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(find.text('Start exam'), 200);
    final startButton = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Start exam'),
    );
    expect(startButton.onPressed, isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await database.close();
  });

  testWidgets(
    'full UTME prevents selecting a subject below its eligible quota',
    (tester) async {
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      final repository = StudyRepository(database);
      await repository.syncBundledQuestions([
        for (var i = 0; i < 59; i++) _question('english-$i', 'use-of-english'),
        for (var i = 0; i < 40; i++) _question('math-$i', 'mathematics'),
        for (var i = 0; i < 39; i++) _question('chem-$i', 'chemistry'),
        for (var i = 0; i < 40; i++) _question('phys-$i', 'physics'),
      ]);

      await tester.pumpWidget(
        MaterialApp(home: FullUtmeSetupScreen(repository: repository)),
      );
      await tester.pumpAndSettle();

      final chemistry = tester.widget<FilterChip>(
        find.widgetWithText(FilterChip, 'Chemistry (39/40 eligible)'),
      );
      expect(chemistry.onSelected, isNull);
      expect(
        find.textContaining('Subjects below 40 eligible questions'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Use of English has 59 eligible questions'),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(find.text('Start full UTME'), 200);
      final startButton = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Start full UTME'),
      );
      expect(startButton.onPressed, isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await database.close();
    },
  );

  testWidgets('timed results show option text and withhold quarantined keys', (
    tester,
  ) async {
    final now = DateTime(2026, 1, 1, 10);
    final pendingId = academicQuarantineQuestionIds.first;
    const ordinary = StudyQuestion(
      id: 'review-ordinary',
      subjectId: 'mathematics',
      topic: 'Algebra',
      prompt: 'Ordinary prompt',
      options: [
        QuestionOption(id: 'A', text: 'Selected ordinary option'),
        QuestionOption(id: 'B', text: 'Correct ordinary option'),
      ],
      correctOptionId: 'B',
      explanation: 'Ordinary explanation.',
      sourceLabel: '',
    );
    final pending = StudyQuestion(
      id: pendingId,
      subjectId: 'mathematics',
      topic: 'Pending review',
      prompt: 'Pending prompt',
      options: const [
        QuestionOption(id: 'A', text: 'Selected pending option'),
        QuestionOption(id: 'B', text: 'Withheld correct option'),
      ],
      correctOptionId: 'B',
      explanation: 'Withheld explanation.',
      sourceLabel: '',
    );
    final unanswered = _question('review-unanswered', 'biology');
    final session = SessionSnapshot(
      id: 'results-session',
      questions: [ordinary, pending, unanswered],
      currentIndex: 0,
      answers: {'review-ordinary': 'A', pendingId: 'A'},
      status: 'completed',
      startedAt: now,
      mode: SessionMode.timedMock,
      deadlineAt: now.add(const Duration(minutes: 20)),
    );
    final repository = _SnapshotFakeRepository(session);

    await tester.pumpWidget(
      MaterialApp(
        home: MockResultsScreen(
          repository: repository,
          sessionId: session.id,
          timeUsedSeconds: 45,
        ),
      ),
    );
    await _pumpUntil(tester, find.text('Review your answers'));

    final ordinaryPrompt = find.byWidgetPredicate(
      (widget) => widget is QuestionText && widget.text == 'Ordinary prompt',
    );
    await tester.scrollUntilVisible(ordinaryPrompt, 200);
    expect(ordinaryPrompt, findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is QuestionOptionText &&
            widget.prefix == 'Your answer: ' &&
            widget.text == 'Selected ordinary option',
      ),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is QuestionOptionText &&
            widget.prefix == 'Correct answer: ' &&
            widget.text == 'Correct ordinary option',
      ),
      findsOneWidget,
    );
    expect(find.text('Ordinary explanation.'), findsOneWidget);
    final pendingPrompt = find.byWidgetPredicate(
      (widget) => widget is QuestionText && widget.text == 'Pending prompt',
    );
    await tester.scrollUntilVisible(pendingPrompt, 200);
    expect(pendingPrompt, findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is QuestionOptionText &&
            widget.prefix == 'Your saved answer: ' &&
            widget.text == 'Selected pending option',
      ),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is QuestionOptionText &&
            widget.text == 'Withheld correct option',
      ),
      findsNothing,
    );
    expect(find.text('Withheld explanation.'), findsNothing);
    await tester.scrollUntilVisible(find.text('Not answered'), 200);
    expect(find.text('Not answered'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await repository.database.close();
  });

  testWidgets('foreground return recalculates remaining time from deadline', (
    tester,
  ) async {
    var now = DateTime(2026, 1, 1, 10);
    final session = _timedSession(now, now.add(const Duration(minutes: 20)));
    final repository = _SnapshotFakeRepository(session);

    await tester.pumpWidget(
      MaterialApp(
        home: MockExamScreen(
          repository: repository,
          sessionId: session.id,
          durationSeconds: 1200,
          now: () => now,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));
    expect(find.text('20:00'), findsOneWidget);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    now = now.add(const Duration(minutes: 8));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));

    expect(find.text('12:00'), findsOneWidget);
    expect(repository.completionCount, 0);

    await tester.pumpWidget(const SizedBox.shrink());
    await repository.database.close();
  });

  testWidgets('deadline passed in background expires the exam only once', (
    tester,
  ) async {
    var now = DateTime(2026, 1, 1, 10);
    final session = _timedSession(now, now.add(const Duration(minutes: 20)));
    final repository = _SnapshotFakeRepository(session);

    await tester.pumpWidget(
      MaterialApp(
        home: MockExamScreen(
          repository: repository,
          sessionId: session.id,
          durationSeconds: 1200,
          now: () => now,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    now = now.add(const Duration(minutes: 21));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(repository.completionCount, 1);
    expect(find.text('Exam results'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await repository.database.close();
  });
}

SessionSnapshot _timedSession(DateTime startedAt, DateTime deadlineAt) =>
    SessionSnapshot(
      id: 'lifecycle-session',
      questions: [_question('lifecycle-question', 'mathematics')],
      currentIndex: 0,
      answers: const {},
      status: 'in_progress',
      startedAt: startedAt,
      mode: SessionMode.timedMock,
      deadlineAt: deadlineAt,
    );

class _FlagFakeRepository extends StudyRepository {
  _FlagFakeRepository(this.session)
    : super(AppDatabase.forTesting(NativeDatabase.memory()));

  final SessionSnapshot session;
  int flagCount = 0;
  bool _completed = false;
  final Set<String> _flaggedQuestions = {};

  @override
  Future<SessionSnapshot?> loadSession(String sessionId) async {
    if (sessionId != session.id) return null;
    return SessionSnapshot(
      id: session.id,
      questions: session.questions,
      currentIndex: session.currentIndex,
      answers: session.answers,
      status: session.status,
      startedAt: session.startedAt,
      mode: session.mode,
      deadlineAt: session.deadlineAt,
      flaggedQuestions: Set<String>.from(_flaggedQuestions),
      pomodoroFocusSeconds: session.pomodoroFocusSeconds,
      pomodoroBreakSeconds: session.pomodoroBreakSeconds,
      pomodoroPhase: session.pomodoroPhase,
      pomodoroCyclesCompleted: session.pomodoroCyclesCompleted,
    );
  }

  @override
  Future<void> completeSession(String sessionId) async {
    _completed = true;
  }

  @override
  Future<void> setFlagged({
    required String sessionId,
    required String questionId,
    required bool flagged,
  }) async {
    if (_completed) {
      throw StateError('This study session has already been completed.');
    }
    if (!session.questions.any((q) => q.id == questionId)) {
      throw StateError('This question is not part of the study session.');
    }
    if (flagged) {
      _flaggedQuestions.add(questionId);
    } else {
      _flaggedQuestions.remove(questionId);
    }
    flagCount++;
  }
}

class _SnapshotFakeRepository extends StudyRepository {
  _SnapshotFakeRepository(this.session)
    : super(AppDatabase.forTesting(NativeDatabase.memory()));

  final SessionSnapshot session;
  int completionCount = 0;

  @override
  Future<SessionSnapshot?> loadSession(String sessionId) async =>
      sessionId == session.id ? session : null;

  @override
  Future<void> completeSession(String sessionId) async {
    completionCount++;
  }
}
