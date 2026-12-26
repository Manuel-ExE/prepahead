import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prepahead_mobile/data/content_safety.dart';
import 'package:prepahead_mobile/data/database.dart';
import 'package:prepahead_mobile/data/study_repository.dart';
import 'package:prepahead_mobile/data/study_tools_repository.dart';
import 'package:prepahead_mobile/models/spaced_repetition.dart';
import 'package:prepahead_mobile/models/study_models.dart';

StudyQuestion _sampleQuestion({
  String id = 'math-fractions-001',
  String subjectId = 'mathematics',
  String topic = 'Fractions',
}) => StudyQuestion(
  id: id,
  subjectId: subjectId,
  topic: topic,
  prompt: 'Which fraction is equivalent to one half?',
  options: const [
    QuestionOption(id: 'A', text: '2/4'),
    QuestionOption(id: 'B', text: '1/3'),
    QuestionOption(id: 'C', text: '3/4'),
    QuestionOption(id: 'D', text: '2/3'),
  ],
  correctOptionId: 'A',
  explanation: 'Two quarters simplify to one half.',
  sourceLabel: 'PrepAhead test fixture',
);

void main() {
  group('StudyToolsRepository', () {
    late AppDatabase database;
    late StudyToolsRepository tools;

    setUp(() async {
      database = AppDatabase.forTesting(NativeDatabase.memory());
      tools = StudyToolsRepository(database);
      await StudyRepository(database).syncBundledQuestions([
        _sampleQuestion(),
        _sampleQuestion(
          id: 'physics-force-001',
          subjectId: 'physics',
          topic: 'Force',
        ),
      ]);
    });

    tearDown(() async => database.close());

    test('addFlashcard creates a card and is idempotent', () async {
      expect(await tools.addFlashcard('math-fractions-001'), isTrue);
      expect(await tools.addFlashcard('math-fractions-001'), isFalse);
      expect(await tools.hasFlashcard('math-fractions-001'), isTrue);
      expect(await tools.flashcardCount(), 1);
    });

    test('addFlashcard rejects unknown question ids', () async {
      expect(
        () => tools.addFlashcard('unknown-question'),
        throwsA(isA<StateError>()),
      );
    });

    test(
      'blocked flashcards are hidden without deleting their saved schedules',
      () async {
        final blockedId = questionReviewFlags.first.questionId;
        await StudyRepository(
          database,
        ).syncBundledQuestions([_sampleQuestion(id: blockedId)]);
        const now = 1200000;
        final schedule = SpacedRepetitionSchedule.newCard(nowMs: now).toJson();
        final storedJson = jsonEncode({blockedId: schedule});
        await database
            .into(database.appSettings)
            .insertOnConflictUpdate(
              AppSettingsCompanion.insert(
                key: 'study_tools_flashcards_v1',
                value: storedJson,
              ),
            );

        expect(await tools.hasFlashcard(blockedId), isTrue);
        expect(await tools.loadAllFlashcards(), isEmpty);
        expect(await tools.loadDueFlashcards(nowMs: now), isEmpty);
        expect(await tools.flashcardCount(), 0);
        await expectLater(
          tools.addFlashcard(blockedId, nowMs: now),
          throwsA(isA<StateError>()),
        );
        await expectLater(
          tools.rateFlashcard(blockedId, RecallRating.good, nowMs: now),
          throwsA(isA<StateError>()),
        );

        final persisted =
            await (database.select(database.appSettings)..where(
              (table) => table.key.equals('study_tools_flashcards_v1'),
            )).getSingle();
        expect(persisted.value, storedJson);
      },
    );

    test('flashcards become due again according to recall rating', () async {
      const now = 1000000;
      expect(
        await tools.addFlashcard('math-fractions-001', nowMs: now),
        isTrue,
      );

      final firstDue = await tools.loadDueFlashcards(nowMs: now);
      expect(firstDue, hasLength(1));

      await tools.rateFlashcard(
        'math-fractions-001',
        RecallRating.good,
        nowMs: now,
      );
      expect(
        await tools.loadDueFlashcards(
          nowMs: now + const Duration(hours: 12).inMilliseconds,
        ),
        isEmpty,
      );
      expect(
        await tools.loadDueFlashcards(
          nowMs: now + const Duration(days: 1).inMilliseconds,
        ),
        hasLength(1),
      );
    });

    test(
      'Again returns a card to the review queue after ten minutes',
      () async {
        const now = 2000000;
        await tools.addFlashcard('math-fractions-001', nowMs: now);
        await tools.rateFlashcard(
          'math-fractions-001',
          RecallRating.again,
          nowMs: now,
        );
        expect(
          await tools.loadDueFlashcards(
            nowMs: now + const Duration(minutes: 9).inMilliseconds,
          ),
          isEmpty,
        );
        expect(
          await tools.loadDueFlashcards(
            nowMs: now + const Duration(minutes: 10).inMilliseconds,
          ),
          hasLength(1),
        );
      },
    );

    test('loadDueFlashcards filters by subject', () async {
      const now = 3000000;
      await tools.addFlashcard('math-fractions-001', nowMs: now);
      await tools.addFlashcard('physics-force-001', nowMs: now);

      final math = await tools.loadDueFlashcards(
        nowMs: now,
        subjectId: 'mathematics',
      );
      expect(math, hasLength(1));
      expect(math.first.question.id, 'math-fractions-001');

      final physics = await tools.loadDueFlashcards(
        nowMs: now,
        subjectId: 'physics',
      );
      expect(physics, hasLength(1));
      expect(physics.first.question.id, 'physics-force-001');
    });

    test('loadDueFlashcards filters by topic', () async {
      const now = 4000000;
      await tools.addFlashcard('math-fractions-001', nowMs: now);

      final fractions = await tools.loadDueFlashcards(
        nowMs: now,
        subjectId: 'mathematics',
        topic: 'Fractions',
      );
      expect(fractions, hasLength(1));

      final algebra = await tools.loadDueFlashcards(
        nowMs: now,
        subjectId: 'mathematics',
        topic: 'Algebra',
      );
      expect(algebra, isEmpty);
    });

    test('removeFlashcard clears the schedule', () async {
      await tools.addFlashcard('math-fractions-001');
      expect(await tools.flashcardCount(), 1);

      await tools.removeFlashcard('math-fractions-001');
      expect(await tools.flashcardCount(), 0);
      expect(await tools.hasFlashcard('math-fractions-001'), isFalse);
    });

    test(
      'flashcardSubjectIds and flashcardTopicIds list available filters',
      () async {
        await tools.addFlashcard('math-fractions-001');
        await tools.addFlashcard('physics-force-001');

        final subjects = await tools.flashcardSubjectIds();
        expect(subjects, contains('mathematics'));
        expect(subjects, contains('physics'));

        final topics = await tools.flashcardTopicIds(subjectId: 'mathematics');
        expect(topics, contains('Fractions'));
      },
    );

    test(
      'loadDueFlashcards filters by subject before applying limit',
      () async {
        const now = 4500000;
        await tools.addFlashcard('math-fractions-001', nowMs: now - 1000);
        await tools.addFlashcard('physics-force-001', nowMs: now);

        final physics = await tools.loadDueFlashcards(
          limit: 1,
          nowMs: now,
          subjectId: 'physics',
        );
        expect(physics, hasLength(1));
        expect(physics.first.question.id, 'physics-force-001');
      },
    );

    test('rating persists across a fresh database instance', () async {
      const now = 5000000;
      final file = File('${await _tempDir()}/flashcard-persist.sqlite');
      var db = AppDatabase.forTesting(NativeDatabase(file));
      try {
        var repo = StudyToolsRepository(db);
        await StudyRepository(db).syncBundledQuestions([_sampleQuestion()]);
        await repo.addFlashcard('math-fractions-001', nowMs: now);
        await repo.rateFlashcard(
          'math-fractions-001',
          RecallRating.good,
          nowMs: now,
        );
        await db.close();

        db = AppDatabase.forTesting(NativeDatabase(file));
        repo = StudyToolsRepository(db);
        try {
          expect(await repo.hasFlashcard('math-fractions-001'), isTrue);
          expect(await repo.loadDueFlashcards(nowMs: now), isEmpty);
          expect(
            await repo.loadDueFlashcards(
              nowMs: now + const Duration(days: 1).inMilliseconds,
            ),
            hasLength(1),
          );
        } finally {
          await db.close();
        }
      } finally {
        await file.parent.delete(recursive: true);
      }
    });

    test('flashcard changes mark cloud data as changed', () async {
      final cloud = StudyRepository(database);
      final wired = StudyToolsRepository(
        database,
        onCloudDataChanged: cloud.markCloudDataChanged,
      );

      // Seeding bundled questions is not user data, so it leaves the cloud
      // snapshot clean until the student actually studies.
      expect(await cloud.hasUnsyncedCloudData(), isFalse);

      await wired.addFlashcard('math-fractions-001', nowMs: 10);
      expect(await cloud.hasUnsyncedCloudData(), isTrue);

      await cloud.markCloudDataSynchronized(
        uid: 'account-1',
        revision: 1,
        localGeneration: await cloud.loadCloudDataChangeGeneration(),
      );
      expect(await cloud.hasUnsyncedCloudData(), isFalse);

      await wired.rateFlashcard(
        'math-fractions-001',
        RecallRating.good,
        nowMs: 20,
      );
      expect(await cloud.hasUnsyncedCloudData(), isTrue);

      await cloud.markCloudDataSynchronized(
        uid: 'account-1',
        revision: 2,
        localGeneration: await cloud.loadCloudDataChangeGeneration(),
      );
      expect(await cloud.hasUnsyncedCloudData(), isFalse);

      await wired.removeFlashcard('math-fractions-001');
      expect(await cloud.hasUnsyncedCloudData(), isTrue);
    });
  });
}

Future<String> _tempDir() async {
  final dir = await Directory.systemTemp.createTemp('prepahead-flashcard-');
  return dir.path;
}
