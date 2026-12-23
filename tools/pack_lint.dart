import 'dart:convert';
import 'dart:io';

/// Pack lint for PrepAhead question packs.
///
/// Run from the repository root:
///   dart run tools/pack_lint.dart [--pack path] [--syllabus path]
///
/// Enforces the same rules as the in-app validator, plus repository-level rules
/// the app cannot check: syllabus topic registry membership, duplicate prompts,
/// and a coverage report per subject and topic. Exits non-zero on any error.

/// Normalizes free text for comparison: collapses whitespace, trims, lowercases.
String normalizeText(String text) =>
    text.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();

/// Signature of a question's option set.
///
/// Ignores option lettering (the A/B/C/D ids) and ordering, and
/// deduplicates repeated texts, so ["A","B","A"] and ["B","A","B"] both
/// become ["a","b"]. Two questions share an option set only when these
/// signatures are equal.
List<String> optionSetSignature(List<dynamic> rawOptions) {
  final texts = <String>{};
  for (final raw in rawOptions) {
    final text = (raw is Map<String, dynamic> ? raw['text'] : null);
    if (text is String && text.trim().isNotEmpty) {
      texts.add(normalizeText(text));
    }
  }
  final signature = texts.toList()..sort();
  return signature;
}

bool _signaturesEqual(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

class _PromptEntry {
  final String questionLabel;
  final List<String> optionSet;
  _PromptEntry(this.questionLabel, this.optionSet);
}

void main(List<String> arguments) {
  var packPath = 'content/sample-questions/questions.json';
  var syllabusPath = 'content/syllabus.json';
  for (var i = 0; i < arguments.length; i++) {
    final arg = arguments[i];
    if (arg == '--pack' && i + 1 < arguments.length) {
      packPath = arguments[++i];
    } else if (arg == '--syllabus' && i + 1 < arguments.length) {
      syllabusPath = arguments[++i];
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
  final subjectsByTopic = <String, Set<String>>{};
  final subjectNames = <String>{};
  final topicCounts = <String, int>{};
  for (final rawSubject in syllabus['subjects'] as List<dynamic>) {
    final subject = rawSubject as Map<String, dynamic>;
    final subjectId = subject['id'] as String;
    subjectNames.add(subjectId.toLowerCase());
    final topics = <String>{};
    for (final rawTopic in subject['topics'] as List<dynamic>) {
      final topic = rawTopic as Map<String, dynamic>;
      final topicName = topic['name'] as String;
      topics.add(topicName.toLowerCase());
      topicCounts['$subjectId/$topicName'] = 0;
    }
    subjectsByTopic[subjectId.toLowerCase()] = topics;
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
  final seenPrompts = <String, List<_PromptEntry>>{};
  final unresolvedTopics = <String, int>{};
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
    if (id.isNotEmpty && !seenIds.add(id)) {
      errors.add('Duplicate question id: $id.');
    }
    final subjectId = requiredText('subjectId').toLowerCase();
    if (subjectId.isNotEmpty) {
      if (!subjectNames.contains(subjectId)) {
        errors.add('$label ($id) uses unknown subject: $subjectId.');
      }
      final topic = requiredText('topic');
      if (topic.isNotEmpty &&
          subjectsByTopic[subjectId]?.contains(topic.toLowerCase()) != true) {
        // Not in the syllabus registry. Reported separately as an unresolved
        // mapping instead of failing the pack: topic labels come from the
        // original question bank and must not be remapped by guesswork here.
        final key = '$subjectId/$topic';
        unresolvedTopics[key] = (unresolvedTopics[key] ?? 0) + 1;
      } else if (topic.isNotEmpty) {
        for (final entry in topicCounts.keys.toList()) {
          if (entry.toLowerCase() == '$subjectId/${topic.toLowerCase()}') {
            topicCounts[entry] = (topicCounts[entry] ?? 0) + 1;
          }
        }
      }
    }
    if (raw['exam'] != 'JAMB_UTME') {
      errors.add('$label ($id) has an unsupported exam.');
    }
    if (raw['questionType'] != 'single_choice') {
      errors.add('$label ($id) has an unsupported question type.');
    }
    if (raw['schemaVersion'] != 1) {
      errors.add('$label ($id) has an unsupported schema version.');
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
      if (correctOptionId.isNotEmpty &&
          !optionIds.contains(correctOptionId)) {
        errors.add('$label ($id) correctOptionId does not match any option.');
      }
    }

    final prompt = requiredText('questionText');
    if (prompt.isNotEmpty) {
      final normalized = normalizeText(prompt);
      final signature =
          rawOptions is List ? optionSetSignature(rawOptions) : <String>[];
      final previous = seenPrompts[normalized];
      if (previous != null) {
        _PromptEntry? match;
        for (final entry in previous) {
          if (_signaturesEqual(entry.optionSet, signature)) {
            match = entry;
            break;
          }
        }
        final otherId = id.isEmpty ? label : id;
        if (match != null) {
          errors.add('$label ($id) duplicates the prompt and option set of '
              'question ${match.questionLabel}.');
        } else {
          warnings.add('$label ($id) reuses the prompt of question '
              '${previous.first.questionLabel} with a different option set.');
          seenPrompts[normalized]!.add(_PromptEntry(otherId, signature));
        }
      } else {
        seenPrompts[normalized] = [_PromptEntry(id.isEmpty ? label : id, signature)];
      }
    }
  }

  // Coverage report.
  stdout.writeln('Pack: $packPath');
  stdout.writeln('Questions: ${decoded.length}');
  for (final subject in subjectsByTopic.keys) {
    final total =
        topicCounts.entries.where((e) => e.key.startsWith('$subject/')).length;
    final covered = topicCounts.entries
        .where((e) => e.key.startsWith('$subject/') && e.value > 0)
        .length;
    final questions = topicCounts.entries
        .where((e) => e.key.startsWith('$subject/'))
        .fold<int>(0, (sum, e) => sum + e.value);
    stdout.writeln(
        '$subject: $questions questions, $covered/$total topics covered');
  }

  if (unresolvedTopics.isNotEmpty) {
    stdout.writeln('');
    stdout.writeln(
        'Unresolved topic mappings (${unresolvedTopics.length}), not in the '
        'syllabus registry:');
    final keys = unresolvedTopics.keys.toList()..sort();
    for (final key in keys) {
      stdout.writeln(
          ' - $key: ${unresolvedTopics[key]} question(s); needs a verified '
          'syllabus mapping before it can be classified.');
    }
  }

  if (warnings.isNotEmpty) {
    stdout.writeln('');
    stdout.writeln('Pack lint warnings:');
    for (final warning in warnings) {
      stdout.writeln(' - $warning');
    }
  }

  if (errors.isNotEmpty) {
    stderr.writeln('');
    stderr.writeln('Pack lint failed with ${errors.length} error(s):');
    for (final error in errors) {
      stderr.writeln(' - $error');
    }
    exit(1);
  }
  final warningCount = warnings.length + unresolvedTopics.length;
  final status = warningCount > 0
      ? 'with $warningCount warning(s)'
      : 'passed.';
  stdout.writeln('Pack lint $status');
}
