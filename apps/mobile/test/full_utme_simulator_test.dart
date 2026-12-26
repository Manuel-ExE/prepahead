import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prepahead_mobile/data/database.dart';
import 'package:prepahead_mobile/data/study_repository.dart';
import 'package:prepahead_mobile/features/full_utme_setup_screen.dart';
import 'package:prepahead_mobile/features/mock_exam_screen.dart';
import 'package:prepahead_mobile/models/study_models.dart';

StudyQuestion _question(String id, String subjectId) => StudyQuestion(
  id: id,
  subjectId: subjectId,
  topic: 'Core',
  prompt: 'Question $id',
  options: const [
    QuestionOption(id: 'A', text: 'One'),
    QuestionOption(id: 'B', text: 'Two'),
    QuestionOption(id: 'C', text: 'Three'),
    QuestionOption(id: 'D', text: 'Four'),
  ],
  correctOptionId: 'B',
  explanation: 'Explanation for $id.',
  sourceLabel: 'Original demonstration content',
);

/// Seeds the exact UTME structure: 60 Use of English plus three optional
/// subjects with 40 questions each.
List<StudyQuestion> _utmePack({
  String optionalA = 'mathematics',
  String optionalB = 'physics',
  String optionalC = 'chemistry',
}) => [
  for (var i = 0; i < 60; i++) _question('eng-$i', 'use-of-english'),
  for (var i = 0; i < 40; i++) _question('$optionalA-$i', optionalA),
  for (var i = 0; i < 40; i++) _question('$optionalB-$i', optionalB),
  for (var i = 0; i < 40; i++) _question('$optionalC-$i', optionalC),
];

void main() {
  group('jambUtmeQuotas', () {
    test('builds the official 60 + 40 x 3 structure', () {
      final quotas = jambUtmeQuotas(['mathematics', 'physics', 'chemistry']);

      expect(quotas, {
        'use-of-english': 60,
        'mathematics': 40,
        'physics': 40,
        'chemistry': 40,
      });
      expect(
        quotas.values.fold<int>(0, (sum, value) => sum + value),
        jambUtmeTotalQuestions,
      );
      expect(jambUtmeTotalQuestions, 180);
      expect(jambUtmeDuration, const Duration(minutes: 120));
    });

    test('rejects anything other than three optional subjects', () {
      expect(
        () => jambUtmeQuotas(['mathematics', 'physics']),
        throwsArgumentError,
      );
      expect(
        () =>
            jambUtmeQuotas(['mathematics', 'physics', 'chemistry', 'biology']),
        throwsArgumentError,
      );
    });

    test('rejects duplicate subjects and the compulsory English paper', () {
      expect(
        () => jambUtmeQuotas(['mathematics', 'mathematics', 'physics']),
        throwsArgumentError,
      );
      expect(
        () => jambUtmeQuotas(['use-of-english', 'physics', 'chemistry']),
        throwsArgumentError,
      );
    });
  });

  group('full UTME sitting', () {
    test('draws exactly 180 questions with a 120-minute deadline', () async {
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      try {
        final repository = StudyRepository(database);
        await repository.syncBundledQuestions(_utmePack());

        final session = await repository.startSession(
          subjectQuotas: jambUtmeQuotas([
            'mathematics',
            'physics',
            'chemistry',
          ]),
          mode: SessionMode.timedMock,
          timeLimit: jambUtmeDuration,
        );

        expect(session.questions, hasLength(jambUtmeTotalQuestions));
        final counts = <String, int>{};
        for (final question in session.questions) {
          counts[question.subjectId] = (counts[question.subjectId] ?? 0) + 1;
        }
        expect(counts['use-of-english'], jambUtmeEnglishQuestions);
        expect(counts['mathematics'], jambUtmeOptionalSubjectQuestions);
        expect(counts['physics'], jambUtmeOptionalSubjectQuestions);
        expect(counts['chemistry'], jambUtmeOptionalSubjectQuestions);
        expect(session.mode, SessionMode.timedMock);
        expect(
          session.deadlineAt!.difference(session.startedAt),
          const Duration(minutes: 120),
        );
      } finally {
        await database.close();
      }
    });

    testWidgets('setup screen starts a 180-question timed mock', (
      tester,
    ) async {
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      final repository = StudyRepository(database);
      await repository.syncBundledQuestions(_utmePack());

      await tester.pumpWidget(
        MaterialApp(home: FullUtmeSetupScreen(repository: repository)),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.textContaining('Mathematics (40/40 eligible)'));
      await tester.tap(find.textContaining('Physics (40/40 eligible)'));
      await tester.tap(find.textContaining('Chemistry (40/40 eligible)'));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(find.text('Start full UTME'), 200);
      await tester.tap(find.text('Start full UTME'));
      await tester.pumpAndSettle();

      expect(find.byType(MockExamScreen), findsOneWidget);
      final active = await repository.findActiveSession();
      expect(active, isNotNull);
      expect(active!.mode, SessionMode.timedMock);
      expect(active.questions, hasLength(jambUtmeTotalQuestions));
      expect(active.deadlineAt, isNotNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await database.close();
    });
  });
}
