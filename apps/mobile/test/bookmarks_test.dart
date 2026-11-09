import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prepahead_mobile/data/database.dart';
import 'package:prepahead_mobile/data/study_repository.dart';
import 'package:prepahead_mobile/models/study_models.dart';

StudyQuestion _question(String id) => StudyQuestion(
  id: id,
  subjectId: 'mathematics',
  topic: 'Algebra',
  prompt: 'Prompt $id',
  options: const [
    QuestionOption(id: 'A', text: 'One'),
    QuestionOption(id: 'B', text: 'Two'),
  ],
  correctOptionId: 'B',
  explanation: 'Explanation',
  sourceLabel: 'Test source',
);

void main() {
  late AppDatabase database;
  late StudyRepository repository;

  setUp(() async {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    repository = StudyRepository(database);
    await repository.syncBundledQuestions([_question('q1'), _question('q2')]);
  });

  tearDown(() async => database.close());

  test('bookmark creation preserves creation time and is idempotent', () async {
    await repository.bookmarkQuestion('q1', nowMs: 100);
    await repository.bookmarkQuestion('q1', nowMs: 200);

    final row = await database.select(database.questionBookmarks).getSingle();
    expect(row.createdAtMs, 100);
    expect(row.updatedAtMs, 200);
    expect(await repository.loadBookmarkedQuestionIds(), ['q1']);
  });

  test(
    'unbookmark is idempotent and updates cloud generation only when needed',
    () async {
      final initialGeneration =
          await repository.loadCloudDataChangeGeneration();
      await repository.unbookmarkQuestion('q1');
      expect(
        await repository.loadCloudDataChangeGeneration(),
        initialGeneration,
      );

      await repository.bookmarkQuestion('q1', nowMs: 100);
      final bookmarkedGeneration =
          await repository.loadCloudDataChangeGeneration();
      await repository.unbookmarkQuestion('q1');
      expect(
        await repository.loadCloudDataChangeGeneration(),
        bookmarkedGeneration + 1,
      );
      await repository.unbookmarkQuestion('q1');
      expect(
        await repository.loadCloudDataChangeGeneration(),
        bookmarkedGeneration + 1,
      );
    },
  );

  test(
    'saved questions survive repository reads and missing pack rows are retained',
    () async {
      await repository.bookmarkQuestion('q1', nowMs: 100);
      await repository.syncBundledQuestions([_question('q2')]);

      expect(await repository.isQuestionBookmarked('q1'), isTrue);
      expect((await repository.loadBookmarkedQuestions()).map((q) => q.id), [
        'q1',
      ]);
      expect(await repository.loadBookmarkedQuestionIds(), ['q1']);
    },
  );

  test(
    'clearing the active account removes bookmarks without touching account slots',
    () async {
      await repository.rememberAccount(uid: 'account-a', provider: 'Anonymous');
      await repository.rememberAccount(uid: 'account-b', provider: 'Anonymous');
      await repository.bookmarkQuestion('q1', nowMs: 100);

      await repository.clearLocalUserData();

      expect(await repository.loadBookmarkedQuestionIds(), isEmpty);
      expect(
        (await repository.loadSavedAccounts()).map((a) => a['uid']),
        containsAll(['account-a', 'account-b']),
      );
    },
  );

  test(
    'cloud export/import includes bookmarks and preserves missing legacy data',
    () async {
      await repository.bookmarkQuestion('q1', nowMs: 100);
      final exported = await repository.exportCloudData();
      expect(exported['bookmarks'], [
        {'questionId': 'q1', 'createdAtMs': 100, 'updatedAtMs': 100},
      ]);

      await repository.importCloudData({
        'schemaVersion': 1,
        'settings': <String, String>{},
        'sessions': <dynamic>[],
      });
      expect(await repository.loadBookmarkedQuestionIds(), ['q1']);

      await repository.importCloudData({
        'schemaVersion': 1,
        'settings': <String, String>{},
        'bookmarks': [
          {'questionId': 'q2', 'createdAtMs': 300, 'updatedAtMs': 300},
        ],
        'sessions': <dynamic>[],
      }, preferRemoteRecords: true);
      expect(await repository.loadBookmarkedQuestionIds(), ['q2']);
    },
  );

  test(
    'local preference prevents a stale remote bookmark snapshot from overwriting local data',
    () async {
      await repository.bookmarkQuestion('q1', nowMs: 100);
      await repository.importCloudData({
        'schemaVersion': 1,
        'settings': <String, String>{},
        'bookmarks': [
          {'questionId': 'q2', 'createdAtMs': 200, 'updatedAtMs': 200},
        ],
        'sessions': <dynamic>[],
      }, preferLocalRecords: true);
      expect(await repository.loadBookmarkedQuestionIds(), ['q1']);
    },
  );
}
