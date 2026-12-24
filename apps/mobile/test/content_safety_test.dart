import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prepahead_mobile/data/content_safety.dart';
import 'package:prepahead_mobile/data/database.dart';
import 'package:prepahead_mobile/data/question_pack_validator.dart';
import 'package:prepahead_mobile/data/study_repository.dart';
import 'package:prepahead_mobile/models/study_models.dart';

/// These tests run against the *actual* bundled bank (`assets/questions.json`),
/// not a fixture, so a stale or drifted pack fails the build.
void main() {
  late List<StudyQuestion> bank;
  late Map<String, StudyQuestion> byId;

  setUpAll(() {
    final file = File('assets/questions.json');
    if (!file.existsSync()) {
      fail('Run tests from apps/mobile so the bundled pack resolves.');
    }
    bank = parseQuestionPack(file.readAsStringSync());
    byId = {for (final question in bank) question.id: question};
  });

  test('the bundled bank is the expected size', () {
    expect(bank.length, 5664);
  });

  test(
    'every blocked question exists in the bank and keeps its answer key',
    () {
      expect(blockedQuestionIds, hasLength(7));
      for (final flag in questionReviewFlags) {
        final question = byId[flag.questionId];
        expect(
          question,
          isNotNull,
          reason: '${flag.questionId} is flagged but missing from the bundle.',
        );
        expect(
          question!.correctOptionId,
          isNotEmpty,
          reason: 'A blocked question must keep its answer key, not lose it.',
        );
        expect(isQuestionBlockedFromSessions(flag.questionId), isTrue);
      }
    },
  );

  test('every repaired question exists in the bank', () {
    for (final repair in questionRepairs) {
      expect(
        byId.containsKey(repair.questionId),
        isTrue,
        reason: '${repair.questionId} is repaired but missing from the bundle.',
      );
    }
  });

  test('blocked IDs match the audited set exactly', () {
    expect(blockedQuestionIds, {
      'use_of_english_2009_43',
      'mathematics_2010_19',
      'mathematics_2010_20',
      'mathematics_1997_35',
      'mathematics_2010_32',
      'mathematics_2002_36',
      'physics_2000_18',
    });
  });

  test('every "underlined word" question is either marked or blocked', () {
    final marked = RegExp(r'\*\*.+?\*\*|__.+?__|_.+?_');
    for (final question in bank) {
      if (!question.prompt.toLowerCase().contains('underlined')) continue;
      final hasMarker = marked.hasMatch(question.prompt);
      expect(
        hasMarker || isQuestionBlockedFromSessions(question.id),
        isTrue,
        reason:
            '${question.id} refers to an underlined word with no marker and is '
            'not blocked, so a student would not know which word is meant.',
      );
    }
  });

  test('no passage-bearing question is left without a usable passage', () {
    final intro = RegExp(
      r'read the passage and answer the question',
      caseSensitive: false,
    );
    for (final question in bank) {
      if (!intro.hasMatch(question.prompt)) continue;
      // The one bundled passage question stores its passage inline; the shared
      // renderer splits it out. If more appear without an inline passage they
      // must be blocked, never silently shown without context.
      final inlined =
          question.prompt
              .replaceAll('\r\n', '\n')
              .split(RegExp(r'\n\s*\n'))
              .where((p) => p.trim().isNotEmpty)
              .length >=
          3;
      expect(
        inlined || isQuestionBlockedFromSessions(question.id),
        isTrue,
        reason: '${question.id} asks about a passage that is not present.',
      );
    }
  });

  group('blocked questions are excluded from new sessions', () {
    late AppDatabase database;
    late StudyRepository repository;

    setUp(() {
      database = AppDatabase.forTesting(NativeDatabase.memory());
      repository = StudyRepository(database);
    });

    tearDown(() async {
      await database.close();
    });

    StudyQuestion question(String id) => StudyQuestion(
      id: id,
      subjectId: 'mathematics',
      topic: 'JAMB 2010',
      prompt: 'prompt $id',
      options: const [
        QuestionOption(id: 'A', text: '1'),
        QuestionOption(id: 'B', text: '2'),
        QuestionOption(id: 'C', text: '3'),
        QuestionOption(id: 'D', text: '4'),
      ],
      correctOptionId: 'A',
      explanation: 'explanation',
      sourceLabel: 'test',
    );

    test('startSession never selects a blocked question', () async {
      await repository.syncBundledQuestions([
        for (final flag in questionReviewFlags) question(flag.questionId),
        question('maths_ok_1'),
        question('maths_ok_2'),
        question('maths_ok_3'),
      ]);

      final session = await repository.startSession(
        subjectId: 'mathematics',
        questionLimit: 50,
      );

      expect(session.questions, isNotEmpty);
      final selectedIds = session.questions.map((q) => q.id).toSet();
      expect(
        selectedIds.intersection(blockedQuestionIds),
        isEmpty,
        reason: 'A blocked question must never start a new session.',
      );
      // The usable questions and the blocked rows both still exist in the DB.
      expect(await repository.questionCount(), 10);
    });

    test('a blocked question is still loadable for history/review', () async {
      final blockedId = questionReviewFlags.first.questionId;
      await repository.syncBundledQuestions([question(blockedId)]);
      // Direct id lookup (as review/history does) must still resolve.
      final rows = await database.select(database.questions).get();
      expect(rows.map((row) => row.id), contains(blockedId));
    });
  });
}
