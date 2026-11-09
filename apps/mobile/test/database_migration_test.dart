import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prepahead_mobile/data/database.dart';
import 'package:prepahead_mobile/data/study_repository.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

void main() {
  test('schema version 6 upgrades to 7 without losing question data', () async {
    final directory = await Directory.systemTemp.createTemp(
      'prepahead-v7-migration-test-',
    );
    final file = File('${directory.path}/v6.sqlite');
    final before = AppDatabase.forTesting(NativeDatabase(file));
    await before
        .into(before.questions)
        .insert(
          QuestionsCompanion.insert(
            id: 'v6-question',
            subjectId: 'mathematics',
            topic: 'Algebra',
            prompt: 'Question',
            optionsJson: '[]',
            correctOptionId: 'A',
            explanation: 'Explanation',
            sourceLabel: 'Source',
            schemaVersion: const Value(1),
          ),
        );
    await before.close();

    final legacy = sqlite.sqlite3.open(file.path);
    legacy.execute('DROP TABLE question_bookmarks');
    legacy.execute('PRAGMA user_version = 6');
    legacy.dispose();

    final after = AppDatabase.forTesting(NativeDatabase(file));
    expect(after.schemaVersion, 7);
    expect((await after.select(after.questions).getSingle()).id, 'v6-question');
    expect(await after.select(after.questionBookmarks).get(), isEmpty);
    await after.close();
    await directory.delete(recursive: true);
  });

  test('schema version 1 upgrades by adding local app settings', () async {
    final directory = await Directory.systemTemp.createTemp(
      'prepahead-migration-test-',
    );
    final file = File('${directory.path}/legacy.sqlite');
    final legacyDatabase = sqlite.sqlite3.open(file.path);
    legacyDatabase.execute('''
      CREATE TABLE study_sessions (
        id TEXT NOT NULL PRIMARY KEY,
        started_at_ms INTEGER NOT NULL,
        updated_at_ms INTEGER NOT NULL,
        current_index INTEGER NOT NULL DEFAULT 0,
        status TEXT NOT NULL DEFAULT 'in_progress'
      )
    ''');
    legacyDatabase.execute('''
      INSERT INTO study_sessions
        (id, started_at_ms, updated_at_ms, current_index, status)
      VALUES ('legacy-session', 1000, 2000, 2, 'in_progress')
    ''');
    legacyDatabase.execute('PRAGMA user_version = 1');
    legacyDatabase.dispose();

    final database = AppDatabase.forTesting(NativeDatabase(file));
    final repository = StudyRepository(database);

    expect(await repository.hasCompletedWelcome(), isFalse);
    await repository.completeWelcome();
    expect(await repository.hasCompletedWelcome(), isTrue);
    final legacySession =
        await database.select(database.studySessions).getSingle();
    expect(legacySession.id, 'legacy-session');
    expect(legacySession.currentIndex, 2);
    expect(legacySession.mode, 'practice');
    expect(legacySession.deadlineAtMs, isNull);

    await database.close();
    await directory.delete(recursive: true);
  });

  test('upgrading creates the session flags table for review flags', () async {
    final directory = await Directory.systemTemp.createTemp(
      'prepahead-migration-test-',
    );
    final file = File('${directory.path}/legacy-flags.sqlite');
    final legacyDatabase = sqlite.sqlite3.open(file.path);
    legacyDatabase.execute('''
      CREATE TABLE study_sessions (
        id TEXT NOT NULL PRIMARY KEY,
        started_at_ms INTEGER NOT NULL,
        updated_at_ms INTEGER NOT NULL,
        current_index INTEGER NOT NULL DEFAULT 0,
        status TEXT NOT NULL DEFAULT 'in_progress'
      )
    ''');
    legacyDatabase.execute('PRAGMA user_version = 1');
    legacyDatabase.dispose();

    final database = AppDatabase.forTesting(NativeDatabase(file));

    expect(database.schemaVersion, 7);
    final flags = await database.select(database.sessionFlags).get();
    expect(flags, isEmpty);
    expect(await database.select(database.questionBookmarks).get(), isEmpty);

    await database.close();
    await directory.delete(recursive: true);
  });

  test(
    'schema version 5 preserves questions and answers while adding mapping fields',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'prepahead-canonical-migration-test-',
      );
      final file = File('${directory.path}/legacy-canonical.sqlite');
      final legacyDatabase = sqlite.sqlite3.open(file.path);
      legacyDatabase.execute('''
      CREATE TABLE questions (
        id TEXT NOT NULL PRIMARY KEY,
        exam TEXT NOT NULL DEFAULT 'JAMB_UTME',
        subject_id TEXT NOT NULL,
        topic TEXT NOT NULL,
        prompt TEXT NOT NULL,
        options_json TEXT NOT NULL,
        correct_option_id TEXT NOT NULL,
        explanation TEXT NOT NULL,
        source_label TEXT NOT NULL,
        schema_version INTEGER NOT NULL DEFAULT 1
      )
    ''');
      legacyDatabase.execute('''
      CREATE TABLE study_sessions (
        id TEXT NOT NULL PRIMARY KEY,
        started_at_ms INTEGER NOT NULL,
        updated_at_ms INTEGER NOT NULL,
        current_index INTEGER NOT NULL DEFAULT 0,
        status TEXT NOT NULL DEFAULT 'in_progress',
        mode TEXT NOT NULL DEFAULT 'practice',
        deadline_at_ms INTEGER,
        pomodoro_focus_seconds INTEGER,
        pomodoro_break_seconds INTEGER,
        pomodoro_phase TEXT,
        pomodoro_cycles_completed INTEGER NOT NULL DEFAULT 0
      )
    ''');
      legacyDatabase.execute('''
      CREATE TABLE session_answers (
        session_id TEXT NOT NULL,
        question_id TEXT NOT NULL,
        selected_option_id TEXT,
        updated_at_ms INTEGER NOT NULL,
        PRIMARY KEY (session_id, question_id)
      )
    ''');
      legacyDatabase.execute('''
      INSERT INTO questions
        (id, subject_id, topic, prompt, options_json, correct_option_id, explanation, source_label)
      VALUES ('legacy-q', 'mathematics', 'JAMB 1987', 'Legacy prompt', '[]', 'A', 'Legacy explanation', 'Legacy source')
    ''');
      legacyDatabase.execute('''
      INSERT INTO study_sessions (id, started_at_ms, updated_at_ms)
      VALUES ('legacy-session', 1000, 2000)
    ''');
      legacyDatabase.execute('''
      INSERT INTO session_answers (session_id, question_id, selected_option_id, updated_at_ms)
      VALUES ('legacy-session', 'legacy-q', 'A', 2000)
    ''');
      legacyDatabase.execute('PRAGMA user_version = 5');
      legacyDatabase.dispose();

      final database = AppDatabase.forTesting(NativeDatabase(file));
      final row = await database.select(database.questions).getSingle();
      expect(row.id, 'legacy-q');
      expect(row.topic, 'JAMB 1987');
      expect(row.topicId, isNull);
      expect(row.mappingStatus, 'legacy');
      expect(row.mappingConfidence, 0);
      expect(row.sourceStatus, 'unverified');
      final answers = await database.select(database.sessionAnswers).get();
      expect(answers, hasLength(1));
      expect(answers.single.questionId, 'legacy-q');

      await database.close();
      await directory.delete(recursive: true);
    },
  );

  test('all supported previous versions migrate to schema version 7 safely', () async {
    for (final version in [1, 2, 3, 4, 5]) {
      final directory = await Directory.systemTemp.createTemp(
        'prepahead-migration-matrix-',
      );
      final file = File('${directory.path}/legacy-v$version.sqlite');
      final legacy = sqlite.sqlite3.open(file.path);
      legacy.execute('''
        CREATE TABLE questions (
          id TEXT NOT NULL PRIMARY KEY,
          exam TEXT NOT NULL DEFAULT 'JAMB_UTME',
          subject_id TEXT NOT NULL,
          topic TEXT NOT NULL,
          prompt TEXT NOT NULL,
          options_json TEXT NOT NULL,
          correct_option_id TEXT NOT NULL,
          explanation TEXT NOT NULL,
          source_label TEXT NOT NULL,
          schema_version INTEGER NOT NULL DEFAULT 1
        )
      ''');
      if (version >= 2) {
        legacy.execute(
          'CREATE TABLE app_settings (key TEXT NOT NULL PRIMARY KEY, value TEXT NOT NULL)',
        );
        legacy.execute(
          "INSERT INTO app_settings VALUES ('xp', '120'), ('streak_days', '4')",
        );
      }
      final sessionColumns = StringBuffer('''
        id TEXT NOT NULL PRIMARY KEY,
        started_at_ms INTEGER NOT NULL,
        updated_at_ms INTEGER NOT NULL,
        current_index INTEGER NOT NULL DEFAULT 0,
        status TEXT NOT NULL DEFAULT 'in_progress'
      ''');
      if (version >= 3) {
        sessionColumns.write(
          ", mode TEXT NOT NULL DEFAULT 'practice', deadline_at_ms INTEGER",
        );
      }
      if (version >= 4) {
        sessionColumns.write(
          ', pomodoro_focus_seconds INTEGER, pomodoro_break_seconds INTEGER, '
          'pomodoro_phase TEXT, pomodoro_cycles_completed INTEGER NOT NULL DEFAULT 0',
        );
      }
      legacy.execute('CREATE TABLE study_sessions ($sessionColumns)');
      legacy.execute('''
        CREATE TABLE session_answers (
          session_id TEXT NOT NULL,
          question_id TEXT NOT NULL,
          selected_option_id TEXT,
          updated_at_ms INTEGER NOT NULL,
          PRIMARY KEY (session_id, question_id)
        )
      ''');
      if (version >= 5) {
        legacy.execute('''
          CREATE TABLE session_flags (
            session_id TEXT NOT NULL,
            question_id TEXT NOT NULL,
            updated_at_ms INTEGER NOT NULL,
            PRIMARY KEY (session_id, question_id)
          )
        ''');
      }
      legacy.execute('''
        INSERT INTO questions
          (id, subject_id, topic, prompt, options_json, correct_option_id, explanation, source_label)
        VALUES ('matrix-q', 'mathematics', 'Legacy topic', 'Prompt', '[]', 'A', 'Explanation', 'Source')
      ''');
      legacy.execute(
        "INSERT INTO study_sessions (id, started_at_ms, updated_at_ms) VALUES ('matrix-session', 1000, 2000)",
      );
      legacy.execute(
        "INSERT INTO session_answers VALUES ('matrix-session', 'matrix-q', 'A', 2000)",
      );
      legacy.execute('PRAGMA user_version = $version');
      legacy.dispose();

      final database = AppDatabase.forTesting(NativeDatabase(file));
      expect(database.schemaVersion, 7, reason: 'version $version');
      expect(await database.select(database.questions).getSingle(), isNotNull);
      expect(
        await database.select(database.sessionAnswers).get(),
        hasLength(1),
      );
      expect(await database.select(database.studySessions).get(), hasLength(1));
      final settings = await database.select(database.appSettings).get();
      if (version >= 2) {
        expect(
          settings.map((row) => row.key),
          containsAll(['xp', 'streak_days']),
        );
      }
      final migrated = await database.select(database.questions).getSingle();
      expect(migrated.topic, 'Legacy topic');
      expect(migrated.topicId, isNull);
      expect(migrated.mappingStatus, 'legacy');
      await database.close();
      await directory.delete(recursive: true);
    }
  });
}
