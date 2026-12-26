import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prepahead_mobile/data/database.dart';
import 'package:prepahead_mobile/data/study_repository.dart';
import 'package:prepahead_mobile/features/mock_exam_screen.dart';
import 'package:prepahead_mobile/models/study_models.dart';

/// Regression coverage for the "full JAMB UTME simulator opens blank" bug:
/// starting, resuming, abandoning and completing a full 180-question exam, plus
/// every path that used to leave the screen stuck.
StudyQuestion _question(String id, String subjectId) => StudyQuestion(
  id: id,
  subjectId: subjectId,
  topic: 'Topic $subjectId',
  prompt: 'Question $id?',
  options: const [
    QuestionOption(id: 'A', text: 'One'),
    QuestionOption(id: 'B', text: 'Two'),
    QuestionOption(id: 'C', text: 'Three'),
    QuestionOption(id: 'D', text: 'Four'),
  ],
  correctOptionId: 'B',
  explanation: 'A short explanation.',
  sourceLabel: 'Original demonstration content',
);

/// A bank that satisfies the JAMB quotas exactly: Use of English (60) plus
/// three optional subjects (40 each) = 180 questions.
List<StudyQuestion> _fullUtmeBank({String prefix = ''}) {
  final questions = <StudyQuestion>[];
  for (var i = 0; i < 60; i++) {
    questions.add(_question('${prefix}eng-$i', jambUtmeEnglishSubjectId));
  }
  for (final subject in const ['mathematics', 'physics', 'chemistry']) {
    for (var i = 0; i < 40; i++) {
      questions.add(_question('$prefix$subject-$i', subject));
    }
  }
  return questions;
}

Map<String, int> get _quotas =>
    jambUtmeQuotas(const ['mathematics', 'physics', 'chemistry']);

Future<SessionSnapshot> _startFullUtme(StudyRepository repository) =>
    repository.startSession(
      subjectQuotas: _quotas,
      mode: SessionMode.timedMock,
      timeLimit: jambUtmeDuration,
    );

class _Harness extends StatelessWidget {
  const _Harness({required this.repository, required this.sessionId});

  final StudyRepository repository;
  final String sessionId;

  @override
  Widget build(BuildContext context) => MaterialApp(
    home: Scaffold(
      body: Builder(
        builder:
            (context) => Center(
              child: ElevatedButton(
                onPressed:
                    () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder:
                            (_) => MockExamScreen(
                              repository: repository,
                              sessionId: sessionId,
                              durationSeconds: 7200,
                            ),
                      ),
                    ),
                child: const Text('open'),
              ),
            ),
      ),
    ),
  );
}

Future<void> _openExam(
  WidgetTester tester,
  StudyRepository repository,
  String id,
) async {
  await tester.pumpWidget(_Harness(repository: repository, sessionId: id));
  await tester.tap(find.text('open'));
  for (var attempt = 0; attempt < 50; attempt++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _disposeExam(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
}

void main() {
  group('full JAMB UTME session lifecycle', () {
    late AppDatabase database;
    late StudyRepository repository;

    setUp(() {
      database = AppDatabase.forTesting(NativeDatabase.memory());
      repository = StudyRepository(database);
    });

    tearDown(() async {
      await database.close();
    });

    test(
      'starting a full UTME draws 180 valid questions with a deadline',
      () async {
        await repository.syncBundledQuestions(_fullUtmeBank());
        final session = await _startFullUtme(repository);

        expect(session.questions, hasLength(jambUtmeTotalQuestions));
        expect(session.expectedQuestionCount, jambUtmeTotalQuestions);
        expect(session.mode, SessionMode.timedMock);
        expect(session.deadlineAt, isNotNull);
        expect(session.hasMissingQuestions, isFalse);
        expect(
          session.questions.map((question) => question.subjectId).toSet(),
          containsAll(<String>[
            jambUtmeEnglishSubjectId,
            'mathematics',
            'physics',
            'chemistry',
          ]),
        );
        expect(
          session.questions.every((question) => question.options.length == 4),
          isTrue,
        );
      },
    );

    test(
      'resuming a full UTME returns the same retrievable questions',
      () async {
        await repository.syncBundledQuestions(_fullUtmeBank());
        final started = await _startFullUtme(repository);
        final resumed = await repository.loadSession(started.id);

        expect(resumed, isNotNull);
        expect(resumed!.id, started.id);
        expect(resumed.questions, hasLength(jambUtmeTotalQuestions));
        expect(resumed.hasMissingQuestions, isFalse);
        expect(
          (await repository.findActiveSessions()).map((s) => s.id),
          contains(started.id),
        );
      },
    );

    test('abandoning releases the session and keeps the answers', () async {
      await repository.syncBundledQuestions(_fullUtmeBank());
      final session = await _startFullUtme(repository);
      final firstQuestion = session.questions.first.id;
      await repository.saveAnswer(
        sessionId: session.id,
        questionId: firstQuestion,
        optionId: 'B',
      );

      await repository.abandonSession(session.id);

      expect(await repository.findActiveSessions(), isEmpty);
      final closed = await repository.loadSession(session.id);
      expect(closed!.status, 'abandoned');
      expect(closed.answers[firstQuestion], 'B');

      // The abandoned exam must not block the next one.
      final next = await _startFullUtme(repository);
      expect(next.id, isNot(session.id));
    });

    test(
      'a session whose questions disappeared no longer blocks new exams',
      () async {
        await repository.syncBundledQuestions(_fullUtmeBank());
        final session = await _startFullUtme(repository);

        // The question bank is replaced (e.g. an interrupted re-import), leaving
        // the old session pointing at questions that no longer exist.
        await database.customStatement('DELETE FROM questions');
        await repository.syncBundledQuestions(_fullUtmeBank(prefix: 'b-'));

        final broken = await repository.loadSession(session.id);
        expect(broken!.questions, isEmpty);
        expect(broken.hasMissingQuestions, isTrue);

        // Starting a new exam self-heals: the broken session is abandoned first.
        final next = await _startFullUtme(repository);
        expect(next.id, isNot(session.id));
        expect(next.questions, hasLength(jambUtmeTotalQuestions));
        expect((await repository.loadSession(session.id))!.status, 'abandoned');
        expect(
          (await repository.findActiveSessions()).map((s) => s.id),
          isNot(contains(session.id)),
        );
      },
    );

    test('an expired timed mock no longer blocks new exams', () async {
      await repository.syncBundledQuestions(_fullUtmeBank());
      final expired = await repository.startSession(
        subjectQuotas: _quotas,
        mode: SessionMode.timedMock,
        timeLimit: const Duration(milliseconds: 1),
      );
      await Future<void>.delayed(const Duration(milliseconds: 25));

      final next = await _startFullUtme(repository);
      expect(next.id, isNot(expired.id));
      expect((await repository.loadSession(expired.id))!.status, 'abandoned');
    });

    test('a valid active session still blocks a second exam', () async {
      await repository.syncBundledQuestions(_fullUtmeBank());
      final first = await _startFullUtme(repository);

      await expectLater(_startFullUtme(repository), throwsA(isA<StateError>()));
      expect((await repository.findActiveSessions()).map((s) => s.id), [
        first.id,
      ]);
    });

    test('completing releases the session', () async {
      await repository.syncBundledQuestions(_fullUtmeBank());
      final session = await _startFullUtme(repository);

      await repository.completeSession(session.id);

      expect(await repository.findActiveSessions(), isEmpty);
      expect((await repository.loadSession(session.id))!.status, 'completed');
      final next = await _startFullUtme(repository);
      expect(next.id, isNot(session.id));
    });
  });

  group('MockExamScreen error and abandon states', () {
    late AppDatabase database;
    late StudyRepository repository;

    setUp(() async {
      database = AppDatabase.forTesting(NativeDatabase.memory());
      repository = StudyRepository(database);
      await repository.syncBundledQuestions(_fullUtmeBank());
    });

    tearDown(() async {
      await database.close();
    });

    testWidgets('an unresolvable session shows an error, not a blank spinner', (
      tester,
    ) async {
      final session = await _startFullUtme(repository);
      await database.customStatement(
        'DELETE FROM study_sessions WHERE id = ?',
        [session.id],
      );

      await _openExam(tester, repository, session.id);

      expect(find.text('This exam is no longer available.'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.widgetWithText(FilledButton, 'Abandon exam'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);

      await _disposeExam(tester);
    });

    testWidgets('a session whose questions disappeared shows an error', (
      tester,
    ) async {
      final session = await _startFullUtme(repository);
      await database.customStatement('DELETE FROM questions');

      await _openExam(tester, repository, session.id);

      expect(find.text('This exam has no questions.'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.widgetWithText(FilledButton, 'Abandon exam'), findsOneWidget);

      await _disposeExam(tester);
    });

    testWidgets('abandoning from the error screen releases and pops', (
      tester,
    ) async {
      final session = await _startFullUtme(repository);
      await database.customStatement('DELETE FROM questions');

      await _openExam(tester, repository, session.id);
      await tester.tap(find.widgetWithText(FilledButton, 'Abandon exam'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Abandon this exam?'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilledButton, 'Abandon'));
      for (var attempt = 0; attempt < 10; attempt++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(find.text('open'), findsOneWidget);
      final reloaded = await repository.loadSession(session.id);
      expect(reloaded!.status, 'abandoned');
      expect(await repository.findActiveSessions(), isEmpty);

      await _disposeExam(tester);
    });

    testWidgets('a healthy full UTME renders questions and controls', (
      tester,
    ) async {
      final session = await _startFullUtme(repository);

      await _openExam(tester, repository, session.id);

      expect(find.text('Question 1 of 180'), findsOneWidget);
      expect(find.text('Submit'), findsOneWidget);
      expect(find.text('Next'), findsOneWidget);
      expect(find.text('Previous'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);

      await _disposeExam(tester);
    });
  });
}
