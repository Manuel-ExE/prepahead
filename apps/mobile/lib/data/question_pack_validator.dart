import 'dart:convert';

import '../models/study_models.dart';

List<StudyQuestion> parseQuestionPack(String source) {
  final dynamic decoded;
  try {
    decoded = jsonDecode(source);
  } on FormatException catch (error) {
    throw FormatException('Question pack is not valid JSON: ${error.message}');
  }
  if (decoded is! List || decoded.isEmpty) {
    throw const FormatException(
      'Question pack must be a non-empty JSON array.',
    );
  }

  final seenIds = <String>{};
  final questions = <StudyQuestion>[];
  for (var index = 0; index < decoded.length; index++) {
    final raw = decoded[index];
    final label = 'Question ${index + 1}';
    if (raw is! Map<String, dynamic>) {
      throw FormatException('$label must be an object.');
    }
    String requiredText(String key) {
      final value = raw[key];
      if (value is! String || value.trim().isEmpty) {
        throw FormatException('$label is missing $key.');
      }
      return value.trim();
    }

    final id = requiredText('id');
    if (!seenIds.add(id)) throw FormatException('Duplicate question id: $id.');
    if (raw['exam'] != 'JAMB_UTME') {
      throw FormatException('$label has an unsupported exam.');
    }
    if (raw['questionType'] != 'single_choice') {
      throw FormatException('$label has an unsupported question type.');
    }
    if (raw['schemaVersion'] != 1 && raw['schemaVersion'] != 2) {
      throw FormatException('$label has an unsupported schema version.');
    }
    final schemaVersion = raw['schemaVersion'] as int;
    final subjectId = requiredText('subjectId');
    final topic = requiredText('topic');
    final prompt = requiredText('questionText');
    final explanation = requiredText('explanation');
    final sourceLabel = requiredText('source');
    final licenseLabel = requiredText('license');

    final rawOptions = raw['options'];
    if (rawOptions is! List || rawOptions.length != 4) {
      throw FormatException(
        '$label must have exactly four multiple-choice options.',
      );
    }
    final options = <QuestionOption>[];
    final optionIds = <String>{};
    for (final item in rawOptions) {
      if (item is! Map<String, dynamic> ||
          item['id'] is! String ||
          item['text'] is! String) {
        throw FormatException('$label contains an invalid option.');
      }
      final optionId = (item['id'] as String).trim();
      final optionText = (item['text'] as String).trim();
      if (optionId.isEmpty || optionText.isEmpty || !optionIds.add(optionId)) {
        throw FormatException('$label contains an empty or duplicate option.');
      }
      options.add(QuestionOption(id: optionId, text: optionText));
    }
    final correctOptionId = requiredText('correctOptionId');
    if (!optionIds.contains(correctOptionId)) {
      throw FormatException(
        '$label correctOptionId does not match any option.',
      );
    }
    questions.add(
      StudyQuestion(
        id: id,
        subjectId: subjectId,
        topic: topic,
        prompt: prompt,
        options: List.unmodifiable(options),
        correctOptionId: correctOptionId,
        explanation: explanation,
        sourceLabel: '$sourceLabel ($licenseLabel)',
        topicId: (raw['topicId'] as String?)?.trim(),
        mappingStatus:
            (raw['mappingStatus'] as String?) ??
            (schemaVersion == 1 ? 'legacy' : 'unmapped'),
        mappingConfidence: (raw['mappingConfidence'] as num?)?.toDouble() ?? 0,
        sourceStatus: (raw['sourceStatus'] as String?) ?? 'unverified',
        mappingReviewStatus:
            (raw['mappingReviewStatus'] as String?) ??
            ((raw['mappingStatus'] as String?) == 'verified'
                ? 'approved'
                : 'pending'),
        mappingReviewedBy: (raw['mappingReviewedBy'] as String?)?.trim(),
        mappingReviewedAt: (raw['mappingReviewedAt'] as String?)?.trim(),
      ),
    );
  }
  return List.unmodifiable(questions);
}
