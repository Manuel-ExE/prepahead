import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'canonical integration preserves the full question and pilot crosswalk sets',
    () {
      final questions =
          jsonDecode(
                File(
                  '../../content/sample-questions/questions.json',
                ).readAsStringSync(),
              )
              as List<dynamic>;
      final crosswalk = File(
            '../../content/question-crosswalk/pilot-crosswalk.jsonl',
          )
          .readAsLinesSync()
          .where((line) => line.trim().isNotEmpty)
          .map((line) => jsonDecode(line) as Map<String, dynamic>)
          .toList(growable: false);

      final questionIds =
          questions
              .map((raw) => (raw as Map<String, dynamic>)['id'] as String)
              .toSet();
      final crosswalkIds =
          crosswalk.map((row) => row['questionId'] as String).toSet();

      expect(questions, hasLength(5664));
      expect(questionIds, hasLength(5664));
      expect(crosswalk, hasLength(3756));
      expect(crosswalkIds, hasLength(3756));
      expect(crosswalkIds.difference(questionIds), isEmpty);
      expect(
        questions.where(
          (raw) => (raw as Map<String, dynamic>)['mappingStatus'] == 'verified',
        ),
        isEmpty,
      );
    },
  );

  test(
    'examination-year labels remain legacy display topics, never canonical IDs',
    () {
      final questions =
          jsonDecode(
                File(
                  '../../content/sample-questions/questions.json',
                ).readAsStringSync(),
              )
              as List<dynamic>;
      final yearOnly = questions.where((raw) {
        final question = raw as Map<String, dynamic>;
        final topic = question['topic'] as String;
        return RegExp(r'^JAMB \d{4}$', caseSensitive: false).hasMatch(topic);
      });

      expect(yearOnly, isNotEmpty);
      final yearOnlyWithoutContentMapping = yearOnly.where((raw) {
        final question = raw as Map<String, dynamic>;
        return question['mappingStatus'] == 'unmapped' &&
            question['topicId'] == null;
      });
      expect(yearOnlyWithoutContentMapping, isNotEmpty);
    },
  );
}
