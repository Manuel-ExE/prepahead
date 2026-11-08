import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../models/onboarding.dart';
import '../models/study_models.dart';
import '../models/student_progress.dart';
import 'database.dart';
import 'syllabus.dart';

class StudyRepository {
  StudyRepository(this.database);

  final AppDatabase database;
  final Uuid _uuid = const Uuid();

  /// Adds newly bundled IDs without rewriting question rows used by attempts.
  /// Content corrections should receive a new stable ID.
  Future<void> syncBundledQuestions(List<StudyQuestion> samples) async {
    await database.transaction(() async {
      await database.batch((batch) {
        batch.insertAll(
          database.questions,
          samples.map(
            (question) => QuestionsCompanion.insert(
              id: question.id,
              exam: const Value('JAMB_UTME'),
              subjectId: question.subjectId,
              topic: question.topic,
              prompt: question.prompt,
              optionsJson: jsonEncode(
                question.options.map((option) => option.toJson()).toList(),
              ),
              correctOptionId: question.correctOptionId,
              explanation: question.explanation,
              sourceLabel: question.sourceLabel,
              schemaVersion: const Value(1),
            ),
          ),
          mode: InsertMode.insertOrIgnore,
        );
      });
    });
  }

  /// Imports bundled questions only when the asset pack changes or local rows
  /// are missing. This avoids a bulk SQLite write on every cold app launch.
  Future<void> syncBundledQuestionsIfChanged({
    required String packSource,
    required List<StudyQuestion> questions,
    String? packVersion,
  }) async {
    const settingKey = 'bundled_questions_fingerprint';
    final fingerprint = _questionPackFingerprint(packSource);
    final setting =
        await (database.select(database.appSettings)
          ..where((table) => table.key.equals(settingKey))).getSingleOrNull();
    if (setting?.value == fingerprint &&
        await _containsAllQuestionIds(questions)) {
      await _removeLegacyDemoContent();
      if (packVersion != null) {
        await database
            .into(database.appSettings)
            .insertOnConflictUpdate(
              AppSettingsCompanion.insert(
                key: 'bundled_questions_pack_version',
                value: packVersion,
              ),
            );
      }
      return;
    }

    await syncBundledQuestions(questions);
    await _removeLegacyDemoContent();
    await database
        .into(database.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(key: settingKey, value: fingerprint),
        );
    if (packVersion != null) {
      await database
          .into(database.appSettings)
          .insertOnConflictUpdate(
            AppSettingsCompanion.insert(
              key: 'bundled_questions_pack_version',
              value: packVersion,
            ),
          );
    }
  }

  /// Avoids reparsing the full bundled JSON on every warm launch. The count
  /// check still lets an interrupted first import recover on the next launch.
  Future<bool> isBundledPackVersionSynced({
    required String packVersion,
    required int minimumQuestionCount,
  }) async {
    final setting =
        await (database.select(database.appSettings)..where(
          (table) => table.key.equals('bundled_questions_pack_version'),
        )).getSingleOrNull();
    if (setting?.value != packVersion) return false;
    return await questionCount() >= minimumQuestionCount;
  }

  /// Stores metadata about the last successfully imported remote pack.
  Future<void> saveRemotePackMetadata({
    required String packId,
    required String packVersion,
    required int lastCheckedMs,
  }) async {
    await database.transaction(() async {
      await database.into(database.appSettings).insertOnConflictUpdate(
            AppSettingsCompanion.insert(
              key: 'remote_pack_id',
              value: packId,
            ),
          );
      await database.into(database.appSettings).insertOnConflictUpdate(
            AppSettingsCompanion.insert(
              key: 'bundled_questions_pack_version',
              value: packVersion,
            ),
          );
      await database.into(database.appSettings).insertOnConflictUpdate(
            AppSettingsCompanion.insert(
              key: 'remote_pack_last_checked_ms',
              value: lastCheckedMs.toString(),
            ),
          );
    });
  }

  Future<void> _removeLegacyDemoContent() async {
    final legacyRows =
        await (database.select(database.questions)..where(
          (table) => table.id.like('demo-%') | table.id.like('pa-%'),
        )).get();
    if (legacyRows.isEmpty) {
      await _removeEmptyInProgressSessions();
      return;
    }

    final legacyIds = legacyRows.map((row) => row.id).toSet();
    final links =
        await (database.select(database.sessionQuestions)
          ..where((table) => table.questionId.isIn(legacyIds))).get();
    final referencedIds = links.map((link) => link.questionId).toSet();
    final staleSessionIds = links.map((link) => link.sessionId).toSet();

    await database.transaction(() async {
      if (staleSessionIds.isNotEmpty) {
        await (database.delete(database.studySessions)
          ..where((table) => table.id.isIn(staleSessionIds))).go();
      }
      final removableIds = legacyIds.difference(referencedIds);
      if (removableIds.isNotEmpty) {
        await (database.delete(database.questions)
          ..where((table) => table.id.isIn(removableIds))).go();
      }
    });
    await _removeEmptyInProgressSessions();
  }

  Future<void> _removeEmptyInProgressSessions() async {
    final active =
        await (database.select(database.studySessions)
          ..where((table) => table.status.equals('in_progress'))).get();
    for (final session in active) {
      final hasQuestion =
          await (database.select(database.sessionQuestions)
                ..where((table) => table.sessionId.equals(session.id))
                ..limit(1))
              .getSingleOrNull();
      if (hasQuestion == null) {
        await (database.delete(database.studySessions)
          ..where((table) => table.id.equals(session.id))).go();
      }
    }
  }

  /// True when the bundled pack fingerprint matches the last import, so warm
  /// launches can skip parsing and importing the asset entirely.
  Future<bool> isBundledPackSynced({required String packSource}) async {
    final setting =
        await (database.select(database.appSettings)..where(
          (table) => table.key.equals('bundled_questions_fingerprint'),
        )).getSingleOrNull();
    return setting?.value == _questionPackFingerprint(packSource);
  }

  /// Records that the currently bundled pack was imported.
  Future<void> markBundledPackSynced({required String packSource}) async {
    await database
        .into(database.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(
            key: 'bundled_questions_fingerprint',
            value: _questionPackFingerprint(packSource),
          ),
        );
  }

  Future<bool> _containsAllQuestionIds(List<StudyQuestion> questions) async {
    if (questions.isEmpty) return true;
    final ids = questions.map((question) => question.id).toSet();
    final stored =
        await (database.selectOnly(database.questions)
              ..addColumns([database.questions.id])
              ..where(database.questions.id.isIn(ids)))
            .get();
    return stored.length == ids.length;
  }

  String _questionPackFingerprint(String source) {
    // Stable FNV-1a 32-bit fingerprint; this is a change detector, not a
    // security primitive, and avoids adding a hashing package dependency.
    const mask32 = 0xFFFFFFFF;
    var hash = 0x811C9DC5;
    for (final unit in source.codeUnits) {
      hash = ((hash ^ unit) * 0x01000193) & mask32;
    }
    return 'fnv1a32:${hash.toRadixString(16).padLeft(8, '0')}';
  }

  Future<int> questionCount() async {
    final countExp = database.questions.id.count();
    final row =
        await (database.selectOnly(database.questions)
          ..addColumns([countExp])).getSingle();
    return row.read(countExp) ?? 0;
  }

  Future<bool> hasCompletedWelcome() async {
    final setting =
        await (database.select(database.appSettings)..where(
          (table) => table.key.equals('welcome_completed'),
        )).getSingleOrNull();
    return setting?.value == 'true';
  }

  Future<void> completeWelcome() async {
    await database
        .into(database.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(key: 'welcome_completed', value: 'true'),
        );
  }

  Future<StudentGoals> loadStudentGoals() async {
    final rows =
        await (database.select(database.appSettings)..where(
          (table) => table.key.isIn([
            'student_exam_date',
            'student_target_score',
            'student_school_choice',
          ]),
        )).get();
    final values = {for (final row in rows) row.key: row.value};
    return StudentGoals(
      examDate: DateTime.tryParse(values['student_exam_date'] ?? ''),
      targetScore: int.tryParse(values['student_target_score'] ?? ''),
      schoolChoice: values['student_school_choice'],
    );
  }

  Future<StudentProfile> loadStudentProfile() async {
    final rows =
        await (database.select(database.appSettings)..where(
          (table) => table.key.isIn(['student_display_name', 'student_school']),
        )).get();
    final values = {for (final row in rows) row.key: row.value};
    return StudentProfile(
      name: values['student_display_name'],
      school: values['student_school'],
    );
  }

  Future<void> saveStudentProfile(StudentProfile profile) async {
    await database.transaction(() async {
      Future<void> save(String key, String? value) async {
        if (value == null || value.trim().isEmpty) {
          await (database.delete(database.appSettings)
            ..where((table) => table.key.equals(key))).go();
        } else {
          await database
              .into(database.appSettings)
              .insertOnConflictUpdate(
                AppSettingsCompanion.insert(key: key, value: value.trim()),
              );
        }
      }

      await save('student_display_name', profile.name);
      await save('student_school', profile.school);
    });
    await _markCloudDataChanged();
  }

  Future<List<Map<String, String>>> loadSavedAccounts() async {
    final rows =
        await (database.select(database.appSettings)..where(
          (table) => table.key.isIn(['account_slot_1', 'account_slot_2']),
        )).get();
    final accounts = <Map<String, String>>[];
    for (final row in rows) {
      try {
        final decoded = jsonDecode(row.value);
        if (decoded is Map) {
          accounts.add({
            for (final entry in decoded.entries)
              if (entry.key is String && entry.value is String)
                entry.key as String: entry.value as String,
          });
        }
      } on FormatException {
        // Ignore a damaged local account label.
      }
    }
    return accounts;
  }

  Future<bool> rememberAccount({
    required String uid,
    required String provider,
    String? email,
    String? displayName,
  }) async {
    final accounts = await loadSavedAccounts();
    final existing = accounts.indexWhere((account) => account['uid'] == uid);
    final account = <String, String>{
      'uid': uid,
      'provider': provider,
      if (email != null && email.isNotEmpty) 'email': email,
      if (displayName != null && displayName.isNotEmpty)
        'displayName': displayName,
    };
    if (existing >= 0) {
      accounts[existing] = account;
    } else if (accounts.length < 2) {
      accounts.add(account);
    } else {
      return false;
    }
    await database.transaction(() async {
      for (var index = 0; index < 2; index++) {
        final key = 'account_slot_${index + 1}';
        if (index < accounts.length) {
          await database
              .into(database.appSettings)
              .insertOnConflictUpdate(
                AppSettingsCompanion.insert(
                  key: key,
                  value: jsonEncode(accounts[index]),
                ),
              );
        } else {
          await (database.delete(database.appSettings)
            ..where((table) => table.key.equals(key))).go();
        }
      }
    });
    return true;
  }

  Future<void> removeSavedAccount(String uid) async {
    final accounts = await loadSavedAccounts();
    accounts.removeWhere((account) => account['uid'] == uid);
    await database.transaction(() async {
      for (var index = 0; index < 2; index++) {
        final key = 'account_slot_${index + 1}';
        if (index < accounts.length) {
          await database
              .into(database.appSettings)
              .insertOnConflictUpdate(
                AppSettingsCompanion.insert(
                  key: key,
                  value: jsonEncode(accounts[index]),
                ),
              );
        } else {
          await (database.delete(database.appSettings)
            ..where((table) => table.key.equals(key))).go();
        }
      }
    });
  }

  Future<void> clearLocalUserData() async {
    await database.transaction(() async {
      await database.delete(database.sessionAnswers).go();
      await database.delete(database.sessionQuestions).go();
      await database.delete(database.studySessions).go();
      final settings = await database.select(database.appSettings).get();
      for (final setting in settings) {
        if (_isLocalOnlyCloudSetting(setting.key)) continue;
        await (database.delete(database.appSettings)
          ..where((table) => table.key.equals(setting.key))).go();
      }
      final currentGeneration = await loadCloudDataChangeGeneration();
      await database
          .into(database.appSettings)
          .insertOnConflictUpdate(
            AppSettingsCompanion.insert(
              key: 'cloud_data_changed_at_ms',
              value: 'clean',
            ),
          );
      await database
          .into(database.appSettings)
          .insertOnConflictUpdate(
            AppSettingsCompanion.insert(
              key: 'cloud_data_synced_generation',
              value: currentGeneration.toString(),
            ),
          );
      await database
          .into(database.appSettings)
          .insertOnConflictUpdate(
            AppSettingsCompanion.insert(
              key: 'cloud_data_force_remote_sync',
              value: 'true',
            ),
          );
    });
  }

  Future<void> cacheLeaderboardEntries({
    required String weekStart,
    required List<Map<String, dynamic>> entries,
  }) async {
    await database
        .into(database.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(
            key: 'leaderboard_cache_$weekStart',
            value: jsonEncode({
              'cachedAtMs': DateTime.now().millisecondsSinceEpoch,
              'entries': entries,
            }),
          ),
        );
  }

  Future<List<Map<String, dynamic>>?> loadCachedLeaderboardEntries(
    String weekStart,
  ) async {
    final setting =
        await (database.select(database.appSettings)..where(
          (table) => table.key.equals('leaderboard_cache_$weekStart'),
        )).getSingleOrNull();
    if (setting == null) return null;
    try {
      final decoded = jsonDecode(setting.value);
      final entries = decoded is Map ? decoded['entries'] : null;
      if (entries is! List) return null;
      return [
        for (final entry in entries)
          if (entry is Map) Map<String, dynamic>.from(entry),
      ];
    } on FormatException {
      return null;
    }
  }

  Future<void> saveStudentGoals(StudentGoals goals) async {
    await database.transaction(() async {
      Future<void> save(String key, String? value) async {
        if (value == null || value.trim().isEmpty) {
          await (database.delete(database.appSettings)
            ..where((table) => table.key.equals(key))).go();
        } else {
          await database
              .into(database.appSettings)
              .insertOnConflictUpdate(
                AppSettingsCompanion.insert(key: key, value: value.trim()),
              );
        }
      }

      await save(
        'student_exam_date',
        goals.examDate == null
            ? null
            : DateTime(
              goals.examDate!.year,
              goals.examDate!.month,
              goals.examDate!.day,
            ).toIso8601String(),
      );
      await save('student_target_score', goals.targetScore?.toString());
      await save('student_school_choice', goals.schoolChoice);
    });
    await _markCloudDataChanged();
  }

  String createLeaderboardAlias() =>
      'Learner-${_uuid.v4().substring(0, 4).toUpperCase()}';

  Future<LeaderboardPreferences> loadLeaderboardPreferences() async {
    return database.transaction(() async {
      final rows =
          await (database.select(database.appSettings)..where(
            (table) => table.key.isIn([
              'leaderboard_opted_in',
              'leaderboard_display_name',
              'leaderboard_opt_out_pending',
              'leaderboard_public_entry_id',
            ]),
          )).get();
      final values = {for (final row in rows) row.key: row.value};
      var publicEntryId = values['leaderboard_public_entry_id'];
      if (publicEntryId == null || publicEntryId.isEmpty) {
        publicEntryId = _uuid.v4();
        await database
            .into(database.appSettings)
            .insertOnConflictUpdate(
              AppSettingsCompanion.insert(
                key: 'leaderboard_public_entry_id',
                value: publicEntryId,
              ),
            );
      }
      return LeaderboardPreferences(
        optedIn: values['leaderboard_opted_in'] == 'true',
        displayName: values['leaderboard_display_name'],
        optOutPending: values['leaderboard_opt_out_pending'] == 'true',
        publicEntryId: publicEntryId,
      );
    });
  }

  // === FILE CONTINUES: remaining methods preserved in local backup ===
  // Due to payload limits this intermediate push is incomplete.
  // Full restore must use the local zip file.
}
