import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prepahead_mobile/data/database.dart';
import 'package:prepahead_mobile/data/study_repository.dart';
import 'package:prepahead_mobile/data/study_tools_repository.dart';
import 'package:prepahead_mobile/models/spaced_repetition.dart';
import 'package:prepahead_mobile/models/study_models.dart';
import 'package:prepahead_mobile/models/student_progress.dart';

StudyQuestion _question([String id = 'sync-q1']) => StudyQuestion(
  id: id,
  subjectId: 'mathematics',
  topic: 'Algebra',
  prompt: 'What is 1 + 1?',
  options: const [
    QuestionOption(id: 'A', text: '1'),
    QuestionOption(id: 'B', text: '2'),
    QuestionOption(id: 'C', text: '3'),
    QuestionOption(id: 'D', text: '4'),
  ],
  correctOptionId: 'B',
  explanation: 'Adding one and one gives two.',
  sourceLabel: 'Original demonstration content',
);

void main() {
  late AppDatabase database;
  late StudyRepository repository;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    repository = StudyRepository(database);
  });

  tearDown(() async {
    await database.close();
  });

  test('a sync acknowledgment cannot clear a later local generation', () async {
    expect(await repository.hasUnsyncedCloudData(), isFalse);
    await repository.saveStudentProfile(
      const StudentProfile(name: 'Learner', school: 'School'),
    );
    final syncedGeneration = await repository.loadCloudDataChangeGeneration();
    expect(await repository.hasUnsyncedCloudData(), isTrue);

    await repository.saveStudentProfile(
      const StudentProfile(name: 'Changed during sync', school: 'School'),
    );
    await repository.markCloudDataSynchronized(
      uid: 'account-1',
      revision: 1,
      localGeneration: syncedGeneration,
    );
    expect(await repository.hasUnsyncedCloudData(), isTrue);

    final latestGeneration = await repository.loadCloudDataChangeGeneration();
    await repository.markCloudDataSynchronized(
      uid: 'account-1',
      revision: 2,
      localGeneration: latestGeneration,
    );
    expect(await repository.hasUnsyncedCloudData(), isFalse);
    expect(await repository.loadCloudSyncRevision('account-1'), 2);
    expect(await repository.shouldForceRemoteCloudSync(), isFalse);

    final exported = await repository.exportCloudData();
    final settings = exported['settings'] as Map<String, dynamic>;
    expect(settings, isNot(contains('cloud_data_change_generation')));
    expect(settings, isNot(contains('cloud_sync_server_revision_account-1')));
    expect(settings, isNot(contains('cloud_data_force_remote_sync')));
  });

  test(
    'clearing account data forces remote restore unless backup is restored',
    () async {
      await repository.saveStudentProfile(
        const StudentProfile(name: 'Account one', school: 'School'),
      );
      await repository.clearLocalUserData();
      expect(await repository.shouldForceRemoteCloudSync(), isTrue);
      expect(await repository.hasUnsyncedCloudData(), isFalse);

      await repository.importCloudData({
        'schemaVersion': 1,
        'settings': <String, String>{
          'student_display_name': 'Account one',
          'student_school': 'School',
        },
        'sessions': <dynamic>[],
      });
      await repository.markCloudDataLocallyRestored();
      expect(await repository.shouldForceRemoteCloudSync(), isFalse);
      expect(await repository.hasUnsyncedCloudData(), isTrue);
    },
  );

  test(
    'server revision policy overrides skewed per-device record clocks',
    () async {
      await repository.syncBundledQuestions([_question()]);
      final session = await repository.startSession(questionLimit: 1);
      await repository.saveAnswer(
        sessionId: session.id,
        questionId: 'sync-q1',
        optionId: 'B',
      );

      final exported = await repository.exportCloudData();
      final currentSession = Map<String, dynamic>.from(
        (exported['sessions'] as List).single as Map,
      );
      currentSession['updatedAtMs'] = 1;
      currentSession['answers'] = [
        {'questionId': 'sync-q1', 'selectedOptionId': 'C', 'updatedAtMs': 1},
      ];
      await repository.importCloudData({
        'schemaVersion': 1,
        'settings': <String, String>{},
        'sessions': [currentSession],
      }, preferRemoteRecords: true);
      expect(
        (await repository.loadSession(session.id))!.answers['sync-q1'],
        'C',
      );

      await repository.saveAnswer(
        sessionId: session.id,
        questionId: 'sync-q1',
        optionId: 'B',
      );
      currentSession['updatedAtMs'] = 999999999999;
      currentSession['answers'] = [
        {
          'questionId': 'sync-q1',
          'selectedOptionId': 'A',
          'updatedAtMs': 999999999999,
        },
      ];
      await repository.importCloudData({
        'schemaVersion': 1,
        'settings': <String, String>{},
        'sessions': [currentSession],
      }, preferLocalRecords: true);
      expect(
        (await repository.loadSession(session.id))!.answers['sync-q1'],
        'B',
      );
    },
  );

  test('cloud snapshots include global bookmarks', () async {
    await repository.syncBundledQuestions([_question()]);
    await repository.toggleBookmark('sync-q1');

    final exported = await repository.exportCloudData();
    final bookmarks = exported['bookmarks'] as List;
    expect(bookmarks, hasLength(1));
    expect((bookmarks.single as Map)['questionId'], 'sync-q1');
  });

  test(
    'importing bookmarks unions with local ones without deleting anything',
    () async {
      await repository.syncBundledQuestions([
        _question('sync-q1'),
        _question('sync-q2'),
      ]);
      await repository.toggleBookmark('sync-q1');

      // A snapshot from another device contributes a bookmark this device is
      // missing; the local bookmark must survive the merge.
      await repository.importCloudData({
        'schemaVersion': 1,
        'settings': <String, String>{},
        'sessions': <dynamic>[],
        'bookmarks': [
          {'questionId': 'sync-q2', 'createdAtMs': 111},
        ],
      });

      final ids =
          (await repository.loadBookmarks())
              .map((entry) => entry.question.id)
              .toSet();
      expect(ids, {'sync-q1', 'sync-q2'});
      expect(await repository.bookmarkCount(), 2);

      // A later snapshot that omits every bookmark must not remove the two
      // bookmarks already stored on this device.
      await repository.importCloudData({
        'schemaVersion': 1,
        'settings': <String, String>{},
        'sessions': <dynamic>[],
        'bookmarks': <dynamic>[],
      });
      expect(await repository.bookmarkCount(), 2);
    },
  );

  test('a deleted bookmark is not resurrected by a stale snapshot', () async {
    await repository.syncBundledQuestions([
      _question('sync-q1'),
      _question('sync-q2'),
    ]);
    final deletedAtMs = DateTime.now().millisecondsSinceEpoch;
    await repository.toggleBookmark('sync-q1');
    await repository.toggleBookmark('sync-q2');
    // Remove q1 on this device; q2 stays.
    await repository.toggleBookmark('sync-q1');
    expect(await repository.isBookmarked('sync-q1'), isFalse);

    // A snapshot captured before the deletion still lists both bookmarks.
    await repository.importCloudData({
      'schemaVersion': 1,
      'settings': <String, String>{},
      'sessions': <dynamic>[],
      'bookmarks': [
        {'questionId': 'sync-q1', 'createdAtMs': deletedAtMs - 1000},
        {'questionId': 'sync-q2', 'createdAtMs': deletedAtMs - 1000},
      ],
      'deletedBookmarks': <dynamic>[],
    }, preferRemoteRecords: true);

    expect(await repository.isBookmarked('sync-q1'), isFalse);
    expect(await repository.isBookmarked('sync-q2'), isTrue);
    expect(await repository.bookmarkCount(), 1);
  });

  test('a remote tombstone deletes the matching local bookmark only', () async {
    await repository.syncBundledQuestions([
      _question('sync-q1'),
      _question('sync-q2'),
    ]);
    await repository.toggleBookmark('sync-q1');
    await repository.toggleBookmark('sync-q2');
    final remoteDeletion =
        DateTime.now().add(const Duration(days: 1)).millisecondsSinceEpoch;

    await repository.importCloudData({
      'schemaVersion': 1,
      'settings': <String, String>{},
      'sessions': <dynamic>[],
      'bookmarks': [
        {'questionId': 'sync-q2', 'createdAtMs': 1},
      ],
      'deletedBookmarks': [
        {'questionId': 'sync-q1', 'deletedAtMs': remoteDeletion},
      ],
    });

    expect(await repository.isBookmarked('sync-q1'), isFalse);
    expect(await repository.isBookmarked('sync-q2'), isTrue);
    final tombstones = await repository.loadDeletedBookmarkTombstones();
    expect(tombstones['sync-q1'], remoteDeletion);
  });

  test('a re-bookmark newer than a tombstone still survives', () async {
    await repository.syncBundledQuestions([_question('sync-q1')]);
    // An old deletion from another device arrives first.
    await repository.importCloudData({
      'schemaVersion': 1,
      'settings': <String, String>{},
      'sessions': <dynamic>[],
      'bookmarks': <dynamic>[],
      'deletedBookmarks': [
        {'questionId': 'sync-q1', 'deletedAtMs': 5},
      ],
    });
    // The student bookmarks it again now, which is newer than the tombstone.
    await repository.toggleBookmark('sync-q1');
    expect(await repository.isBookmarked('sync-q1'), isTrue);

    await repository.importCloudData({
      'schemaVersion': 1,
      'settings': <String, String>{},
      'sessions': <dynamic>[],
      'bookmarks': [
        {'questionId': 'sync-q1', 'createdAtMs': 2000000000000},
      ],
      'deletedBookmarks': [
        {'questionId': 'sync-q1', 'deletedAtMs': 5},
      ],
    });

    expect(await repository.isBookmarked('sync-q1'), isTrue);
  });

  test('cloud sync merges flashcards without dropping local cards', () async {
    await repository.syncBundledQuestions([
      _question('sync-q1'),
      _question('sync-q2'),
    ]);
    final tools = StudyToolsRepository(repository.database);
    await tools.addFlashcard('sync-q1');
    expect(await tools.flashcardCount(), 1);

    // A snapshot from another device carries an unrelated card.
    await repository.importCloudData({
      'schemaVersion': 1,
      'settings': <String, String>{
        'study_tools_flashcards_v1': jsonEncode({
          'sync-q2': SpacedRepetitionSchedule.newCard(nowMs: 5).toJson(),
        }),
      },
      'sessions': <dynamic>[],
      'bookmarks': <dynamic>[],
    }, preferRemoteRecords: true);

    expect(await tools.flashcardCount(), 2);
    expect(await tools.hasFlashcard('sync-q1'), isTrue);
    expect(await tools.hasFlashcard('sync-q2'), isTrue);
  });

  test(
    'flashcard merge keeps the more advanced schedule for a shared card',
    () async {
      await repository.syncBundledQuestions([_question('sync-q1')]);
      final tools = StudyToolsRepository(repository.database);
      await tools.addFlashcard('sync-q1', nowMs: 1000);
      final reviewed = await tools.rateFlashcard(
        'sync-q1',
        RecallRating.good,
        nowMs: 2000,
      );
      expect(reviewed.reviewedAtMs, 2000);

      // Remote still holds the never-reviewed version of the same card.
      await repository.importCloudData({
        'schemaVersion': 1,
        'settings': <String, String>{
          'study_tools_flashcards_v1': jsonEncode({
            'sync-q1': SpacedRepetitionSchedule.newCard(nowMs: 1).toJson(),
          }),
        },
        'sessions': <dynamic>[],
        'bookmarks': <dynamic>[],
      }, preferRemoteRecords: true);

      final merged = (await tools.loadAllFlashcards()).single.schedule;
      expect(merged.reviewedAtMs, 2000);
      expect(merged.repetitions, reviewed.repetitions);
    },
  );
}
