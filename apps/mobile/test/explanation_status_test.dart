import 'package:flutter_test/flutter_test.dart';
import 'package:prepahead_mobile/models/explanation_status.dart';

void main() {
  group('classifyExplanation', () {
    test('marks placeholder text as needsReview', () {
      final status = classifyExplanation(
        explanation: 'Answer verified from the question and options.',
        correctOptionId: 'A',
        optionIds: const ['A', 'B', 'C', 'D'],
      );
      expect(status, ExplanationStatus.needsReview);
    });

    test('marks uppercase placeholder as needsReview', () {
      final status = classifyExplanation(
        explanation: 'ANSWER VERIFIED FROM THE QUESTION AND OPTIONS.',
        correctOptionId: 'A',
        optionIds: const ['A', 'B', 'C', 'D'],
      );
      expect(status, ExplanationStatus.needsReview);
    });

    test('marks placeholder with trailing punctuation as needsReview', () {
      final status = classifyExplanation(
        explanation: 'Answer verified from the question and options!!!',
        correctOptionId: 'A',
        optionIds: const ['A', 'B', 'C', 'D'],
      );
      expect(status, ExplanationStatus.needsReview);
    });

    test('marks review-carefully placeholder as needsReview', () {
      final status = classifyExplanation(
        explanation:
            'Review the question and the selected correct option carefully.',
        correctOptionId: 'A',
        optionIds: const ['A', 'B', 'C', 'D'],
      );
      expect(status, ExplanationStatus.needsReview);
    });

    test('marks empty explanation as missing', () {
      final status = classifyExplanation(
        explanation: '   ',
        correctOptionId: 'A',
        optionIds: const ['A', 'B', 'C', 'D'],
      );
      expect(status, ExplanationStatus.missing);
    });

    test('marks empty correctOptionId as missing', () {
      final status = classifyExplanation(
        explanation:
            'Force is measured in Newtons, which is the SI unit of force.',
        correctOptionId: '',
        optionIds: const ['A', 'B', 'C', 'D'],
      );
      expect(status, ExplanationStatus.missing);
    });

    test('marks wrong correctOptionId as conflicting', () {
      final status = classifyExplanation(
        explanation: 'Force is measured in Newtons (N).',
        correctOptionId: 'Z',
        optionIds: const ['A', 'B', 'C', 'D'],
      );
      expect(status, ExplanationStatus.conflicting);
    });

    test('marks correct id with empty option list as conflicting', () {
      final status = classifyExplanation(
        explanation:
            'Force is measured in Newtons, which is the SI unit of force.',
        correctOptionId: 'A',
        optionIds: const [],
      );
      expect(status, ExplanationStatus.conflicting);
    });

    test('accepts substantive non-placeholder text as substantive', () {
      final status = classifyExplanation(
        explanation:
            'Bacteria are prokaryotes because their DNA is not enclosed by a nuclear membrane.',
        correctOptionId: 'B',
        optionIds: const ['A', 'B', 'C', 'D'],
      );
      expect(status, ExplanationStatus.substantive);
    });

    test('short non-placeholder still needs review', () {
      final status = classifyExplanation(
        explanation: 'Too short to teach.',
        correctOptionId: 'A',
        optionIds: const ['A', 'B', 'C', 'D'],
      );
      expect(status, ExplanationStatus.needsReview);
    });

    test('label for substantive does not claim verified educational accuracy', () {
      expect(
        ExplanationStatus.substantive.label,
        'Substantive – requires validation',
      );
      expect(
        ExplanationStatus.substantive.detail.toLowerCase().contains(
              'not been checked',
            ) ||
            ExplanationStatus.substantive.detail.toLowerCase().contains(
              'provisional',
            ),
        isTrue,
      );
    });
  });
}
