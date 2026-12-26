import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prepahead_mobile/data/academic_quarantine.dart';
import 'package:prepahead_mobile/data/content_safety.dart';
import 'package:prepahead_mobile/data/database.dart';
import 'package:prepahead_mobile/data/question_pack_validator.dart';
import 'package:prepahead_mobile/data/study_repository.dart';
import 'package:prepahead_mobile/models/study_models.dart';
import 'package:prepahead_mobile/widgets/question_renderer.dart';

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
    'English questions, answer choices and embedded reading context are complete',
    () {
      final english = bank
          .where((question) => question.subjectId == 'use-of-english')
          .toList(growable: false);
      expect(english, hasLength(1624));

      for (final question in english) {
        expect(question.prompt.trim(), isNotEmpty, reason: question.id);
        expect(question.options, hasLength(4), reason: question.id);
        final optionIds = question.options.map((option) => option.id).toSet();
        expect(optionIds, hasLength(4), reason: question.id);
        expect(
          question.options.every((option) => option.text.trim().isNotEmpty),
          isTrue,
          reason: question.id,
        );
        expect(
          optionIds,
          contains(question.correctOptionId),
          reason: question.id,
        );
      }

      final readingPrompts = english
          .where(
            (question) => RegExp(
              r'\bread the (?:passage|paragraph)\b',
              caseSensitive: false,
            ).hasMatch(question.prompt),
          )
          .toList(growable: false);
      expect(readingPrompts.map((question) => question.id).toSet(), {
        'use_of_english_syllabus_3129',
        'use_of_english_syllabus_3130',
      });

      final passage = splitQuestionContent(
        byId['use_of_english_syllabus_3129']!.prompt,
      );
      expect(passage.hasPassage, isTrue);
      expect(passage.passage, contains('community reading room'));
      expect(passage.question, contains('Why did the caretaker'));

      final paragraph = byId['use_of_english_syllabus_3130']!.prompt;
      expect(paragraph, contains('For months, residents of Kalo village'));
      expect(paragraph, contains('Once the pump was working again'));
      expect(paragraph.trim().endsWith('stream.'), isTrue);
    },
  );

  test(
    'every blocked question exists in the bank and keeps its answer key',
    () {
      expect(contentSafetyBlockedQuestionIds, hasLength(7));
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
    expect(contentSafetyBlockedQuestionIds, {
      'use_of_english_2009_43',
      'mathematics_2010_19',
      'mathematics_2010_20',
      'mathematics_1997_35',
      'mathematics_2010_32',
      'mathematics_2002_36',
      'physics_2000_18',
    });
  });

  test('Stage 3.8 registry exactly mirrors all pending Stage 3.7 IDs', () {
    final register = File(
      '../../content/explanation-pilot/stage3_7_evidence_register.jsonl',
    );
    final records = register
        .readAsLinesSync()
        .where((line) => line.trim().isNotEmpty)
        .map((line) => jsonDecode(line) as Map<String, dynamic>)
        .toList(growable: false);
    final registeredIds = {
      for (final record in records) record['question_id'] as String,
    };
    expect(records, hasLength(16));
    expect(registeredIds, academicQuarantineQuestionIds);
    expect(
      records.every(
        (record) => record['human_approval_status'] == 'pending_human_review',
      ),
      isTrue,
    );
    expect(blockedQuestionIds, hasLength(23));
    for (final id in academicQuarantineQuestionIds) {
      expect(
        byId.containsKey(id),
        isTrue,
        reason: '$id is absent from the bank',
      );
      expect(isQuestionBlockedFromSessions(id), isTrue);
    }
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

    StudyQuestion question(String id, {String subjectId = 'mathematics'}) =>
        StudyQuestion(
          id: id,
          subjectId: subjectId,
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
        for (final id in academicQuarantineQuestionIds) question(id),
        question('maths_ok_1'),
        question('maths_ok_2'),
        question('maths_ok_3'),
      ]);

      final session = await repository.startSession(
        subjectId: 'mathematics',
        questionLimit: 3,
      );

      expect(session.questions, isNotEmpty);
      final selectedIds = session.questions.map((q) => q.id).toSet();
      expect(
        selectedIds.intersection(blockedQuestionIds),
        isEmpty,
        reason: 'A blocked question must never start a new session.',
      );
      // The usable questions and the blocked rows both still exist in the DB.
      expect(await repository.questionCount(), 26);
      expect(await repository.availableQuestionCount(), 3);
    });

    test(
      'unflagged questions remain eligible using the local registry offline',
      () async {
        const eligibleId = 'maths_unflagged_offline';
        await repository.syncBundledQuestions([
          question(academicQuarantineQuestionIds.first),
          question(eligibleId),
        ]);

        expect(isQuestionBlockedFromSessions(eligibleId), isFalse);
        expect(await repository.availableQuestionCount(), 1);
        final subjects = await repository.availableSubjects();
        expect(subjects.single.questionCount, 1);
        final session = await repository.startSession(
          subjectId: 'mathematics',
          questionLimit: 1,
        );
        expect(session.questions.single.id, eligibleId);
      },
    );

    test('full UTME draws the exact quotas from the real bank', () async {
      await repository.syncBundledQuestions(bank);
      final quotas = jambUtmeQuotas(['mathematics', 'physics', 'chemistry']);
      final session = await repository.startSession(
        subjectQuotas: quotas,
        mode: SessionMode.timedMock,
        timeLimit: jambUtmeDuration,
      );

      final actualCounts = <String, int>{};
      for (final selected in session.questions) {
        actualCounts.update(
          selected.subjectId,
          (count) => count + 1,
          ifAbsent: () => 1,
        );
      }
      expect(session.questions, hasLength(jambUtmeTotalQuestions));
      expect(actualCounts, quotas);
      expect(
        session.questions
            .map((question) => question.id)
            .toSet()
            .intersection(blockedQuestionIds),
        isEmpty,
      );
    });

    test(
      'full UTME refuses a shortfall after blocked questions are excluded',
      () async {
        await repository.syncBundledQuestions([
          for (var index = 0; index < 59; index++)
            question('english-$index', subjectId: 'use-of-english'),
          question('use_of_english_2009_43', subjectId: 'use-of-english'),
          for (final subject in ['mathematics', 'physics', 'chemistry'])
            for (var index = 0; index < 40; index++)
              question('$subject-$index', subjectId: subject),
        ]);

        await expectLater(
          repository.startSession(
            subjectQuotas: jambUtmeQuotas([
              'mathematics',
              'physics',
              'chemistry',
            ]),
            mode: SessionMode.timedMock,
            timeLimit: jambUtmeDuration,
          ),
          throwsA(isA<StateError>()),
        );
        expect(await repository.findActiveSessions(), isEmpty);
      },
    );

    test(
      'blocked bookmarks cannot start new work, while old attempts survive',
      () async {
        const blockedId = 'chemistry_3';
        await repository.syncBundledQuestions([
          question(blockedId, subjectId: 'use-of-english'),
          question('usable-question'),
        ]);
        final now = DateTime.now().millisecondsSinceEpoch;
        await database
            .into(database.studySessions)
            .insert(
              StudySessionsCompanion.insert(
                id: 'historical-blocked-attempt',
                startedAtMs: now,
                updatedAtMs: now,
                status: const Value('completed'),
              ),
            );
        await database
            .into(database.sessionQuestions)
            .insert(
              SessionQuestionsCompanion.insert(
                sessionId: 'historical-blocked-attempt',
                questionId: blockedId,
                position: 0,
              ),
            );
        await database
            .into(database.sessionAnswers)
            .insert(
              SessionAnswersCompanion.insert(
                sessionId: 'historical-blocked-attempt',
                questionId: blockedId,
                selectedOptionId: const Value('B'),
                updatedAtMs: now,
              ),
            );
        await repository.toggleBookmark(blockedId);

        await expectLater(
          repository.startSessionForQuestions(questionIds: [blockedId]),
          throwsA(isA<StateError>()),
        );

        final historical = await repository.loadSession(
          'historical-blocked-attempt',
        );
        expect(historical, isNotNull);
        expect(historical!.status, 'completed');
        expect(historical.questions.single.id, blockedId);
        expect(historical.answers[blockedId], 'B');
        expect(await repository.questionCount(), 2);
        expect(await repository.availableQuestionCount(), 1);
        expect(
          (await repository.loadBookmarks()).map((entry) => entry.question.id),
          contains(blockedId),
        );
      },
    );

    test(
      'generic scored assessment refuses an undersized eligible pool',
      () async {
        await repository.syncBundledQuestions([
          question(academicQuarantineQuestionIds.first),
          question('only-one-eligible'),
        ]);

        await expectLater(
          repository.startSession(
            subjectId: 'mathematics',
            questionLimit: 2,
            mode: SessionMode.timedMock,
            timeLimit: const Duration(minutes: 1),
          ),
          throwsA(
            isA<StateError>().having(
              (error) => error.message,
              'message',
              contains('Not enough eligible questions'),
            ),
          ),
        );
        expect(await repository.findActiveSessions(), isEmpty);
      },
    );

    test('a blocked question is still loadable for history/review', () async {
      final blockedId = questionReviewFlags.first.questionId;
      await repository.syncBundledQuestions([question(blockedId)]);
      // Direct id lookup (as review/history does) must still resolve.
      final rows = await database.select(database.questions).get();
      expect(rows.map((row) => row.id), contains(blockedId));
    });
  });
}
