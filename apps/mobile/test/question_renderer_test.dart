import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prepahead_mobile/widgets/question_renderer.dart';

const _passageQuestion =
    'Read the passage and answer the question.\n\n'
    'When the caretaker noticed that many market traders could not visit the '
    'community reading room during the week, she began opening it on Saturday '
    'mornings. Attendance soon increased, and local children started coming '
    'with their parents.\n\n'
    'Why did the caretaker begin opening the reading room on Saturdays?';

void main() {
  group('splitQuestionContent', () {
    test('recovers an inline comprehension passage', () {
      final content = splitQuestionContent(_passageQuestion);
      expect(content.hasPassage, isTrue);
      expect(content.instruction, contains('Read the passage'));
      expect(content.passage, contains('market traders'));
      expect(
        content.question,
        'Why did the caretaker begin opening the reading room on Saturdays?',
      );
    });

    test('leaves an ordinary question untouched', () {
      final content = splitQuestionContent('What is 2 + 2?');
      expect(content.hasPassage, isFalse);
      expect(content.question, 'What is 2 + 2?');
    });
  });

  group('formatQuestionMath', () {
    test('converts unambiguous caret exponents to superscripts', () {
      expect(formatQuestionMath('x^2 + y^3'), 'x² + y³');
      expect(formatQuestionMath('r^2'), 'r²');
      expect(formatQuestionMath('16^(3/4) × 8^(2/3)'), '16³⁄⁴ × 8²⁄³');
      expect(formatQuestionMath('x^(-2)'), 'x⁻²');
      expect(formatQuestionMath('x^(a+b)'), 'x^(a+b)');
    });

    test('never guesses at ambiguous plain forms', () {
      expect(formatQuestionMath('cm3 and x2'), 'cm3 and x2');
      expect(formatQuestionMath('2x'), '2x');
    });
  });

  group('buildQuestionSpans', () {
    test('turns **word** into a marked span with no literal asterisks', () {
      final spans = buildQuestionSpans('to **mitigate** the noise');
      final plain = spans.map((span) => (span as TextSpan).text).join();
      expect(plain, 'to mitigate the noise');
      expect(plain.contains('*'), isFalse);
      final marked = spans.cast<TextSpan>().firstWhere(
        (span) => span.text == 'mitigate',
      );
      expect(marked.style?.fontWeight, FontWeight.w800);
      expect(marked.style?.decoration, TextDecoration.underline);
    });
  });

  group('QuestionText widget', () {
    testWidgets('renders a passage card and the question separately', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: QuestionText(text: _passageQuestion)),
        ),
      );
      expect(find.text('PASSAGE'), findsOneWidget);
      expect(find.textContaining('market traders'), findsOneWidget);
      expect(
        find.textContaining(
          'Why did the caretaker begin opening the reading room on Saturdays?',
        ),
        findsOneWidget,
      );
    });

    testWidgets('renders a target word without literal asterisks', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: QuestionText(
              text: 'Choose the word closest in meaning to **mitigate**.',
            ),
          ),
        ),
      );
      expect(find.textContaining('mitigate'), findsOneWidget);
      expect(find.textContaining('**'), findsNothing);
    });

    testWidgets('renders powers in both prompts and answer options', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                QuestionText(text: 'Evaluate 16^(3/4) × 8^(2/3).'),
                QuestionOptionText(text: 'x^2 + y^3'),
              ],
            ),
          ),
        ),
      );

      expect(find.textContaining('16³⁄⁴ × 8²⁄³'), findsOneWidget);
      expect(find.textContaining('x² + y³'), findsOneWidget);
      expect(find.textContaining('^'), findsNothing);
    });
  });
}
