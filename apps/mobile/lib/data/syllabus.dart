import 'dart:convert';

/// Parsed view of the canonical JAMB UTME syllabus registry
/// (content/syllabus.json, bundled as assets/syllabus.json).
class SyllabusTopic {
  const SyllabusTopic({required this.id, required this.name});

  final String id;
  final String name;
}

class SyllabusSubject {
  const SyllabusSubject({
    required this.id,
    required this.name,
    required this.topics,
  });

  final String id;
  final String name;
  final List<SyllabusTopic> topics;
}

class Syllabus {
  const Syllabus({
    required this.schemaVersion,
    required this.reviewedAt,
    required this.subjects,
  });

  final int schemaVersion;
  final String reviewedAt;
  final List<SyllabusSubject> subjects;
}

/// Per-topic coverage of one syllabus topic: how many questions are
/// available in the local pack and how much the student has practised.
class TopicCoverage {
  const TopicCoverage({
    required this.subjectId,
    required this.subjectName,
    required this.topic,
    required this.available,
    required this.attempted,
    required this.correct,
  });

  final String subjectId;
  final String subjectName;
  final String topic;
  final int available;
  final int attempted;
  final int correct;

  bool get hasQuestions => available > 0;
  bool get isAttempted => attempted > 0;

  double get accuracy => attempted == 0 ? 0 : correct * 100 / attempted;

  /// Fraction of the available questions the student has attempted.
  double get practisedRatio {
    if (available == 0) return 0;
    return attempted / available;
  }
}

/// Topics that have questions in the local pack but were never attempted.
/// These are blind spots the student can close right away.
List<TopicCoverage> untouchedTopics(List<TopicCoverage> coverage) =>
    coverage
        .where((entry) => entry.hasQuestions && !entry.isAttempted)
        .toList();

Syllabus parseSyllabus(String source) {
  final dynamic decoded;
  try {
    decoded = jsonDecode(source);
  } on FormatException catch (error) {
    throw FormatException('Syllabus is not valid JSON: ${error.message}');
  }
  if (decoded is! Map<String, dynamic> || decoded['subjects'] is! List) {
    throw const FormatException('Syllabus must contain a subjects list.');
  }
  if (decoded['exam'] != 'JAMB_UTME') {
    throw const FormatException('Syllabus has an unsupported exam.');
  }
  if (decoded['schemaVersion'] is! int || decoded['schemaVersion'] != 1) {
    throw const FormatException('Syllabus has an unsupported schema version.');
  }
  final subjects = <SyllabusSubject>[];
  for (final rawSubject in decoded['subjects'] as List<dynamic>) {
    if (rawSubject is! Map<String, dynamic> ||
        rawSubject['id'] is! String ||
        rawSubject['name'] is! String ||
        rawSubject['topics'] is! List) {
      throw const FormatException('Syllabus subject entry is malformed.');
    }
    final topics = <SyllabusTopic>[];
    for (final rawTopic in rawSubject['topics'] as List<dynamic>) {
      if (rawTopic is! Map<String, dynamic> ||
          rawTopic['id'] is! String ||
          rawTopic['name'] is! String) {
        throw const FormatException('Syllabus topic entry is malformed.');
      }
      topics.add(
        SyllabusTopic(
          id: rawTopic['id'] as String,
          name: rawTopic['name'] as String,
        ),
      );
    }
    subjects.add(
      SyllabusSubject(
        id: rawSubject['id'] as String,
        name: rawSubject['name'] as String,
        topics: topics,
      ),
    );
  }
  return Syllabus(
    schemaVersion: decoded['schemaVersion'] as int,
    reviewedAt: (decoded['reviewedAt'] as String?) ?? '',
    subjects: subjects,
  );
}
