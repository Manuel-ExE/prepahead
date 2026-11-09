import 'dart:convert';
import 'dart:io';

/// Pack lint for PrepAhead question packs.
///
/// This linter separates structural validity from content verification. A pack
/// can be structurally valid while still containing suggested, ambiguous, or
/// unverified questions. A release pack must contain verified topic mappings.
///
/// Run from the repository root:
///   dart run tools/pack_lint.dart [--pack path] [--syllabus path]
///     [--require-verified]

void main(List<String> arguments) {
  var packPath = 'content/sample-questions/questions.json';
  var syllabusPath = 'content/syllabus.json';
  var requireVerified = false;
  for (var i = 0; i < arguments.length; i++) {
    final arg = arguments[i];
    if (arg == '--pack' && i + 1 < arguments.length) {
      packPath = arguments[++i];
    } else if (arg == '--syllabus' && i + 1 < arguments.length) {
      syllabusPath = arguments[++i];
    } else if (arg == '--require-verified') {
      requireVerified = true;
    } else {
      stderr.writeln('Unknown argument: $arg');
      exit(2);
    }
  }

  final errors = <String>[];
  final warnings = <String>[];
  final syllabusFile = File(syllabusPath);
  if (!syllabusFile.existsSync()) {
    stderr.writeln('Syllabus file not found: $syllabusPath');
    exit(2);
  }
  final syllabus =
      jsonDecode(syllabusFile.readAsStringSync()) as Map<String, dynamic>;
  final subjectsByTopicId = <String, Set<String>>{};
  final subjectNames = <String>{};
  for (final rawSubject in syllabus['subjects'] as List<dynamic>) {
    final subject = rawSubject as Map<String, dynamic>;
    final subjectId = subject['id'] as String;
    subjectNames.add(subjectId.toLowerCase());
    subjectsByTopicId[subjectId.toLowerCase()] = {
      for (final rawTopic in subject['topics'] as List<dynamic>)
        (rawTopic as Map<String, dynamic>)['id'] as String,
    };
  }

  final packFile = File(packPath);
  if (!packFile.existsSync()) {
    stderr.writeln('Question pack not found: $packPath');
    exit(2);
  }
  final dynamic decoded;
  try {
    decoded = jsonDecode(packFile.readAsStringSync());
  } on FormatException catch (error) {
    stderr.writeln('Question pack is not valid JSON: ${error.message}');
    exit(1);
  }
  if (decoded is! List || decoded.isEmpty) {
    stderr.writeln('Question pack must be a non-empty JSON array.');
    exit(1);
  }

  final seenIds = <String>{};
  final seenPrompts = <String, String>{};
  final mappingCounts = <String, int>{
    'verified': 0,
    'suggested': 0,
    'ambiguous': 0,
    'unmapped': 0,
    'rejected': 0,
  };
  var withExamYear = 0;
  var invalidTopicIds = 0;
  var missingSubjects = 0;
  var provenanceVerified = 0;
  var provenanceUnverified = 0;
  var missingSourceEvidence = 0;

  for (var index = 0; index < decoded.length; index++) {
    final raw = decoded[index];
    final label = 'Question ${index + 1}';
    if (raw is! Map<String, dynamic>) {
      errors.add('$label must be an object.');
      continue;
    }
    String requiredText(String key) {
      final value = raw[key];
      if (value is! String || value.trim().isEmpty) {
        errors.add('$label is missing $key.');
        return '';
      }
      return value.trim();
    }

    final id = requiredText('id');
    if (id.isNotEmpty && !seenIds.add(id))
      errors.add('Duplicate question id: $id.');
    final subjectId = requiredText('subjectId').toLowerCase();
    if (subjectId.isEmpty) {
      missingSubjects++;
    } else if (!subjectNames.contains(subjectId)) {
      errors.add('$label ($id) uses unknown subject: $subjectId.');
    }

    final schemaVersion = raw['schemaVersion'];
    if (schemaVersion != 1 && schemaVersion != 2) {
      errors.add('$label ($id) has an unsupported schema version.');
    }
    if (raw['exam'] != 'JAMB_UTME')
      errors.add('$label ($id) has an unsupported exam.');
    if (raw['questionType'] != 'single_choice') {
      errors.add('$label ($id) has an unsupported question type.');
    }
    if (raw['examYear'] is int) withExamYear++;

    final topicId = raw['topicId'];
    final status =
        (raw['mappingStatus'] as String?) ??
        (topicId is String && topicId.trim().isNotEmpty
            ? 'suggested'
            : 'unmapped');
    if (!mappingCounts.containsKey(status)) {
      errors.add('$label ($id) has unsupported mappingStatus "$status".');
    } else {
      mappingCounts[status] = mappingCounts[status]! + 1;
    }
    if (topicId is String && topicId.trim().isNotEmpty) {
      if (subjectsByTopicId[subjectId]?.contains(topicId.trim()) != true) {
        invalidTopicIds++;
        errors.add(
          '$label ($id) topicId "$topicId" is not in the syllabus registry for $subjectId.',
        );
      }
    }
    if (schemaVersion == 1 && raw['topic'] is String) {
      final legacyTopic = (raw['topic'] as String).trim().toLowerCase();
      if (legacyTopic.startsWith('jamb ') ||
          legacyTopic == 'unspecified year' ||
          legacyTopic == 'syllabus practice') {
        warnings.add(
          '$label ($id) uses an examination-year/legacy value as topic; it is unmapped.',
        );
      }
    }

    final sourceStatus = (raw['sourceStatus'] as String?) ?? 'unverified';
    if (sourceStatus == 'verified') {
      provenanceVerified++;
    } else {
      provenanceUnverified++;
    }
    if (raw['sourceEvidence'] == null ||
        (raw['sourceEvidence'] is String &&
            (raw['sourceEvidence'] as String).trim().isEmpty)) {
      missingSourceEvidence++;
    }

    requiredText('questionText');
    requiredText('explanation');
    requiredText('source');
    requiredText('license');
    final rawOptions = raw['options'];
    if (rawOptions is! List || rawOptions.length != 4) {
      errors.add('$label ($id) must have exactly four options.');
    } else {
      final optionIds = <String>{};
      for (final item in rawOptions) {
        if (item is! Map<String, dynamic> ||
            item['id'] is! String ||
            item['text'] is! String) {
          errors.add('$label ($id) contains an invalid option.');
          continue;
        }
        final optionId = (item['id'] as String).trim();
        final optionText = (item['text'] as String).trim();
        if (optionId.isEmpty ||
            optionText.isEmpty ||
            !optionIds.add(optionId)) {
          errors.add('$label ($id) contains an empty or duplicate option.');
        }
      }
      final correctOptionId = requiredText('correctOptionId');
      if (correctOptionId.isNotEmpty && !optionIds.contains(correctOptionId)) {
        errors.add('$label ($id) correctOptionId does not match any option.');
      }
    }

    final prompt = requiredText('questionText');
    if (prompt.isNotEmpty) {
      final normalized = prompt
          .toLowerCase()
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
      final promptKey = '$subjectId|$normalized';
      if (seenPrompts.containsKey(promptKey)) {
        errors.add(
          '$label ($id) duplicates the prompt of question ${seenPrompts[promptKey]}.',
        );
      } else {
        seenPrompts[promptKey] = id.isEmpty ? label : id;
      }
    }
  }

  stdout.writeln('Pack: $packPath');
  stdout.writeln('Questions: ${decoded.length}');
  stdout.writeln('Questions with examination years: $withExamYear');
  stdout.writeln(
    'Valid canonical topic mappings: ${mappingCounts['verified']! + mappingCounts['suggested']!}',
  );
  stdout.writeln('Verified mappings: ${mappingCounts['verified']}');
  stdout.writeln('Suggested mappings: ${mappingCounts['suggested']}');
  stdout.writeln('Ambiguous mappings: ${mappingCounts['ambiguous']}');
  stdout.writeln('Unmapped questions: ${mappingCounts['unmapped']}');
  stdout.writeln('Rejected mappings: ${mappingCounts['rejected']}');
  stdout.writeln('Invalid topic IDs: $invalidTopicIds');
  stdout.writeln('Missing subject IDs: $missingSubjects');
  stdout.writeln('Provenance-verified questions: $provenanceVerified');
  stdout.writeln('Provenance-unverified questions: $provenanceUnverified');
  stdout.writeln('Missing source evidence: $missingSourceEvidence');

  if (warnings.isNotEmpty) {
    stderr.writeln(
      'Warnings: ${warnings.length} legacy/year-only classification(s) detected.',
    );
  }
  if (errors.isNotEmpty ||
      (requireVerified && mappingCounts['verified'] != decoded.length)) {
    stderr.writeln(
      'Pack lint failed: structural validity and content verification are separate.',
    );
    if (requireVerified && mappingCounts['verified'] != decoded.length) {
      stderr.writeln(
        'Release packs require every question to have a verified canonical topic mapping.',
      );
    }
    if (errors.isNotEmpty)
      stderr.writeln('Structural errors: ${errors.length}');
    exit(1);
  }
  stdout.writeln(
    requireVerified
        ? 'Pack lint passed with verified mappings and provenance fields.'
        : 'Pack audit passed structurally; mapping statuses remain review-gated.',
  );
}
