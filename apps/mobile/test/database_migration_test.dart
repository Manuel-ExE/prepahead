import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prepahead_mobile/data/database.dart';
import 'package:prepahead_mobile/data/study_repository.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

void main() {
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

    expect(database.schemaVersion, 6);
    final flags = await database.select(database.sessionFlags).get();
    expect(flags, isEmpty);
    final bookmarks = await database.select(database.bookmarks).get();
    expect(bookmarks, isEmpty);

    await database.close();
    await directory.delete(recursive: true);
  });
}
