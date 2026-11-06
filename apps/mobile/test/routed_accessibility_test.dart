import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prepahead_mobile/data/database.dart';
import 'package:prepahead_mobile/data/study_repository.dart';
import 'package:prepahead_mobile/features/home_screen.dart';
import 'package:prepahead_mobile/features/mock_exam_screen.dart';
import 'package:prepahead_mobile/features/mock_setup_screen.dart';
import 'package:prepahead_mobile/models/study_models.dart';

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

Future<StudyRepository> _repository() async {
  final repository = StudyRepository(
    AppDatabase.forTesting(NativeDatabase.memory()),
  );
  await repository.syncBundledQuestions([
    for (var index = 0; index < 4; index++)
      _question('english-$index', 'use-of-english'),
    for (var index = 0; index < 2; index++)
      _question('math-$index', 'mathematics'),
  ]);
  return repository;
}

Future<void> _pumpUntil(WidgetTester tester, Finder finder) async {
  for (var attempt = 0; attempt < 40 && finder.evaluate().isEmpty; attempt++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
  expect(finder, findsOneWidget);
}

void main() {
  testWidgets('active setup exposes full JAMB mode and clamped quotas', (
    tester,
  ) async {
    final repository = await _repository();
    await tester.pumpWidget(
      MaterialApp(home: MockSetupScreen(repository: repository)),
    );
    await _pumpUntil(tester, find.text('Quick mock'));

    await tester.tap(find.text('Full JAMB exam'));
    await tester.pump();
    expect(find.text('Subjects (up to four)'), findsOneWidget);
    expect(find.text('Use of English (4)'), findsOneWidget);
    expect(find.text('Mathematics (2)'), findsOneWidget);
    expect(find.text('2 hours, one combined sitting'), findsOneWidget);
    expect(find.text('Start full JAMB exam'), findsOneWidget);

    await tester.tap(find.text('Start full JAMB exam'));
    await _pumpUntil(tester, find.text('Question 1 of 4'));
    final session = await repository.findActiveSession();
    expect(session, isNotNull);
    expect(session!.questions, hasLength(4));
    expect(session.mode, SessionMode.timedMock);
    expect(
      session.deadlineAt!.difference(session.startedAt),
      const Duration(minutes: 120),
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await repository.database.close();
  });

  testWidgets('active exam flags questions and exposes navigator state', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    addTearDown(semantics.dispose);
    final repository = await _repository();
    final session = await repository.startSession(
      questionLimit: 2,
      mode: SessionMode.timedMock,
      timeLimit: const Duration(minutes: 20),
    );
    await repository.saveAnswer(
      sessionId: session.id,
      questionId: session.questions.first.id,
      optionId: 'B',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: MockExamScreen(repository: repository, sessionId: session.id),
      ),
    );
    await _pumpUntil(tester, find.text('Question 1 of 2'));

    await tester.tap(find.byTooltip('Flag for review'));
    await tester.pump();
    await _pumpUntil(tester, find.byTooltip('Remove review flag'));
    await tester.tap(find.text('1/2 answered'));
    await tester.pump(const Duration(milliseconds: 300));

    final questionOne = find.bySemanticsLabel(
      'Question 1, answered, flagged for review, current question',
    );
    final node = tester.getSemantics(questionOne);
    expect(node.flagsCollection.isButton, isTrue);
    // Flutter's semantics flags use Tristate, not bool.
    expect(node.flagsCollection.isSelected, Tristate.isTrue);
    expect(node.rect.width, 48);
    expect(node.rect.height, 48);
    expect(
      find.bySemanticsLabel('Question 2, unanswered, not flagged'),
      findsOneWidget,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await repository.database.close();
  });

  testWidgets('home custom routes and scroll-to-top respect reduced motion', (
    tester,
  ) async {
    final repository = await _repository();
    await tester.pumpWidget(
      MaterialApp(
        builder:
            (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true),
              child: child!,
            ),
        home: PrepAheadHome(repository: repository),
      ),
    );
    await _pumpUntil(tester, find.text('Ready for your next study session?'));

    await tester.tap(find.byTooltip('Mock exam'));
    await tester.pump();
    await _pumpUntil(tester, find.text('Quick mock'));
    final route = ModalRoute.of(tester.element(find.text('Quick mock')))!;
    expect(route.transitionDuration, Duration.zero);
    await tester.pageBack();
    await tester.pumpAndSettle();

    final homeScrollable = find.byType(Scrollable).first;
    await tester.drag(find.byType(ListView).first, const Offset(0, -1200));
    await tester.pump();
    final position = tester.state<ScrollableState>(homeScrollable).position;
    expect(position.pixels, greaterThan(0));
    await tester.tap(find.byTooltip('Home'));
    await tester.pump();
    expect(position.pixels, 0);

    await tester.pumpWidget(const SizedBox.shrink());
    await repository.database.close();
  });
}
