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

    test('marks empty explanation as missing', () {
      final status = classifyExplanation(
        explanation: '   ',
        correctOptionId: 'A',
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

    test('accepts substantive non-placeholder text as verified', () {
      final status = classifyExplanation(
        explanation:
            'Bacteria are prokaryotes because their DNA is not enclosed by a nuclear membrane.',
        correctOptionId: 'B',
        optionIds: const ['A', 'B', 'C', 'D'],
      );
      expect(status, ExplanationStatus.verified);
    });

    test('short non-placeholder still needs review', () {
      final status = classifyExplanation(
        explanation: 'Too short to teach.',
        correctOptionId: 'A',
        optionIds: const ['A', 'B', 'C', 'D'],
      );
      expect(status, ExplanationStatus.needsReview);
    });
  });
}
