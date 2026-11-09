import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prepahead_mobile/data/database.dart';
import 'package:prepahead_mobile/data/study_repository.dart';
import 'package:prepahead_mobile/models/study_models.dart';
import 'package:prepahead_mobile/models/student_progress.dart';

StudyQuestion _question() => const StudyQuestion(
  id: 'sync-q1',
  subjectId: 'mathematics',
  topic: 'Algebra',
  prompt: 'What is 1 + 1?',
  options: [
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

  test(
    'local setting deletions win when the remote revision is unchanged',
    () async {
      await repository.saveStudentProfile(
        const StudentProfile(name: 'Learner', school: 'School'),
      );
      final remoteSnapshot = await repository.exportCloudData();
      await (database.delete(database.appSettings)
        ..where((table) => table.key.equals('student_display_name'))).go();

      await repository.importCloudData(
        remoteSnapshot,
        preferLocalSettings: true,
      );

      expect((await repository.loadStudentProfile()).name, isNull);
    },
  );

  test('flagged questions survive cloud export and import', () async {
    await repository.syncBundledQuestions([_question()]);
    final session = await repository.startSession(questionLimit: 1);
    await repository.setFlagged(
      sessionId: session.id,
      questionId: 'sync-q1',
      flagged: true,
    );
    final snapshot = await repository.exportCloudData();

    final otherDatabase = AppDatabase.forTesting(NativeDatabase.memory());
    try {
      final otherRepository = StudyRepository(otherDatabase);
      await otherRepository.syncBundledQuestions([_question()]);
      await otherRepository.importCloudData(
        snapshot,
        preferRemoteRecords: true,
      );

      expect(
        (await otherRepository.loadSession(session.id))!.flaggedQuestions,
        {'sync-q1'},
      );
    } finally {
      await otherDatabase.close();
    }
  });

  test(
    'cloud export keeps the latest 100 sessions without deleting local history',
    () async {
      await repository.syncBundledQuestions([_question()]);
      await repository.importCloudData({
        'schemaVersion': 1,
        'settings': <String, String>{},
        'sessions': [
          for (var index = 0; index < 101; index++)
            {
              'id': 'cloud-session-$index',
              'startedAtMs': index + 1,
              'updatedAtMs': index + 1,
              'currentIndex': 0,
              'status': 'completed',
              'mode': 'practice',
              'deadlineAtMs': null,
              'questions': [
                {'questionId': 'sync-q1', 'position': 0},
              ],
              'answers': <dynamic>[],
              'flags': <dynamic>[],
            },
        ],
      }, preferRemoteRecords: true);

      final exported = await repository.exportCloudData();
      final sessionIds =
          (exported['sessions'] as List)
              .map((session) => (session as Map)['id'] as String)
              .toSet();

      expect(sessionIds, hasLength(100));
      expect(sessionIds, contains('cloud-session-100'));
      expect(sessionIds, isNot(contains('cloud-session-0')));
      expect(
        await (database.select(database.studySessions).get()).then(
          (rows) => rows.length,
        ),
        101,
      );
    },
  );
}
