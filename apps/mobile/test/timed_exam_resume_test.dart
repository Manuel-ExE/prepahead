import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prepahead_mobile/data/database.dart';
import 'package:prepahead_mobile/data/study_repository.dart';
import 'package:prepahead_mobile/features/home_screen.dart';
import 'package:prepahead_mobile/features/mock_exam_screen.dart';
import 'package:prepahead_mobile/features/mock_results_screen.dart';
import 'package:prepahead_mobile/features/practice_session_screen.dart';
import 'package:prepahead_mobile/main.dart' show PrepAheadRoot;
import 'package:prepahead_mobile/models/study_models.dart';
import 'package:prepahead_mobile/models/student_progress.dart';

StudyQuestion _question(
  String id, {
  String topic = 'Algebra',
  String correctOptionId = 'B',
}) => StudyQuestion(
  id: id,
  subjectId: 'mathematics',
  topic: topic,
  prompt: 'What is 1 + 1?',
  options: const [
    QuestionOption(id: 'A', text: '1'),
    QuestionOption(id: 'B', text: '2'),
    QuestionOption(id: 'C', text: '3'),
    QuestionOption(id: 'D', text: '4'),
  ],
  correctOptionId: correctOptionId,
  explanation: 'Adding one and one gives two.',
  sourceLabel: 'Original demonstration content',
);

SessionSnapshot _session({
  String id = 'timed-session',
  required List<StudyQuestion> questions,
  required DateTime startedAt,
  required DateTime deadlineAt,
  int currentIndex = 0,
  Map<String, String?> answers = const {},
  SessionMode mode = SessionMode.timedMock,
  int? pomodoroFocusSeconds,
  int? pomodoroBreakSeconds,
  PomodoroPhase? pomodoroPhase,
  int pomodoroCyclesCompleted = 0,
}) => SessionSnapshot(
  id: id,
  questions: questions,
  currentIndex: currentIndex,
  answers: answers,
  status: 'in_progress',
  startedAt: startedAt,
  mode: mode,
  deadlineAt: deadlineAt,
  pomodoroFocusSeconds: pomodoroFocusSeconds,
  pomodoroBreakSeconds: pomodoroBreakSeconds,
  pomodoroPhase: pomodoroPhase,
  pomodoroCyclesCompleted: pomodoroCyclesCompleted,
);

Future<void> _pumpUntil(WidgetTester tester, Finder finder) async {
  for (var attempt = 0; attempt < 40 && finder.evaluate().isEmpty; attempt++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(finder, findsOneWidget);
}

final _fakeDatabase = AppDatabase.forTesting(NativeDatabase.memory());

class _FakeStudyRepository extends StudyRepository {
  _FakeStudyRepository(
    this.session, {
    this.otherSessions = const [],
    this.pendingAnswerSave,
    this.pendingCompletion,
  }) : super(_fakeDatabase);

  final SessionSnapshot session;
  final List<SessionSnapshot> otherSessions;
  final Future<void>? pendingAnswerSave;
  final Future<void>? pendingCompletion;
  bool _completed = false;
  bool welcomeCompleted = false;
  int completionCount = 0;
  int savedAnswerCount = 0;

  @override
  Future<bool> hasCompletedWelcome() async => welcomeCompleted;

  @override
  Future<void> completeWelcome() async {
    welcomeCompleted = true;
  }

  @override
  Future<int> questionCount() async => session.questions.length;

  @override
  Future<SessionSnapshot?> findActiveSession() async =>
      _completed ? null : session;

  @override
  Future<List<SessionSnapshot>> findActiveSessions() async =>
      _completed ? const [] : [session, ...otherSessions];

  @override
  Future<List<SubjectInfo>> availableSubjects() async => const [];

  @override
  Future<List<TopicStat>> topicPerformance() async => const [];

  @override
  Future<StudentGoals> loadStudentGoals() async => const StudentGoals();

  @override
  Future<StudyProgress> loadStudyProgress() async => const StudyProgress(
    xp: 0,
    weeklyXp: 0,
    streakDays: 0,
    bestStreakDays: 0,
    streakBonusXp: 0,
    completedSessions: 0,
    correctAnswers: 0,
  );

  @override
  Future<Map<String, TopicConfidence>> loadTopicConfidence() async => const {};

  @override
  Future<SessionSnapshot?> loadSession(String sessionId) async {
    for (final item in [session, ...otherSessions]) {
      if (sessionId == item.id) return item;
    }
    return null;
  }

  @override
  Future<void> saveAnswer({
    required String sessionId,
    required String questionId,
    required String? optionId,
  }) async {
    savedAnswerCount++;
    final pending = pendingAnswerSave;
    if (pending != null) await pending;
  }

  @override
  Future<void> completeSession(String sessionId) async {
    final pending = pendingCompletion;
    if (pending != null) await pending;
    completionCount++;
    _completed = true;
  }
}

void main() {
  testWidgets('home opens the short and long Pomodoro choices', (tester) async {
    final now = DateTime.now();
    final repository = _FakeStudyRepository(
      _session(
        questions: [_question('already-finished')],
        startedAt: now,
        deadlineAt: now,
      ),
    );
    await repository.completeSession('timed-session');

    await tester.pumpWidget(
      MaterialApp(home: PrepAheadHome(repository: repository)),
    );
    await _pumpUntil(
      tester,
      find.text('Choose what you want to practise today.'),
    );
    await tester.scrollUntilVisible(
      find.text('Pomodoro study'),
      350,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Pomodoro study'));
    await _pumpUntil(tester, find.text('Choose your study rhythm'));

    expect(find.text('Short study'), findsOneWidget);
    expect(find.text('Long study'), findsOneWidget);
    expect(find.text('25 min focus'), findsOneWidget);
    expect(find.text('50 min focus'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'startup renders promptly and onboarding avoids setState errors',
    (tester) async {
      final now = DateTime.now();
      final repository = _FakeStudyRepository(
        _session(
          questions: [_question('startup-q1')],
          startedAt: now,
          deadlineAt: now,
        ),
      );
      final startup = Completer<void>();
      await tester.pumpWidget(
        MaterialApp(
          home: PrepAheadRoot(
            repository: repository,
            questionPackStartup: startup.future,
          ),
        ),
      );

      expect(find.text('Getting your study space ready'), findsOneWidget);
      startup.complete();
      await _pumpUntil(tester, find.text('Start learning'));
      await tester.tap(find.text('Start learning'));
      await _pumpUntil(tester, find.text('Ready for your next study session?'));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('home routes a recovered timed exam to MockExamScreen', (
    tester,
  ) async {
    final now = DateTime.now();
    final repository = _FakeStudyRepository(
      _session(
        questions: [_question('resume-q1'), _question('resume-q2')],
        startedAt: now,
        deadlineAt: now.add(const Duration(minutes: 20)),
        currentIndex: 1,
        answers: const {'resume-q1': 'B'},
      ),
    );

    await tester.pumpWidget(
      MaterialApp(home: PrepAheadHome(repository: repository)),
    );
    await _pumpUntil(tester, find.text('Continue timed exam'));
    await tester.tap(find.text('Continue timed exam'));
    await _pumpUntil(tester, find.byType(MockExamScreen));
    await _pumpUntil(tester, find.text('Question 2 of 2'));

    expect(find.text('Submit'), findsOneWidget);
    expect(find.text('Continue practice'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('home lists every legacy active session', (tester) async {
    final now = DateTime.now();
    final repository = _FakeStudyRepository(
      _session(
        id: 'older-session',
        questions: [_question('older-q1')],
        startedAt: now.subtract(const Duration(minutes: 2)),
        deadlineAt: now.add(const Duration(minutes: 18)),
      ),
      otherSessions: [
        _session(
          id: 'newer-session',
          questions: [_question('newer-q1')],
          startedAt: now,
          deadlineAt: now.add(const Duration(minutes: 20)),
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(home: PrepAheadHome(repository: repository)),
    );
    await _pumpUntil(
      tester,
      find.text(
        'Resume or finish an existing session before starting another.',
      ),
    );

    expect(find.text('Continue timed exam'), findsNWidgets(2));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('answering practice question does not show a setState error', (
    tester,
  ) async {
    final now = DateTime.now();
    final repository = _FakeStudyRepository(
      _session(
        questions: [_question('practice-q1')],
        startedAt: now,
        deadlineAt: now.add(const Duration(minutes: 20)),
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: PracticeSessionScreen(
          repository: repository,
          sessionId: 'timed-session',
        ),
      ),
    );
    await _pumpUntil(tester, find.text('Question 1'));
    await tester.tap(find.text('2'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.textContaining('Answer was not saved:'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Submit stays disabled until a pending answer is saved', (
    tester,
  ) async {
    final answerSave = Completer<void>();
    final now = DateTime.now();
    final repository = _FakeStudyRepository(
      _session(
        questions: [_question('pending-q1')],
        startedAt: now,
        deadlineAt: now.add(const Duration(minutes: 20)),
      ),
      pendingAnswerSave: answerSave.future,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: MockExamScreen(
          repository: repository,
          sessionId: 'timed-session',
        ),
      ),
    );
    await _pumpUntil(tester, find.text('Question 1 of 1'));
    await tester.tap(find.text('2'));
    await tester.pump();

    final submit = find.widgetWithText(FilledButton, 'Submit');
    expect(tester.widget<FilledButton>(submit).onPressed, isNull);

    answerSave.complete();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();
    expect(tester.widget<FilledButton>(submit).onPressed, isNotNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('timed exam cannot be popped while submission is pending', (
    tester,
  ) async {
    final completion = Completer<void>();
    final now = DateTime.now();
    final repository = _FakeStudyRepository(
      _session(
        questions: [_question('back-q1')],
        startedAt: now,
        deadlineAt: now.add(const Duration(minutes: 20)),
      ),
      pendingCompletion: completion.future,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder:
              (context) => Scaffold(
                body: TextButton(
                  onPressed:
                      () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder:
                              (_) => MockExamScreen(
                                repository: repository,
                                sessionId: 'timed-session',
                              ),
                        ),
                      ),
                  child: const Text('Open exam'),
                ),
              ),
        ),
      ),
    );
    await tester.tap(find.text('Open exam'));
    await tester.pumpAndSettle();
    await _pumpUntil(tester, find.text('Question 1 of 1'));
    await tester.tap(find.widgetWithText(FilledButton, 'Submit'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Submit').last);
    await tester.pumpAndSettle();

    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.byType(MockExamScreen), findsOneWidget);

    completion.complete();
    await _pumpUntil(tester, find.byType(MockResultsScreen));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('an expired timed exam submits when resumed after restart', (
    tester,
  ) async {
    final now = DateTime.now();
    final repository = _FakeStudyRepository(
      _session(
        questions: [_question('expired-q1')],
        startedAt: now.subtract(const Duration(minutes: 21)),
        deadlineAt: now.subtract(const Duration(minutes: 1)),
      ),
    );

    await tester.pumpWidget(
      MaterialApp(home: PrepAheadHome(repository: repository)),
    );
    await _pumpUntil(tester, find.text('Continue timed exam'));
    await tester.tap(find.text('Continue timed exam'));
    await _pumpUntil(tester, find.byType(MockResultsScreen));
    await _pumpUntil(tester, find.text('Time used: 20:00'));

    expect(find.text('Exam results'), findsOneWidget);
    expect(find.text('0 of 1 questions correct'), findsOneWidget);
    expect(repository.completionCount, 1);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('practice results show strengths and focus areas', (
    tester,
  ) async {
    final now = DateTime.now();
    final session = _session(
      questions: [
        _question('strong-topic'),
        _question('focus-topic', topic: 'Indices', correctOptionId: 'A'),
      ],
      startedAt: now,
      deadlineAt: now,
      mode: SessionMode.practice,
      answers: const {'strong-topic': 'B', 'focus-topic': 'D'},
    );

    await tester.pumpWidget(
      MaterialApp(home: PracticeResultsScreen(session: session)),
    );
    await _pumpUntil(tester, find.text('Strengths & areas to revisit'));

    expect(find.text('Strength this session'), findsOneWidget);
    expect(find.text('Focus next'), findsOneWidget);
    expect(find.text('By topic'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'timed exam results show the same strengths and focus analytics',
    (tester) async {
      final now = DateTime.now();
      final session = _session(
        questions: [
          _question('exam-strong'),
          _question('exam-focus', topic: 'Indices', correctOptionId: 'A'),
        ],
        startedAt: now,
        deadlineAt: now.add(const Duration(minutes: 20)),
        answers: const {'exam-strong': 'B', 'exam-focus': 'D'},
      );
      final repository = _FakeStudyRepository(session);

      await tester.pumpWidget(
        MaterialApp(
          home: MockResultsScreen(
            repository: repository,
            sessionId: session.id,
            timeUsedSeconds: 60,
          ),
        ),
      );
      await _pumpUntil(tester, find.text('Strengths & areas to revisit'));

      expect(find.text('Strength this session'), findsOneWidget);
      expect(find.text('Focus next'), findsOneWidget);
      expect(find.text('Exam results'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('Pomodoro break displays countdown and prevents answer saving', (
    tester,
  ) async {
    final now = DateTime.now();
    final session = _session(
      id: 'pomodoro-break',
      questions: [_question('break-q1')],
      startedAt: now,
      deadlineAt: now.add(const Duration(minutes: 5)),
      mode: SessionMode.practice,
      pomodoroFocusSeconds: 25 * 60,
      pomodoroBreakSeconds: 5 * 60,
      pomodoroPhase: PomodoroPhase.breakTime,
      pomodoroCyclesCompleted: 1,
    );
    final repository = _FakeStudyRepository(session);

    await tester.pumpWidget(
      MaterialApp(
        home: PracticeSessionScreen(
          repository: repository,
          sessionId: session.id,
        ),
      ),
    );
    await _pumpUntil(tester, find.text('Break time · 1 focus blocks complete'));
    expect(find.text('Skip break and focus'), findsOneWidget);
    await tester.ensureVisible(find.text('2'));
    await tester.tap(find.text('2'));
    await tester.pump();

    expect(repository.savedAnswerCount, 0);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('missing practice session does not keep loading forever', (
    tester,
  ) async {
    final now = DateTime.now();
    final repository = _FakeStudyRepository(
      _session(
        questions: [_question('existing-session-question')],
        startedAt: now,
        deadlineAt: now.add(const Duration(minutes: 20)),
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: PracticeSessionScreen(
          repository: repository,
          sessionId: 'missing-session',
        ),
      ),
    );
    await tester.pump();

    expect(
      find.text('This practice session is no longer available.'),
      findsOneWidget,
    );
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
