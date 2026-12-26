import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../models/onboarding.dart';
import '../models/pomodoro.dart';
import '../models/study_models.dart';
import '../models/student_progress.dart';
import 'academic_quarantine.dart';
import 'content_safety.dart';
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
      await database
          .into(database.appSettings)
          .insertOnConflictUpdate(
            AppSettingsCompanion.insert(key: 'remote_pack_id', value: packId),
          );
      await database
          .into(database.appSettings)
          .insertOnConflictUpdate(
            AppSettingsCompanion.insert(
              key: 'bundled_questions_pack_version',
              value: packVersion,
            ),
          );
      await database
          .into(database.appSettings)
          .insertOnConflictUpdate(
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

  /// Number of questions eligible for newly created study and scored sessions.
  /// Stored question rows are deliberately not deleted or rewritten.
  Future<int> availableQuestionCount() async {
    final countExp = database.questions.id.count();
    final query = database.selectOnly(database.questions)
      ..addColumns([countExp]);
    if (blockedQuestionIds.isNotEmpty) {
      query.where(database.questions.id.isNotIn(blockedQuestionIds));
    }
    final row = await query.getSingle();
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

  Future<void> saveLeaderboardPreferences({
    required bool optedIn,
    required String displayName,
  }) async {
    final alias = displayName.trim();
    if (optedIn) _validateLeaderboardAlias(alias);
    await database.transaction(() async {
      await database
          .into(database.appSettings)
          .insertOnConflictUpdate(
            AppSettingsCompanion.insert(
              key: 'leaderboard_opted_in',
              value: optedIn.toString(),
            ),
          );
      if (alias.isNotEmpty) {
        await database
            .into(database.appSettings)
            .insertOnConflictUpdate(
              AppSettingsCompanion.insert(
                key: 'leaderboard_display_name',
                value: alias,
              ),
            );
      }
      if (optedIn) {
        await (database.delete(database.appSettings)..where(
          (table) => table.key.equals('leaderboard_opt_out_pending'),
        )).go();
      } else {
        await database
            .into(database.appSettings)
            .insertOnConflictUpdate(
              AppSettingsCompanion.insert(
                key: 'leaderboard_opt_out_pending',
                value: 'true',
              ),
            );
      }
    });
    await _markCloudDataChanged();
  }

  Future<void> clearLeaderboardOptOutPending() async {
    await (database.delete(database.appSettings)
      ..where((table) => table.key.equals('leaderboard_opt_out_pending'))).go();
  }

  void _validateLeaderboardAlias(String alias) {
    if (alias.length < 3 ||
        alias.length > 24 ||
        !RegExp(
          r'^[A-Za-z0-9][A-Za-z0-9 ._-]{0,22}[A-Za-z0-9]$',
        ).hasMatch(alias)) {
      throw ArgumentError.value(
        alias,
        'displayName',
        'Use 3-24 letters, numbers, spaces, dots, underscores or hyphens; '
            'start and end with a letter or number.',
      );
    }
  }

  Future<Map<String, TopicConfidence>> loadTopicConfidence() async {
    final setting =
        await (database.select(database.appSettings)..where(
          (table) => table.key.equals('topic_confidence'),
        )).getSingleOrNull();
    if (setting == null) return const {};
    try {
      final decoded = jsonDecode(setting.value);
      if (decoded is! Map<String, dynamic>) return const {};
      return {
        for (final entry in decoded.entries)
          if (entry.value == TopicConfidence.confident.name ||
              entry.value == TopicConfidence.needsWork.name)
            entry.key: TopicConfidence.values.byName(entry.value as String),
      };
    } on FormatException {
      return const {};
    } on ArgumentError {
      return const {};
    }
  }

  Future<void> setTopicConfidence({
    required String subjectId,
    required String topic,
    required TopicConfidence? confidence,
  }) async {
    final key =
        '${subjectId.trim().toLowerCase()}|${topic.trim().toLowerCase()}';
    await database.transaction(() async {
      final current = await loadTopicConfidence();
      final updated = {...current};
      if (confidence == null) {
        updated.remove(key);
      } else {
        updated[key] = confidence;
      }
      await database
          .into(database.appSettings)
          .insertOnConflictUpdate(
            AppSettingsCompanion.insert(
              key: 'topic_confidence',
              value: jsonEncode({
                for (final entry in updated.entries)
                  entry.key: entry.value.name,
              }),
            ),
          );
    });
    await _markCloudDataChanged();
  }

  Future<bool> hasUnsyncedCloudData() async {
    final setting =
        await (database.select(database.appSettings)..where(
          (table) => table.key.equals('cloud_data_changed_at_ms'),
        )).getSingleOrNull();
    // Preserve pending changes from older app versions that stored a clock value.
    final changedGeneration = await loadCloudDataChangeGeneration();
    final syncedSetting =
        await (database.select(database.appSettings)..where(
          (table) => table.key.equals('cloud_data_synced_generation'),
        )).getSingleOrNull();
    final syncedGeneration = int.tryParse(syncedSetting?.value ?? '') ?? 0;
    return (setting != null && setting.value != 'clean') ||
        changedGeneration > syncedGeneration;
  }

  Future<int> loadCloudDataChangeGeneration() async {
    final setting =
        await (database.select(database.appSettings)..where(
          (table) => table.key.equals('cloud_data_change_generation'),
        )).getSingleOrNull();
    return int.tryParse(setting?.value ?? '') ?? 0;
  }

  Future<int?> loadCloudSyncRevision(String uid) async {
    final setting =
        await (database.select(database.appSettings)..where(
          (table) => table.key.equals('cloud_sync_server_revision_$uid'),
        )).getSingleOrNull();
    return int.tryParse(setting?.value ?? '');
  }

  Future<bool> shouldForceRemoteCloudSync() async {
    final setting =
        await (database.select(database.appSettings)..where(
          (table) => table.key.equals('cloud_data_force_remote_sync'),
        )).getSingleOrNull();
    return setting?.value == 'true';
  }

  Future<void> markCloudDataLocallyRestored() async {
    await database.transaction(() async {
      final nextGeneration = await loadCloudDataChangeGeneration() + 1;
      await database
          .into(database.appSettings)
          .insertOnConflictUpdate(
            AppSettingsCompanion.insert(
              key: 'cloud_data_change_generation',
              value: nextGeneration.toString(),
            ),
          );
      await database
          .into(database.appSettings)
          .insertOnConflictUpdate(
            AppSettingsCompanion.insert(
              key: 'cloud_data_changed_at_ms',
              value: 'dirty',
            ),
          );
      await (database.delete(database.appSettings)..where(
        (table) => table.key.equals('cloud_data_force_remote_sync'),
      )).go();
    });
  }

  Future<void> markCloudDataSynchronized({
    required String uid,
    required int revision,
    required int localGeneration,
  }) async {
    await database.transaction(() async {
      final currentGeneration = await loadCloudDataChangeGeneration();
      await database
          .into(database.appSettings)
          .insertOnConflictUpdate(
            AppSettingsCompanion.insert(
              key: 'cloud_data_synced_generation',
              value: localGeneration.toString(),
            ),
          );
      await database
          .into(database.appSettings)
          .insertOnConflictUpdate(
            AppSettingsCompanion.insert(
              key: 'cloud_data_changed_at_ms',
              value: currentGeneration == localGeneration ? 'clean' : 'dirty',
            ),
          );
      await database
          .into(database.appSettings)
          .insertOnConflictUpdate(
            AppSettingsCompanion.insert(
              key: 'cloud_sync_server_revision_$uid',
              value: revision.toString(),
            ),
          );
      await (database.delete(database.appSettings)..where(
        (table) => table.key.equals('cloud_data_force_remote_sync'),
      )).go();
    });
  }

  Future<Map<String, dynamic>> exportCloudData() async {
    final settings = await database.select(database.appSettings).get();
    final sessions = await database.select(database.studySessions).get();
    final bookmarks = await database.select(database.bookmarks).get();
    final deletedBookmarks = await loadDeletedBookmarkTombstones();
    final sessionData = <Map<String, dynamic>>[];
    for (final session in sessions) {
      final links =
          await (database.select(database.sessionQuestions)
                ..where((table) => table.sessionId.equals(session.id))
                ..orderBy([(table) => OrderingTerm.asc(table.position)]))
              .get();
      final answers =
          await (database.select(database.sessionAnswers)
            ..where((table) => table.sessionId.equals(session.id))).get();
      sessionData.add({
        'id': session.id,
        'startedAtMs': session.startedAtMs,
        'updatedAtMs': session.updatedAtMs,
        'currentIndex': session.currentIndex,
        'status': session.status,
        'mode': session.mode,
        'deadlineAtMs': session.deadlineAtMs,
        'pomodoroFocusSeconds': session.pomodoroFocusSeconds,
        'pomodoroBreakSeconds': session.pomodoroBreakSeconds,
        'pomodoroPhase': session.pomodoroPhase,
        'pomodoroCyclesCompleted': session.pomodoroCyclesCompleted,
        'questions': [
          for (final link in links)
            {'questionId': link.questionId, 'position': link.position},
        ],
        'answers': [
          for (final answer in answers)
            {
              'questionId': answer.questionId,
              'selectedOptionId': answer.selectedOptionId,
              'updatedAtMs': answer.updatedAtMs,
            },
        ],
      });
    }
    return {
      'schemaVersion': 1,
      'settings': {
        for (final setting in settings)
          if (!_isLocalOnlyCloudSetting(setting.key))
            setting.key: setting.value,
      },
      'sessions': sessionData,
      // Global bookmarks travel with the snapshot so a signed-in student keeps
      // them across devices. Bookmarks are a union across devices: importing a
      // snapshot never deletes a freshly saved bookmark.
      'bookmarks': [
        for (final bookmark in bookmarks)
          {
            'questionId': bookmark.questionId,
            'createdAtMs': bookmark.createdAtMs,
          },
      ],
      // Tombstones record deletions so a bookmark removed on one device is not
      // resurrected by a snapshot from a device that still has it.
      'deletedBookmarks': [
        for (final entry in deletedBookmarks.entries)
          {'questionId': entry.key, 'deletedAtMs': entry.value},
      ],
    };
  }

  static const _localOnlyCloudSettingKeys = {
    'bundled_questions_fingerprint',
    'welcome_completed',
    'cloud_data_changed_at_ms',
    'cloud_data_change_generation',
    'cloud_data_synced_generation',
    'cloud_data_force_remote_sync',
    'account_slot_1',
    'account_slot_2',
    // Bookmark tombstones travel as a dedicated snapshot field (see
    // [exportCloudData]) and merge with timestamps, so they must never be
    // overwritten wholesale by the generic settings loop.
    'deleted_bookmarks_v1',
  };

  bool _isLocalOnlyCloudSetting(String key) =>
      _localOnlyCloudSettingKeys.contains(key) ||
      key.startsWith('cloud_sync_server_revision_') ||
      key.startsWith('leaderboard_cache_');

  /// Key under which [StudyToolsRepository] stores flashcard schedules. These
  /// merge instead of replacing on sync (see [_mergeFlashcardsSetting]).
  static const _flashcardsSettingKey = 'study_tools_flashcards_v1';

  Future<void> importCloudData(
    Map<String, dynamic> data, {
    bool preferLocalSettings = false,
    bool preferLocalRecords = false,
    bool preferRemoteRecords = false,
  }) async {
    final settings = data['settings'];
    final sessions = data['sessions'];
    if (settings is! Map || sessions is! List) {
      throw const FormatException('Invalid cloud data snapshot.');
    }
    final bookmarks = data['bookmarks'];
    final deletedBookmarks = data['deletedBookmarks'];
    await database.transaction(() async {
      final localSettingRows =
          preferLocalSettings
              ? await database.select(database.appSettings).get()
              : const <AppSetting>[];
      final localSettingKeys = {for (final row in localSettingRows) row.key};
      for (final entry in settings.entries) {
        if (entry.key is! String || entry.value is! String) continue;
        final key = entry.key as String;
        if (_isLocalOnlyCloudSetting(key)) continue;
        if (key == _flashcardsSettingKey) {
          // Flashcard schedules merge as a union so a sync can never discard
          // cards another device has not seen yet.
          await _mergeFlashcardsSetting(entry.value as String);
          continue;
        }
        if (localSettingKeys.contains(key)) {
          continue;
        }
        await database
            .into(database.appSettings)
            .insertOnConflictUpdate(
              AppSettingsCompanion.insert(
                key: key,
                value: entry.value as String,
              ),
            );
      }
      for (final rawSession in sessions) {
        if (rawSession is! Map) continue;
        final id = rawSession['id'];
        if (id is! String || id.isEmpty) continue;
        final existing =
            await (database.select(database.studySessions)
              ..where((table) => table.id.equals(id))).getSingleOrNull();
        final remoteUpdatedAt = _cloudInt(rawSession['updatedAtMs']);
        final shouldApplyRemote =
            preferRemoteRecords || existing == null || !preferLocalRecords;
        if (shouldApplyRemote) {
          await database
              .into(database.studySessions)
              .insertOnConflictUpdate(
                StudySessionsCompanion.insert(
                  id: id,
                  startedAtMs: _cloudInt(rawSession['startedAtMs']),
                  updatedAtMs: remoteUpdatedAt,
                  currentIndex: Value(_cloudInt(rawSession['currentIndex'])),
                  status: Value(
                    rawSession['status'] as String? ?? 'in_progress',
                  ),
                  mode: Value(rawSession['mode'] as String? ?? 'practice'),
                  deadlineAtMs: Value(
                    _cloudNullableInt(rawSession['deadlineAtMs']),
                  ),
                  pomodoroFocusSeconds: Value(
                    _cloudNullableInt(rawSession['pomodoroFocusSeconds']),
                  ),
                  pomodoroBreakSeconds: Value(
                    _cloudNullableInt(rawSession['pomodoroBreakSeconds']),
                  ),
                  pomodoroPhase: Value(rawSession['pomodoroPhase'] as String?),
                  pomodoroCyclesCompleted: Value(
                    _cloudInt(rawSession['pomodoroCyclesCompleted']),
                  ),
                ),
              );
        }
        final questions = rawSession['questions'];
        if (shouldApplyRemote && questions is List) {
          for (final rawQuestion in questions) {
            if (rawQuestion is! Map || rawQuestion['questionId'] is! String) {
              continue;
            }
            await database
                .into(database.sessionQuestions)
                .insertOnConflictUpdate(
                  SessionQuestionsCompanion.insert(
                    sessionId: id,
                    questionId: rawQuestion['questionId'] as String,
                    position: _cloudInt(rawQuestion['position']),
                  ),
                );
          }
        }
        final answers = rawSession['answers'];
        if (answers is List) {
          for (final rawAnswer in answers) {
            if (rawAnswer is! Map || rawAnswer['questionId'] is! String) {
              continue;
            }
            final questionId = rawAnswer['questionId'] as String;
            final existingAnswer =
                await (database.select(database.sessionAnswers)..where(
                  (table) =>
                      table.sessionId.equals(id) &
                      table.questionId.equals(questionId),
                )).getSingleOrNull();
            final remoteAnswerAt = _cloudInt(rawAnswer['updatedAtMs']);
            if (existingAnswer != null && preferLocalRecords) continue;
            await database
                .into(database.sessionAnswers)
                .insertOnConflictUpdate(
                  SessionAnswersCompanion.insert(
                    sessionId: id,
                    questionId: questionId,
                    selectedOptionId: Value(
                      rawAnswer['selectedOptionId'] as String?,
                    ),
                    updatedAtMs: remoteAnswerAt,
                  ),
                );
          }
        }
      }
      if (bookmarks is List || deletedBookmarks is List) {
        await _mergeBookmarks(bookmarks, deletedBookmarks, preferRemoteRecords);
      }
    });
  }

  /// Merges a snapshot's bookmarks and tombstones with the local store.
  ///
  /// Deletions are tracked as tombstones so a bookmark removed on one device is
  /// not resurrected by a snapshot that still lists it. A tombstone only wins
  /// when it is at least as new as the bookmark it shadows, which lets a later
  /// re-bookmark survive while a plain deletion stays deleted. Bookmarks and
  /// tombstones both merge as unions, so unrelated bookmarks are never dropped.
  Future<void> _mergeBookmarks(
    dynamic bookmarks,
    dynamic deletedBookmarks,
    bool preferRemoteRecords,
  ) async {
    final mergedTombstones = await loadDeletedBookmarkTombstones();
    if (deletedBookmarks is List) {
      for (final rawTombstone in deletedBookmarks) {
        if (rawTombstone is! Map || rawTombstone['questionId'] is! String) {
          continue;
        }
        final questionId = rawTombstone['questionId'] as String;
        final deletedAtMs = _cloudInt(rawTombstone['deletedAtMs']);
        final current = mergedTombstones[questionId];
        if (current == null || deletedAtMs > current) {
          mergedTombstones[questionId] = deletedAtMs;
        }
      }
    }
    if (bookmarks is List) {
      for (final rawBookmark in bookmarks) {
        if (rawBookmark is! Map || rawBookmark['questionId'] is! String) {
          continue;
        }
        final questionId = rawBookmark['questionId'] as String;
        final createdAtMs = _cloudInt(rawBookmark['createdAtMs']);
        final tombstoneAt = mergedTombstones[questionId];
        if (tombstoneAt != null && tombstoneAt >= createdAtMs) {
          // A snapshot cannot restore a bookmark this device (or a newer
          // deletion) has already removed.
          continue;
        }
        final existing =
            await (database.select(database.bookmarks)..where(
              (table) => table.questionId.equals(questionId),
            )).getSingleOrNull();
        if (existing == null) {
          await database
              .into(database.bookmarks)
              .insert(
                BookmarksCompanion.insert(
                  questionId: questionId,
                  createdAtMs: createdAtMs,
                ),
              );
        } else if (preferRemoteRecords && existing.createdAtMs != createdAtMs) {
          await database
              .into(database.bookmarks)
              .insertOnConflictUpdate(
                BookmarksCompanion.insert(
                  questionId: questionId,
                  createdAtMs: createdAtMs,
                ),
              );
        }
      }
    }
    // Propagate deletions: drop any local bookmark a merged tombstone shadows.
    for (final entry in mergedTombstones.entries) {
      final local =
          await (database.select(database.bookmarks)..where(
            (table) => table.questionId.equals(entry.key),
          )).getSingleOrNull();
      if (local != null && entry.value >= local.createdAtMs) {
        await (database.delete(database.bookmarks)
          ..where((table) => table.questionId.equals(entry.key))).go();
      }
    }
    await _writeDeletedBookmarkTombstones(mergedTombstones);
  }

  /// Reads the bookmark tombstones persisted in app settings as `questionId`
  /// to `deletedAtMs` pairs.
  Future<Map<String, int>> loadDeletedBookmarkTombstones() async {
    final setting =
        await (database.select(database.appSettings)..where(
          (table) => table.key.equals('deleted_bookmarks_v1'),
        )).getSingleOrNull();
    if (setting == null) return <String, int>{};
    try {
      final decoded = jsonDecode(setting.value);
      if (decoded is! Map) return <String, int>{};
      return {
        for (final entry in decoded.entries)
          if (entry.key is String && entry.value is num)
            entry.key as String: (entry.value as num).toInt(),
      };
    } on FormatException {
      return <String, int>{};
    }
  }

  Future<void> _writeDeletedBookmarkTombstones(
    Map<String, int> tombstones,
  ) async {
    if (tombstones.isEmpty) {
      await (database.delete(database.appSettings)
        ..where((table) => table.key.equals('deleted_bookmarks_v1'))).go();
      return;
    }
    await database
        .into(database.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(
            key: 'deleted_bookmarks_v1',
            value: jsonEncode(tombstones),
          ),
        );
  }

  /// Merges a remote flashcard store into the local one as a union. A card on
  /// only one side is kept; a card on both sides keeps the more advanced
  /// schedule, so a sync never drops flashcards this device has not shared yet.
  Future<void> _mergeFlashcardsSetting(String remoteJson) async {
    final localRow =
        await (database.select(database.appSettings)..where(
          (table) => table.key.equals(_flashcardsSettingKey),
        )).getSingleOrNull();
    final merged = _mergeFlashcardSchedules(localRow?.value, remoteJson);
    await database
        .into(database.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(
            key: _flashcardsSettingKey,
            value: merged,
          ),
        );
  }

  String _mergeFlashcardSchedules(String? localJson, String remoteJson) {
    final local = _decodeFlashcardSchedules(localJson);
    final remote = _decodeFlashcardSchedules(remoteJson);
    final merged = <String, dynamic>{...remote};
    for (final entry in local.entries) {
      final other = remote[entry.key];
      if (other == null || _isNewerFlashcard(entry.value, other)) {
        merged[entry.key] = entry.value;
      }
    }
    return jsonEncode(merged);
  }

  Map<String, dynamic> _decodeFlashcardSchedules(String? raw) {
    if (raw == null) return <String, dynamic>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return <String, dynamic>{};
      return {
        for (final entry in decoded.entries)
          if (entry.key is String && entry.value is Map)
            entry.key as String: Map<String, dynamic>.from(entry.value as Map),
      };
    } on FormatException {
      return <String, dynamic>{};
    } on TypeError {
      return <String, dynamic>{};
    }
  }

  /// True when [candidate] should win over [incumbent]. A reviewed schedule
  /// beats one that was never reviewed; otherwise the later timestamp wins.
  bool _isNewerFlashcard(dynamic candidate, dynamic incumbent) {
    final candidateReviewed = _flashcardReviewedAt(candidate);
    final incumbentReviewed = _flashcardReviewedAt(incumbent);
    if (candidateReviewed != null && incumbentReviewed != null) {
      return candidateReviewed >= incumbentReviewed;
    }
    if (candidateReviewed != null) return true;
    if (incumbentReviewed != null) return false;
    return _flashcardDueAt(candidate) >= _flashcardDueAt(incumbent);
  }

  int? _flashcardReviewedAt(dynamic schedule) {
    if (schedule is! Map) return null;
    final reviewed = schedule['reviewedAtMs'];
    return reviewed is num && reviewed > 0 ? reviewed.toInt() : null;
  }

  int _flashcardDueAt(dynamic schedule) {
    if (schedule is! Map) return 0;
    final due = schedule['dueAtMs'];
    return due is num ? due.toInt() : 0;
  }

  int _cloudInt(dynamic value) => value is int ? value : int.parse('$value');

  int? _cloudNullableInt(dynamic value) =>
      value == null ? null : _cloudInt(value);

  /// Records that local study data changed so the next cloud sync uploads it.
  /// Exposed for collaborators (for example the flashcard store) that write
  /// syncable data without going through this repository.
  Future<void> markCloudDataChanged() => _markCloudDataChanged();

  Future<void> _markCloudDataChanged() async {
    await database.transaction(() async {
      final nextGeneration = await loadCloudDataChangeGeneration() + 1;
      await database
          .into(database.appSettings)
          .insertOnConflictUpdate(
            AppSettingsCompanion.insert(
              key: 'cloud_data_change_generation',
              value: nextGeneration.toString(),
            ),
          );
      await database
          .into(database.appSettings)
          .insertOnConflictUpdate(
            AppSettingsCompanion.insert(
              key: 'cloud_data_changed_at_ms',
              value: 'dirty',
            ),
          );
    });
  }

  /// Aggregates study progress entirely in SQLite. This used to load every
  /// answer, question, and completed-session row into memory, which grew
  /// without bound as a student practised; the aggregate queries keep RAM
  /// usage flat regardless of history size.
  Future<StudyProgress> loadStudyProgress() async {
    final now = DateTime.now();
    final tzOffsetMs = now.timeZoneOffset.inMilliseconds;
    final correctRow =
        await database
            .customSelect(
              'SELECT COUNT(*) AS total FROM session_answers AS a '
              'INNER JOIN questions AS q ON q.id = a.question_id '
              'WHERE a.selected_option_id IS NOT NULL '
              'AND a.selected_option_id = q.correct_option_id',
            )
            .getSingle();
    final correctAnswers = correctRow.read<int>('total');
    final sessionsRow =
        await database
            .customSelect(
              'SELECT COUNT(*) AS total FROM study_sessions '
              'WHERE status = ?',
              variables: [Variable.withString('completed')],
            )
            .getSingle();
    final completedSessions = sessionsRow.read<int>('total');

    final confidence = await loadTopicConfidence();
    final confidentTopics =
        confidence.values
            .where((state) => state == TopicConfidence.confident)
            .length;

    // Distinct local calendar days with an answered question, aggregated in
    // SQLite so the row count stays bounded by the number of active days.
    final dayRows =
        await database
            .customSelect(
              'SELECT DISTINCT (updated_at_ms + ?) / 86400000 AS day '
              'FROM session_answers '
              'WHERE selected_option_id IS NOT NULL',
              variables: [Variable.withInt(tzOffsetMs)],
            )
            .get();
    final activityDays = <int>{for (final row in dayRows) row.read<int>('day')};
    final activitySetting =
        await (database.select(database.appSettings)..where(
          (table) => table.key.equals('study_activity_dates'),
        )).getSingleOrNull();
    if (activitySetting != null) {
      try {
        final decoded = jsonDecode(activitySetting.value);
        if (decoded is List<dynamic>) {
          for (final value in decoded.whereType<String>()) {
            final date = DateTime.tryParse(value);
            if (date != null) {
              activityDays.add(
                (date.millisecondsSinceEpoch + tzOffsetMs) ~/ 86400000,
              );
            }
          }
        }
      } on FormatException {
        // Answer days remain available if the compact date ledger is bad.
      }
    }

    var streak = 0;
    var cursor = (now.millisecondsSinceEpoch + tzOffsetMs) ~/ 86400000;
    if (!activityDays.contains(cursor)) {
      cursor -= 1;
    }
    while (activityDays.contains(cursor)) {
      streak++;
      cursor -= 1;
    }
    final bestStreakSetting =
        await (database.select(database.appSettings)..where(
          (table) => table.key.equals('best_streak_days'),
        )).getSingleOrNull();
    final savedBestStreak = int.tryParse(bestStreakSetting?.value ?? '') ?? 0;
    final bestStreak = streak > savedBestStreak ? streak : savedBestStreak;
    if (bestStreak > savedBestStreak) {
      await database
          .into(database.appSettings)
          .insertOnConflictUpdate(
            AppSettingsCompanion.insert(
              key: 'best_streak_days',
              value: bestStreak.toString(),
            ),
          );
    }

    final weekStartMs =
        DateTime(now.year, now.month, now.day)
            .subtract(Duration(days: now.weekday - DateTime.monday))
            .millisecondsSinceEpoch;
    final weeklyCorrectRow =
        await database
            .customSelect(
              'SELECT COUNT(*) AS total FROM session_answers AS a '
              'INNER JOIN questions AS q ON q.id = a.question_id '
              'WHERE a.selected_option_id IS NOT NULL '
              'AND a.updated_at_ms >= ? '
              'AND a.selected_option_id = q.correct_option_id',
              variables: [Variable.withInt(weekStartMs)],
            )
            .getSingle();
    final weeklyCorrectAnswers = weeklyCorrectRow.read<int>('total');
    final weeklySessionsRow =
        await database
            .customSelect(
              'SELECT COUNT(*) AS total FROM study_sessions AS s '
              'WHERE s.status = ? AND s.updated_at_ms >= ? '
              'AND EXISTS (SELECT 1 FROM session_answers AS a '
              'WHERE a.session_id = s.id '
              'AND a.selected_option_id IS NOT NULL '
              'AND a.updated_at_ms >= ?)',
              variables: [
                Variable.withString('completed'),
                Variable.withInt(weekStartMs),
                Variable.withInt(weekStartMs),
              ],
            )
            .getSingle();
    final weeklyCompletedSessions = weeklySessionsRow.read<int>('total');

    final streakBonusXp = StreakReward.bonusXpForBestStreak(bestStreak);
    return StudyProgress(
      xp:
          correctAnswers * 10 +
          completedSessions * 25 +
          confidentTopics * 15 +
          streakBonusXp,
      weeklyXp: weeklyCorrectAnswers * 10 + weeklyCompletedSessions * 25,
      streakDays: streak,
      bestStreakDays: bestStreak,
      streakBonusXp: streakBonusXp,
      completedSessions: completedSessions,
      correctAnswers: correctAnswers,
    );
  }

  Future<List<SubjectInfo>> availableSubjects() async {
    final subjectExp = database.questions.subjectId;
    final countExp = database.questions.id.count();
    final query = database.selectOnly(database.questions)
      ..addColumns([subjectExp, countExp]);
    if (blockedQuestionIds.isNotEmpty) {
      query.where(database.questions.id.isNotIn(blockedQuestionIds));
    }
    final rows =
        await (query
              ..groupBy([subjectExp])
              ..orderBy([OrderingTerm.asc(subjectExp)]))
            .get();
    return [
      for (final row in rows)
        SubjectInfo(
          id: row.read(subjectExp)!,
          name: displaySubjectName(row.read(subjectExp)!),
          questionCount: row.read(countExp) ?? 0,
        ),
    ];
  }

  /// Per-topic accuracy, aggregated entirely in SQLite. This used to load
  /// every answer and question row into memory, which grew without bound
  /// as a student practised; the aggregate query keeps RAM usage flat
  /// regardless of history size.
  /// Questions whose answer key is academically quarantined are excluded from
  /// both the attempted and correct counts, so a disputed key can never move a
  /// topic's validated accuracy. Original answers are left untouched.
  Future<List<TopicStat>> topicPerformance() async {
    final quarantineIds = academicQuarantineQuestionIds.toList();
    final exclusion =
        quarantineIds.isEmpty
            ? ''
            : ' AND q.id NOT IN (${List.filled(quarantineIds.length, '?').join(', ')})';
    final rows =
        await database
            .customSelect(
              'SELECT q.subject_id AS subjectId, q.topic AS topic, '
              'COUNT(*) AS attempted, '
              'SUM(CASE WHEN a.selected_option_id = q.correct_option_id '
              'THEN 1 ELSE 0 END) AS correct '
              'FROM session_answers AS a '
              'INNER JOIN questions AS q ON q.id = a.question_id '
              'WHERE a.selected_option_id IS NOT NULL'
              '$exclusion '
              'GROUP BY q.subject_id, q.topic',
              variables: [
                for (final id in quarantineIds) Variable.withString(id),
              ],
            )
            .get();
    final stats = [
      for (final row in rows)
        TopicStat(
          topic: row.read<String>('topic'),
          subjectId: row.read<String>('subjectId'),
          attempted: row.read<int>('attempted'),
          correct: row.readNullable<int>('correct') ?? 0,
        ),
    ]..sort((a, b) => a.accuracy.compareTo(b.accuracy));
    return stats;
  }

  /// Coverage of every topic in the syllabus registry: how many
  /// questions exist in the local pack and how much was attempted.
  Future<List<TopicCoverage>> syllabusCoverage(
    List<SyllabusSubject> syllabus,
  ) async {
    final subjectExp = database.questions.subjectId;
    final topicExp = database.questions.topic;
    final countExp = database.questions.id.count();
    final availableQuery = database.selectOnly(database.questions)
      ..addColumns([subjectExp, topicExp, countExp]);
    if (blockedQuestionIds.isNotEmpty) {
      availableQuery.where(database.questions.id.isNotIn(blockedQuestionIds));
    }
    final availableRows =
        await (availableQuery..groupBy([subjectExp, topicExp])).get();
    final availableByTopic = <String, int>{
      for (final row in availableRows)
        '${row.read(subjectExp)!.toLowerCase()}|${row.read(topicExp)!.toLowerCase()}':
            row.read(countExp) ?? 0,
    };
    final performance = await topicPerformance();
    final performanceByTopic = <String, TopicStat>{
      for (final stat in performance)
        '${stat.subjectId.toLowerCase()}|${stat.topic.toLowerCase()}': stat,
    };
    TopicCoverage entryFor(SyllabusSubject subject, SyllabusTopic topic) {
      final key = '${subject.id.toLowerCase()}|${topic.name.toLowerCase()}';
      final stat = performanceByTopic[key];
      return TopicCoverage(
        subjectId: subject.id,
        subjectName: subject.name,
        topic: topic.name,
        available: availableByTopic[key] ?? 0,
        attempted: stat?.attempted ?? 0,
        correct: stat?.correct ?? 0,
      );
    }

    return [
      for (final subject in syllabus)
        for (final syllabusTopic in subject.topics)
          entryFor(subject, syllabusTopic),
    ];
  }

  Future<List<SessionSnapshot>> findActiveSessions() async {
    final sessions =
        await (database.select(database.studySessions)
              ..where((table) => table.status.equals('in_progress'))
              ..orderBy([(table) => OrderingTerm.desc(table.updatedAtMs)]))
            .get();
    final snapshots = <SessionSnapshot>[];
    for (final session in sessions) {
      final snapshot = await loadSession(session.id);
      if (snapshot != null) snapshots.add(snapshot);
    }
    return snapshots;
  }

  Future<SessionSnapshot?> findActiveSession() async {
    final sessions = await findActiveSessions();
    return sessions.isEmpty ? null : sessions.first;
  }

  Future<SessionSnapshot> startSession({
    int? questionLimit,
    String? subjectId,
    List<String>? subjectIds,
    Map<String, Set<String>>? topicsBySubject,
    Map<String, int>? subjectQuotas,
    SessionMode mode = SessionMode.practice,
    Duration? timeLimit,
    PomodoroPreset? pomodoroPreset,
    PomodoroConfig? pomodoroConfig,
  }) async {
    if (subjectIds != null && subjectId != null) {
      throw ArgumentError.value(
        subjectIds,
        'subjectIds',
        'Provide either subjectId or subjectIds, not both.',
      );
    }
    if (pomodoroConfig != null && pomodoroPreset != null) {
      throw ArgumentError.value(
        pomodoroConfig,
        'pomodoroConfig',
        'Provide either pomodoroPreset or pomodoroConfig, not both.',
      );
    }
    if (subjectQuotas != null) {
      if (questionLimit != null ||
          subjectId != null ||
          topicsBySubject != null ||
          (subjectIds != null && subjectIds.isNotEmpty)) {
        throw ArgumentError.value(
          subjectQuotas,
          'subjectQuotas',
          'Subject quotas cannot be combined with other selection filters.',
        );
      }
      if (subjectQuotas.isEmpty ||
          subjectQuotas.values.any((count) => count <= 0)) {
        throw ArgumentError.value(
          subjectQuotas,
          'subjectQuotas',
          'Provide a positive question count for at least one subject.',
        );
      }
    } else if (questionLimit != null && questionLimit <= 0) {
      throw ArgumentError.value(
        questionLimit,
        'questionLimit',
        'Must be greater than zero.',
      );
    }
    if (mode == SessionMode.timedMock &&
        (timeLimit == null || timeLimit.inMicroseconds <= 0)) {
      throw ArgumentError.value(
        timeLimit,
        'timeLimit',
        'Timed mock sessions require a positive duration.',
      );
    }
    if (mode == SessionMode.practice && timeLimit != null) {
      throw ArgumentError.value(
        timeLimit,
        'timeLimit',
        'Practice sessions cannot have a time limit.',
      );
    }
    if ((pomodoroPreset != null || pomodoroConfig != null) &&
        mode != SessionMode.practice) {
      throw ArgumentError.value(
        pomodoroPreset ?? pomodoroConfig,
        pomodoroPreset != null ? 'pomodoroPreset' : 'pomodoroConfig',
        'Pomodoro rhythms are only available for practice sessions.',
      );
    }

    final idExp = database.questions.id;
    final blockedIds = blockedQuestionIds;
    final selectedIds = <String>[];
    if (subjectQuotas != null) {
      // Full JAMB-style exams draw a fixed number of questions per subject and
      // keep them grouped, so the navigator reads as consecutive sections.
      for (final entry in subjectQuotas.entries) {
        final subjectQuery =
            database.selectOnly(database.questions)
              ..addColumns([idExp])
              ..where(database.questions.subjectId.equals(entry.key));
        if (blockedIds.isNotEmpty) {
          subjectQuery.where(database.questions.id.isNotIn(blockedIds));
        }
        final subjectRows = await subjectQuery.get();
        final subjectIds = [for (final row in subjectRows) row.read(idExp)!]
          ..shuffle();
        if (subjectIds.length < entry.value) {
          throw StateError(
            'Not enough eligible questions are available for '
            '${displaySubjectName(entry.key)}: need ${entry.value}, '
            'found ${subjectIds.length} after content-safety and academic '
            'quarantine.',
          );
        }
        selectedIds.addAll(subjectIds.take(entry.value));
      }
      if (selectedIds.isEmpty) {
        throw StateError('No eligible questions are available for this study.');
      }
    } else {
      final idQuery = database.selectOnly(database.questions)
        ..addColumns([idExp]);
      // All new selections exclude content-safety flags and Stage 3.7 academic
      // quarantine IDs. Their rows, keys and history remain intact.
      if (blockedIds.isNotEmpty) {
        idQuery.where(database.questions.id.isNotIn(blockedIds));
      }
      if (subjectId != null) {
        idQuery.where(database.questions.subjectId.equals(subjectId));
      } else if (subjectIds != null && subjectIds.isNotEmpty) {
        idQuery.where(database.questions.subjectId.isIn(subjectIds));
      }
      if (topicsBySubject != null) {
        final topicFilters = <Expression<bool>>[
          for (final entry in topicsBySubject.entries)
            if (entry.value.isNotEmpty)
              database.questions.subjectId.equals(entry.key) &
                  database.questions.topic.isIn(entry.value),
        ];
        if (topicFilters.isEmpty) {
          throw ArgumentError.value(
            topicsBySubject,
            'topicsBySubject',
            'Include at least one subject-topic pair.',
          );
        }
        idQuery.where(topicFilters.reduce((left, right) => left | right));
      }
      final idRows = await idQuery.get();
      if (idRows.isEmpty) {
        throw StateError('No eligible questions are available for this study.');
      }
      final requiredQuestionCount = questionLimit ?? 10;
      if (mode == SessionMode.timedMock &&
          idRows.length < requiredQuestionCount) {
        final scope =
            subjectId == null
                ? 'the selected subjects'
                : displaySubjectName(subjectId);
        throw StateError(
          'Not enough eligible questions are available for $scope: '
          'need $requiredQuestionCount, found ${idRows.length} after '
          'content-safety and academic quarantine.',
        );
      }
      selectedIds.addAll(
        ([for (final row in idRows) row.read(idExp)!]
          ..shuffle()).take(questionLimit ?? 10).toList(),
      );
    }
    final selectedRows =
        await (database.select(database.questions)
          ..where((table) => table.id.isIn(selectedIds))).get();
    final rowById = {for (final row in selectedRows) row.id: row};
    final selectedQuestions = [
      for (final idValue in selectedIds)
        if (rowById[idValue] case final row?) StudyQuestion.fromRow(row),
    ];

    final id = _uuid.v4();
    final now = DateTime.now().millisecondsSinceEpoch;
    // A Pomodoro rhythm may arrive as a built-in preset or as a custom config.
    // Both resolve to the same persisted session columns, so History and
    // analytics keep reading the session unchanged.
    final resolvedFocusSeconds =
        pomodoroPreset?.focusSeconds ?? pomodoroConfig?.focusSeconds;
    final resolvedBreakSeconds =
        pomodoroPreset?.breakSeconds ?? pomodoroConfig?.shortBreakSeconds;
    final deadlineAtMs =
        timeLimit != null
            ? now + timeLimit.inMilliseconds
            : resolvedFocusSeconds == null
            ? null
            : now + resolvedFocusSeconds * 1000;
    await database.transaction(() async {
      final activeSession =
          await (database.select(database.studySessions)
                ..where((table) => table.status.equals('in_progress'))
                ..limit(1))
              .getSingleOrNull();
      if (activeSession != null && !await _abandonIfUnusable(activeSession)) {
        throw StateError(
          'Resume or finish your existing session before starting another.',
        );
      }
      await database
          .into(database.studySessions)
          .insert(
            StudySessionsCompanion.insert(
              id: id,
              startedAtMs: now,
              updatedAtMs: now,
              mode: Value(mode.name),
              deadlineAtMs: Value(deadlineAtMs),
              pomodoroFocusSeconds: Value(resolvedFocusSeconds),
              pomodoroBreakSeconds: Value(resolvedBreakSeconds),
              pomodoroPhase: Value(
                resolvedFocusSeconds == null ? null : PomodoroPhase.focus.name,
              ),
            ),
          );
      await database.batch((batch) {
        batch.insertAll(database.sessionQuestions, [
          for (var index = 0; index < selectedQuestions.length; index++)
            SessionQuestionsCompanion.insert(
              sessionId: id,
              questionId: selectedQuestions[index].id,
              position: index,
            ),
        ]);
      });
    });
    await _markCloudDataChanged();
    return (await loadSession(id))!;
  }

  /// Saves or removes a question bookmark. Bookmarks are global, not tied to
  /// a single session, and survive app restarts.
  Future<void> toggleBookmark(String questionId) async {
    await database.transaction(() async {
      final existing =
          await (database.select(database.bookmarks)..where(
            (table) => table.questionId.equals(questionId),
          )).getSingleOrNull();
      final tombstones = await loadDeletedBookmarkTombstones();
      if (existing != null) {
        await (database.delete(database.bookmarks)
          ..where((table) => table.questionId.equals(questionId))).go();
        // Remember the removal so a cloud snapshot that still lists this
        // bookmark cannot silently restore it.
        tombstones[questionId] = DateTime.now().millisecondsSinceEpoch;
      } else {
        await database
            .into(database.bookmarks)
            .insert(
              BookmarksCompanion.insert(
                questionId: questionId,
                createdAtMs: DateTime.now().millisecondsSinceEpoch,
              ),
            );
        // A fresh bookmark supersedes any earlier tombstone for this question.
        tombstones.remove(questionId);
      }
      await _writeDeletedBookmarkTombstones(tombstones);
    });
    await _markCloudDataChanged();
  }

  Future<bool> isBookmarked(String questionId) async {
    final entry =
        await (database.select(database.bookmarks)..where(
          (table) => table.questionId.equals(questionId),
        )).getSingleOrNull();
    return entry != null;
  }

  /// Returns bookmarked questions newest-first. Pass [subjectId] and/or
  /// [topic] to restrict the results to one subject and/or one topic; the
  /// filters compose, so both may be supplied together.
  Future<List<BookmarkEntry>> loadBookmarks({
    String? subjectId,
    String? topic,
  }) async {
    final saved =
        await (database.select(database.bookmarks)
          ..orderBy([(table) => OrderingTerm.desc(table.createdAtMs)])).get();
    if (saved.isEmpty) return const [];
    final ids = saved.map((entry) => entry.questionId).toList();
    final query = database.select(database.questions)
      ..where((table) => table.id.isIn(ids));
    if (subjectId != null) {
      query.where((table) => table.subjectId.equals(subjectId));
    }
    if (topic != null) {
      query.where((table) => table.topic.equals(topic));
    }
    final rows = await query.get();
    final rowById = {for (final row in rows) row.id: row};
    return saved
        .where((entry) => rowById.containsKey(entry.questionId))
        .map(
          (entry) => BookmarkEntry(
            question: StudyQuestion.fromRow(rowById[entry.questionId]!),
            createdAtMs: entry.createdAtMs,
          ),
        )
        .toList()
      ..sort((a, b) => b.createdAtMs.compareTo(a.createdAtMs));
  }

  /// Distinct subject IDs that currently have at least one bookmark, for the
  /// subject filter chips on the Bookmarks screen.
  Future<List<String>> bookmarkSubjectIds() async {
    final entries = await loadBookmarks();
    return entries.map((entry) => entry.question.subjectId).toSet().toList()
      ..sort();
  }

  /// Distinct topic IDs among bookmarks. Pass [subjectId] to restrict the
  /// result to topics that appear within that subject; when [subjectId] is null
  /// topics across all bookmarks are returned. Mirrors [flashcardTopicIds].
  Future<List<String>> bookmarkTopicIds({String? subjectId}) async {
    final entries = await loadBookmarks(subjectId: subjectId);
    return entries.map((entry) => entry.question.topic).toSet().toList()
      ..sort();
  }

  Future<int> bookmarkCount() async {
    final rows = await database.select(database.bookmarks).get();
    return rows.length;
  }

  /// Starts a new practice session containing exactly [questionIds], in the
  /// given order. Used to "reopen" a saved bookmark.
  Future<SessionSnapshot> startSessionForQuestions({
    required List<String> questionIds,
    SessionMode mode = SessionMode.practice,
  }) async {
    if (questionIds.isEmpty) {
      throw ArgumentError.value(
        questionIds,
        'questionIds',
        'Provide at least one question to reopen.',
      );
    }
    if (mode == SessionMode.timedMock) {
      throw ArgumentError.value(
        mode,
        'mode',
        'Reopening bookmarks starts a practice session, not a timed mock.',
      );
    }
    final blockedIds = questionIds
        .where((questionId) => blockedQuestionIds.contains(questionId))
        .toList(growable: false);
    if (blockedIds.isNotEmpty) {
      throw StateError(
        'Blocked questions cannot be started in a new study session: '
        '${blockedIds.join(', ')}.',
      );
    }
    final id = _uuid.v4();
    final now = DateTime.now().millisecondsSinceEpoch;
    final selectedRows =
        await (database.select(database.questions)
          ..where((table) => table.id.isIn(questionIds))).get();
    final rowById = {for (final row in selectedRows) row.id: row};
    final missing = questionIds.where(
      (questionId) => !rowById.containsKey(questionId),
    );
    if (missing.isNotEmpty) {
      throw StateError(
        'Some bookmarked questions are no longer available: $missing',
      );
    }
    await database.transaction(() async {
      final activeSession =
          await (database.select(database.studySessions)
                ..where((table) => table.status.equals('in_progress'))
                ..limit(1))
              .getSingleOrNull();
      if (activeSession != null && !await _abandonIfUnusable(activeSession)) {
        throw StateError(
          'Resume or finish your existing session before starting another.',
        );
      }
      await database
          .into(database.studySessions)
          .insert(
            StudySessionsCompanion.insert(
              id: id,
              startedAtMs: now,
              updatedAtMs: now,
              mode: Value(mode.name),
              deadlineAtMs: const Value(null),
            ),
          );
      await database.batch((batch) {
        batch.insertAll(database.sessionQuestions, [
          for (var index = 0; index < questionIds.length; index++)
            SessionQuestionsCompanion.insert(
              sessionId: id,
              questionId: questionIds[index],
              position: index,
            ),
        ]);
      });
    });
    await _markCloudDataChanged();
    return (await loadSession(id))!;
  }

  /// Advances an expired Pomodoro phase, or skips the current break early.
  /// Completing a focus phase increments the number of finished focus blocks.
  Future<void> advancePomodoroPhase({
    required String sessionId,
    bool skipBreak = false,
  }) async {
    await database.transaction(() async {
      final session =
          await (database.select(database.studySessions)
            ..where((table) => table.id.equals(sessionId))).getSingleOrNull();
      if (session == null) throw StateError('Study session was not found.');
      final phase = pomodoroPhaseFromStorage(session.pomodoroPhase);
      final focusSeconds = session.pomodoroFocusSeconds;
      final breakSeconds = session.pomodoroBreakSeconds;
      final deadlineAtMs = session.deadlineAtMs;
      if (session.status != 'in_progress' ||
          session.mode != SessionMode.practice.name ||
          phase == null ||
          focusSeconds == null ||
          breakSeconds == null ||
          deadlineAtMs == null) {
        throw StateError('This practice session has no active Pomodoro timer.');
      }

      final now = DateTime.now().millisecondsSinceEpoch;
      final maySkipBreak = skipBreak && phase == PomodoroPhase.breakTime;
      if (now < deadlineAtMs && !maySkipBreak) {
        throw StateError('The current Pomodoro phase has not ended yet.');
      }

      final nextPhase =
          phase == PomodoroPhase.focus
              ? PomodoroPhase.breakTime
              : PomodoroPhase.focus;
      final nextDurationSeconds =
          nextPhase == PomodoroPhase.focus ? focusSeconds : breakSeconds;
      await (database.update(database.studySessions)
        ..where((table) => table.id.equals(sessionId))).write(
        StudySessionsCompanion(
          pomodoroPhase: Value(nextPhase.name),
          deadlineAtMs: Value(now + nextDurationSeconds * 1000),
          pomodoroCyclesCompleted: Value(
            session.pomodoroCyclesCompleted +
                (phase == PomodoroPhase.focus ? 1 : 0),
          ),
          updatedAtMs: Value(now),
        ),
      );
    });
    await _markCloudDataChanged();
  }

  Future<SessionSnapshot?> loadSession(String sessionId) async {
    final session =
        await (database.select(database.studySessions)
          ..where((table) => table.id.equals(sessionId))).getSingleOrNull();
    if (session == null) return null;

    final links =
        await (database.select(database.sessionQuestions)
              ..where((table) => table.sessionId.equals(sessionId))
              ..orderBy([(table) => OrderingTerm.asc(table.position)]))
            .get();
    final questionIds = links.map((link) => link.questionId).toList();
    final rows =
        questionIds.isEmpty
            ? <Question>[]
            : await (database.select(database.questions)
              ..where((table) => table.id.isIn(questionIds))).get();
    final rowById = {for (final row in rows) row.id: row};
    final questions = [
      for (final link in links)
        if (rowById[link.questionId] case final row?)
          StudyQuestion.fromRow(row),
    ];
    final answerRows =
        await (database.select(database.sessionAnswers)
          ..where((table) => table.sessionId.equals(sessionId))).get();
    final flagRows =
        await (database.select(database.sessionFlags)
          ..where((table) => table.sessionId.equals(sessionId))).get();
    return SessionSnapshot(
      id: session.id,
      questions: questions,
      currentIndex: session.currentIndex.clamp(
        0,
        questions.isEmpty ? 0 : questions.length - 1,
      ),
      answers: {
        for (final answer in answerRows)
          answer.questionId: answer.selectedOptionId,
      },
      flaggedQuestions: {for (final flag in flagRows) flag.questionId},
      status: session.status,
      startedAt: DateTime.fromMillisecondsSinceEpoch(session.startedAtMs),
      mode: sessionModeFromStorage(session.mode),
      expectedQuestionCount: links.length,
      deadlineAt:
          session.deadlineAtMs == null
              ? null
              : DateTime.fromMillisecondsSinceEpoch(session.deadlineAtMs!),
      pomodoroFocusSeconds: session.pomodoroFocusSeconds,
      pomodoroBreakSeconds: session.pomodoroBreakSeconds,
      pomodoroPhase: pomodoroPhaseFromStorage(session.pomodoroPhase),
      pomodoroCyclesCompleted: session.pomodoroCyclesCompleted,
    );
  }

  Future<void> saveAnswer({
    required String sessionId,
    required String questionId,
    required String? optionId,
  }) async {
    await database.transaction(() async {
      final now = DateTime.now().millisecondsSinceEpoch;
      await _ensureSessionCanBeEdited(sessionId, now);
      final sessionQuestion =
          await (database.select(database.sessionQuestions)..where(
            (table) =>
                table.sessionId.equals(sessionId) &
                table.questionId.equals(questionId),
          )).getSingleOrNull();
      if (sessionQuestion == null) {
        throw StateError('This question is not part of the study session.');
      }
      if (optionId != null) {
        final question =
            await (database.select(
              database.questions,
            )..where((table) => table.id.equals(questionId))).getSingleOrNull();
        final options =
            question == null
                ? const <dynamic>[]
                : jsonDecode(question.optionsJson) as List<dynamic>;
        if (!options.any(
          (option) =>
              option is Map<String, dynamic> && option['id'] == optionId,
        )) {
          throw ArgumentError.value(optionId, 'optionId', 'Unknown option.');
        }
      }
      await database
          .into(database.sessionAnswers)
          .insertOnConflictUpdate(
            SessionAnswersCompanion.insert(
              sessionId: sessionId,
              questionId: questionId,
              selectedOptionId: Value(optionId),
              updatedAtMs: now,
            ),
          );
      await (database.update(database.studySessions)..where(
        (table) => table.id.equals(sessionId),
      )).write(StudySessionsCompanion(updatedAtMs: Value(now)));
      if (optionId != null) await _recordStudyActivity(now);
    });
    await _markCloudDataChanged();
  }

  /// Flags or unflags a question for review before submitting the exam.
  Future<void> setFlagged({
    required String sessionId,
    required String questionId,
    required bool flagged,
  }) async {
    await database.transaction(() async {
      final now = DateTime.now().millisecondsSinceEpoch;
      await _ensureSessionCanBeEdited(sessionId, now);
      final sessionQuestion =
          await (database.select(database.sessionQuestions)..where(
            (table) =>
                table.sessionId.equals(sessionId) &
                table.questionId.equals(questionId),
          )).getSingleOrNull();
      if (sessionQuestion == null) {
        throw StateError('This question is not part of the study session.');
      }
      if (flagged) {
        await database
            .into(database.sessionFlags)
            .insertOnConflictUpdate(
              SessionFlagsCompanion.insert(
                sessionId: sessionId,
                questionId: questionId,
                updatedAtMs: now,
              ),
            );
      } else {
        await (database.delete(database.sessionFlags)..where(
          (table) =>
              table.sessionId.equals(sessionId) &
              table.questionId.equals(questionId),
        )).go();
      }
      await (database.update(database.studySessions)..where(
        (table) => table.id.equals(sessionId),
      )).write(StudySessionsCompanion(updatedAtMs: Value(now)));
    });
    await _markCloudDataChanged();
  }

  Future<void> _recordStudyActivity(int timestampMs) async {
    const key = 'study_activity_dates';
    final existing =
        await (database.select(database.appSettings)
          ..where((table) => table.key.equals(key))).getSingleOrNull();
    final dates = <String>{};
    if (existing != null) {
      try {
        final decoded = jsonDecode(existing.value);
        if (decoded is List<dynamic>) {
          for (final value in decoded.whereType<String>()) {
            final parsed = DateTime.tryParse(value);
            if (parsed != null) dates.add(_dateKey(parsed));
          }
        }
      } on FormatException {
        // Replace corrupted activity state with the date recorded below.
      }
    }
    final date = DateTime.fromMillisecondsSinceEpoch(timestampMs);
    dates.add(_dateKey(date));
    final cutoff = DateTime(
      date.year,
      date.month,
      date.day,
    ).subtract(const Duration(days: 400));
    final orderedDates = dates.toList()..sort();
    var firstDayOfLatestRun = DateTime.parse(orderedDates.last);
    while (dates.contains(
      _dateKey(firstDayOfLatestRun.subtract(const Duration(days: 1))),
    )) {
      firstDayOfLatestRun = firstDayOfLatestRun.subtract(
        const Duration(days: 1),
      );
    }
    dates.removeWhere((value) {
      final parsed = DateTime.tryParse(value);
      return parsed == null ||
          (parsed.isBefore(cutoff) && parsed.isBefore(firstDayOfLatestRun));
    });
    await database
        .into(database.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(
            key: key,
            value: jsonEncode(dates.toList()..sort()),
          ),
        );
  }

  String _dateKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  Future<void> updateCurrentIndex({
    required String sessionId,
    required int index,
  }) async {
    await database.transaction(() async {
      final now = DateTime.now().millisecondsSinceEpoch;
      await _ensureSessionCanBeEdited(sessionId, now);
      await (database.update(database.studySessions)
        ..where((table) => table.id.equals(sessionId))).write(
        StudySessionsCompanion(
          currentIndex: Value(index),
          updatedAtMs: Value(now),
        ),
      );
    });
    await _markCloudDataChanged();
  }

  Future<void> _ensureSessionCanBeEdited(String sessionId, int now) async {
    final session =
        await (database.select(database.studySessions)
          ..where((table) => table.id.equals(sessionId))).getSingleOrNull();
    if (session == null) throw StateError('Study session was not found.');
    if (session.status != 'in_progress') {
      throw StateError('This study session has already been completed.');
    }
    if (session.mode == SessionMode.timedMock.name &&
        (session.deadlineAtMs == null || now >= session.deadlineAtMs!)) {
      throw StateError('The timed exam has ended.');
    }
  }

  Future<void> completeSession(String sessionId) async {
    await (database.update(database.studySessions)
      ..where((table) => table.id.equals(sessionId))).write(
      StudySessionsCompanion(
        status: const Value('completed'),
        updatedAtMs: Value(DateTime.now().millisecondsSinceEpoch),
      ),
    );
    await _markCloudDataChanged();
  }

  /// Ends an in-progress session without marking it. The session row, its
  /// answers and its flagged questions are preserved so History and analytics
  /// stay accurate; only the status changes so the session stops blocking new
  /// practice or mock exams. Idempotent: completed sessions are left untouched.
  Future<void> abandonSession(String sessionId) async {
    await (database.update(database.studySessions)..where(
      (table) =>
          table.id.equals(sessionId) & table.status.equals('in_progress'),
    )).write(
      StudySessionsCompanion(
        status: const Value('abandoned'),
        updatedAtMs: Value(DateTime.now().millisecondsSinceEpoch),
      ),
    );
    await _markCloudDataChanged();
  }

  /// Returns true when an in-progress session can never be opened again, and
  /// has therefore been abandoned so it no longer locks the student out of
  /// every other exam. A session is unusable when it is an expired timed mock
  /// or when none of its linked questions can be retrieved from the local bank.
  /// Valid sessions are left untouched and continue to block by design.
  Future<bool> _abandonIfUnusable(StudySession session) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final isExpiredMock =
        session.mode == SessionMode.timedMock.name &&
        (session.deadlineAtMs == null || now >= session.deadlineAtMs!);

    final links =
        await (database.select(database.sessionQuestions)
          ..where((table) => table.sessionId.equals(session.id))).get();
    var resolvable = 0;
    if (links.isNotEmpty) {
      final countExp = database.questions.id.count();
      final row =
          await (database.selectOnly(database.questions)
                ..addColumns([countExp])
                ..where(
                  database.questions.id.isIn([
                    for (final link in links) link.questionId,
                  ]),
                ))
              .getSingle();
      resolvable = row.read(countExp) ?? 0;
    }
    if (!isExpiredMock && resolvable > 0) return false;

    await (database.update(database.studySessions)
      ..where((table) => table.id.equals(session.id))).write(
      StudySessionsCompanion(
        status: const Value('abandoned'),
        updatedAtMs: Value(now),
      ),
    );
    return true;
  }

  Future<bool> hasCompletedOnboarding() async {
    final setting =
        await (database.select(database.appSettings)..where(
          (table) => table.key.equals('onboarding_completed'),
        )).getSingleOrNull();
    return setting?.value == 'true';
  }

  Future<OnboardingPreferences?> loadOnboardingPreferences() async {
    final setting =
        await (database.select(database.appSettings)..where(
          (table) => table.key.equals('onboarding_preferences'),
        )).getSingleOrNull();
    if (setting == null) return null;
    try {
      final decoded = jsonDecode(setting.value);
      if (decoded is! Map<String, dynamic>) return null;
      return OnboardingPreferences.fromJson(decoded);
    } on FormatException {
      return null;
    }
  }

  Future<void> saveOnboardingPreferences(OnboardingPreferences prefs) async {
    await database.transaction(() async {
      await database
          .into(database.appSettings)
          .insertOnConflictUpdate(
            AppSettingsCompanion.insert(
              key: 'onboarding_preferences',
              value: jsonEncode(prefs.toJson()),
            ),
          );
      await database
          .into(database.appSettings)
          .insertOnConflictUpdate(
            AppSettingsCompanion.insert(
              key: 'onboarding_completed',
              value: 'true',
            ),
          );
    });
    await _markCloudDataChanged();
  }
}
