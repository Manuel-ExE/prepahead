/// Read-only classification of a question's explanation quality.
/// Does not invent or rewrite educational content.
///
/// Important: [ExplanationStatus.substantive] only means non-placeholder text
/// of reasonable length is present. It is **not** a claim of educational
/// accuracy. Reserve true "verified" status for human / source-checked content.
enum ExplanationStatus {
  /// Non-placeholder text of reasonable length is present.
  /// Still requires subject-matter validation before teaching use.
  substantive,

  /// Placeholder, generic, or too short to be educationally useful.
  needsReview,

  /// Empty explanation or missing correct option mapping.
  missing,

  /// correctOptionId is not among the listed options.
  conflicting,
}

extension ExplanationStatusLabels on ExplanationStatus {
  String get label => switch (this) {
    ExplanationStatus.substantive => 'Substantive – requires validation',
    ExplanationStatus.needsReview => 'Needs review',
    ExplanationStatus.missing => 'Missing explanation',
    ExplanationStatus.conflicting => 'Conflicting answer data',
  };

  String get detail => switch (this) {
    ExplanationStatus.substantive =>
      'This explanation has real text from the pack, but it has not been checked against reliable educational sources. Treat it as provisional until reviewed.',
    ExplanationStatus.needsReview =>
      'The pack explanation is a placeholder or too brief. Content team review is needed before treating it as teaching material.',
    ExplanationStatus.missing =>
      'No explanation is stored for this question.',
    ExplanationStatus.conflicting =>
      'The recorded correct option does not match the listed options.',
  };
}

/// Shared rules with docs/EXPLANATION_COMPLETENESS_AUDIT.md.
ExplanationStatus classifyExplanation({
  required String explanation,
  required String correctOptionId,
  required Iterable<String> optionIds,
}) {
  final exp = explanation.trim();
  final correct = correctOptionId.trim();
  final ids = optionIds.toSet();

  if (correct.isEmpty) return ExplanationStatus.missing;
  if (!ids.contains(correct)) return ExplanationStatus.conflicting;
  if (exp.isEmpty) return ExplanationStatus.missing;

  final lower = exp.toLowerCase();
  const placeholders = <String>[
    'answer verified from the question and options',
    'review the question and the selected correct option carefully',
    'answer verified from the question',
  ];
  for (final p in placeholders) {
    if (lower.contains(p)) return ExplanationStatus.needsReview;
  }
  if (exp.length < 40) return ExplanationStatus.needsReview;
  return ExplanationStatus.substantive;
}
