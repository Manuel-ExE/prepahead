import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prepahead_mobile/data/database.dart';
import 'package:prepahead_mobile/data/study_repository.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

void main() {
  test('schema version 1 upgrades by adding local app settings', () async {
    final directory =
        await Directory.systemTemp.createTemp('prepahead-migration-test-');
    final file = File('${directory.path}/legacy.sqlite');
    final legacyDatabase = sqlite.sqlite3.open(file.path);
    legacyDatabase.execute('PRAGMA user_version = 1');
    legacyDatabase.dispose();

    final database = AppDatabase.forTesting(NativeDatabase(file));
    final repository = StudyRepository(database);

    expect(await repository.hasCompletedWelcome(), isFalse);
    await repository.completeWelcome();
    expect(await repository.hasCompletedWelcome(), isTrue);

    await database.close();
    await directory.delete(recursive: true);
  });
}
