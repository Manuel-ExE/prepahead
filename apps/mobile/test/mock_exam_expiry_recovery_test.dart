import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prepahead_mobile/data/database.dart';
import 'package:prepahead_mobile/data/study_repository.dart';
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

const _sessionId = 'timed-session';

/// An already-expired timed exam, so the screen auto-submits as soon as it
/// loads — the exact path that can get stuck when submission fails.
SessionSnapshot _expiredSession() {
  final now = DateTime.now();
  return SessionSnapshot(
    id: _sessionId,
    questions: [_question('expiry-q1')],
    currentIndex: 0,
    answers: const {},
    status: 'in_progress',
    startedAt: now.subtract(const Duration(minutes: 21)),
    mode: SessionMode.timedMock,
    deadlineAt: now.subtract(const Duration(minutes: 1)),
  );
}

final _db = AppDatabase.forTesting(NativeDatabase.memory());

class _FaultyRepository extends StudyRepository {
  _FaultyRepository(this.session) : super(_db);

  final SessionSnapshot session;

  /// 1-based [loadSession] call indices that should throw.
  final Set<int> failLoadSessionCalls = {};

  /// When true, [completeSession] throws without writing anything.
  bool failCompleteSession = false;

  /// When true, [completeSession] marks the session completed and *then*
  /// throws, simulating a write that landed before a later step failed.
  bool completeWritesThenThrows = false;

  int loadSessionCalls = 0;
  int completionCount = 0;
  int savedAnswerCount = 0;
  bool _completed = false;

  @override
  Future<SessionSnapshot?> loadSession(String sessionId) async {
    loadSessionCalls++;
    if (failLoadSessionCalls.contains(loadSessionCalls)) {
      throw StateError('loadSession fault #$loadSessionCalls');
    }
    if (sessionId != session.id) return null;
    if (_completed) {
      return SessionSnapshot(
        id: session.id,
        questions: session.questions,
        currentIndex: session.currentIndex,
        answers: session.answers,
        status: 'completed',
        startedAt: session.startedAt,
        mode: session.mode,
        deadlineAt: session.deadlineAt,
      );
    }
    return session;
  }

  @override
  Future<void> completeSession(String sessionId) async {
    if (failCompleteSession) {
      throw StateError('completeSession fault');
    }
    _completed = true;
    completionCount++;
    if (completeWritesThenThrows) {
      throw StateError('completeSession wrote then threw');
    }
  }

  @override
  Future<void> saveAnswer({
    required String sessionId,
    required String questionId,
    required String? optionId,
  }) async {
    savedAnswerCount++;
  }
}

Future<void> _pumpUntil(WidgetTester tester, Finder finder) async {
  for (var attempt = 0; attempt < 40 && finder.evaluate().isEmpty; attempt++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(finder, findsOneWidget);
}

void main() {
  testWidgets('a failing time calculation recovers and offers a retry', (
    tester,
  ) async {
    final repository = _FaultyRepository(_expiredSession())
      // Call 1 is the initial load; call 2 fails inside _calculateTimeUsed.
      ..failLoadSessionCalls.add(2);

    await tester.pumpWidget(
      MaterialApp(
        home: MockExamScreen(repository: repository, sessionId: _sessionId),
      ),
    );

    // The failure surfaces as feedback instead of a stuck "Submitting…".
    await _pumpUntil(
      tester,
      find.text('Your exam could not be submitted. Your answers are saved.'),
    );
    expect(repository.completionCount, 0);
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Submit'))
          .onPressed,
      isNotNull,
    );

    // After expiry further answers must be refused.
    await tester.tap(find.text('2'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(repository.savedAnswerCount, 0);

    // Retry succeeds and shows results exactly once.
    repository.failLoadSessionCalls.clear();
    await tester.tap(find.text('Retry'));
    await _pumpUntil(tester, find.byType(MockResultsScreen));
    expect(repository.completionCount, 1);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a failing completion recovers and can be retried', (
    tester,
  ) async {
    final repository = _FaultyRepository(_expiredSession())
      ..failCompleteSession = true;

    await tester.pumpWidget(
      MaterialApp(
        home: MockExamScreen(repository: repository, sessionId: _sessionId),
      ),
    );

    await _pumpUntil(
      tester,
      find.text('Your exam could not be submitted. Your answers are saved.'),
    );
    expect(repository.completionCount, 0);

    repository.failCompleteSession = false;
    await tester.tap(find.text('Retry'));
    await _pumpUntil(tester, find.byType(MockResultsScreen));
    expect(repository.completionCount, 1);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('an already-completed exam skips a duplicate submission', (
    tester,
  ) async {
    final repository = _FaultyRepository(_expiredSession())
      ..completeWritesThenThrows = true;

    await tester.pumpWidget(
      MaterialApp(
        home: MockExamScreen(repository: repository, sessionId: _sessionId),
      ),
    );

    // The write landed, so recovery goes straight to results without offering
    // a retry and without completing a second time.
    await _pumpUntil(tester, find.byType(MockResultsScreen));
    expect(repository.completionCount, 1);
    expect(find.text('Retry'), findsNothing);

    await tester.pump(const Duration(seconds: 1));
    expect(repository.completionCount, 1);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
