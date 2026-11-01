import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prepahead_mobile/data/database.dart';
import 'package:prepahead_mobile/data/study_repository.dart';
import 'package:prepahead_mobile/features/home_screen.dart';
import 'package:prepahead_mobile/features/mock_exam_screen.dart';
import 'package:prepahead_mobile/features/mock_results_screen.dart';
import 'package:prepahead_mobile/models/study_models.dart';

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
  required List<StudyQuestion> questions,
  required DateTime startedAt,
  required DateTime deadlineAt,
  int currentIndex = 0,
  Map<String, String?> answers = const {},
}) =>
    SessionSnapshot(
      id: 'timed-session',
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
  _FakeStudyRepository(this.session) : super(_fakeDatabase);

  final SessionSnapshot session;
  bool _completed = false;
  int completionCount = 0;

  @override
  Future<int> questionCount() async => session.questions.length;

  @override
  Future<SessionSnapshot?> findActiveSession() async =>
      _completed ? null : session;

  @override
  Future<List<SubjectInfo>> availableSubjects() async => const [];

  @override
  Future<List<TopicStat>> topicPerformance() async => const [];

  @override
  Future<SessionSnapshot?> loadSession(String sessionId) async =>
      sessionId == session.id ? session : null;

  @override
  Future<void> completeSession(String sessionId) async {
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
