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
import 'package:prepahead_mobile/models/study_models.dart';
import 'package:prepahead_mobile/models/student_progress.dart';

StudyQuestion _question(String id) => StudyQuestion(
      id: id,
      subjectId: 'mathematics',
      topic: 'Algebra',
      prompt: 'What is 1 + 1?',
      options: const [
        QuestionOption(id: 'A', text: '1'),
        QuestionOption(id: 'B', text: '2'),
        QuestionOption(id: 'C', text: '3'),
        QuestionOption(id: 'D', text: '4'),
      ],
      correctOptionId: 'B',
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
}) =>
    SessionSnapshot(
      id: id,
      questions: questions,
      currentIndex: currentIndex,
      answers: answers,
      status: 'in_progress',
      startedAt: startedAt,
      mode: SessionMode.timedMock,
      deadlineAt: deadlineAt,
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
  int completionCount = 0;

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
  testWidgets('home routes a recovered timed exam to MockExamScreen',
      (tester) async {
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
          'Resume or finish an existing session before starting another.'),
    );

    expect(find.text('Continue timed exam'), findsNWidgets(2));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('answering practice question does not show a setState error',
      (tester) async {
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

  testWidgets('Submit stays disabled until a pending answer is saved',
      (tester) async {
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

  testWidgets('timed exam cannot be popped while submission is pending',
      (tester) async {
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
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => MockExamScreen(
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

  testWidgets('an expired timed exam submits when resumed after restart',
      (tester) async {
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
}
