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

  /// Adds newly bundled IDs without rewriting question content used by attempts.
  /// Verified mappings are human decisions and remain authoritative across
  /// pack refreshes. Changed verified content is marked for review instead of
  /// silently downgrading the decision.
  Future<void> syncBundledQuestions(List<StudyQuestion> samples) async {
    await database.transaction(() async {
      for (final question in samples) {
        final existing =
            await (database.select(database.questions)
              ..where((row) => row.id.equals(question.id))).getSingleOrNull();
        if (existing == null) {
          await database
              .into(database.questions)
              .insert(
                QuestionsCompanion.insert(
                  id: question.id,
                  exam: const Value('JAMB_UTME'),
                  subjectId: question.subjectId,
                  topic: question.topic,
                  topicId: Value(question.topicId),
                  mappingStatus: Value(question.mappingStatus),
                  mappingConfidence: Value(question.mappingConfidence),
                  sourceStatus: Value(question.sourceStatus),
                  prompt: question.prompt,
                  optionsJson: jsonEncode(
                    question.options.map((option) => option.toJson()).toList(),
                  ),
                  correctOptionId: question.correctOptionId,
                  explanation: question.explanation,
                  sourceLabel: question.sourceLabel,
                  schemaVersion: const Value(1),
                ),
              );
          await _saveMappingReviewMetadata(question);
          continue;
        }
        if (existing.mappingStatus == 'verified') {
          if (_questionContentChanged(existing, question)) {
            await (database.update(database.questions)
              ..where((row) => row.id.equals(question.id))).write(
              const QuestionsCompanion(mappingStatus: Value('needs_review')),
            );
            await _saveMappingReviewMetadata(
              question,
              status: 'needs_review',
              reviewedBy: await _storedReviewer(question.id, 'reviewedBy'),
              reviewedAt: await _storedReviewer(question.id, 'reviewedAt'),
            );
          }
          continue;
        }
        await (database.update(database.questions)
          ..where((row) => row.id.equals(question.id))).write(
          QuestionsCompanion(
            topicId: Value(question.topicId),
            mappingStatus: Value(question.mappingStatus),
            mappingConfidence: Value(question.mappingConfidence),
            sourceStatus: Value(question.sourceStatus),
          ),
        );
        await _saveMappingReviewMetadata(question);
      }
    });
  }

  bool _questionContentChanged(Question existing, StudyQuestion incoming) {
    final options = jsonEncode(
      incoming.options.map((option) => option.toJson()).toList(),
    );
    return existing.subjectId != incoming.subjectId ||
        existing.topic != incoming.topic ||
        existing.prompt != incoming.prompt ||
        existing.optionsJson != options ||
        existing.correctOptionId != incoming.correctOptionId ||
        existing.explanation != incoming.explanation ||
        existing.sourceLabel != incoming.sourceLabel;
  }

  String _mappingReviewKey(String questionId) =>
      'question_mapping_review:$questionId';

  Future<String?> _storedReviewer(String questionId, String field) async {
    final row =
        await (database.select(database.appSettings)..where(
          (setting) => setting.key.equals(_mappingReviewKey(questionId)),
        )).getSingleOrNull();
    if (row == null) return null;
    try {
      final decoded = jsonDecode(row.value);
      return decoded is Map<String, dynamic> ? decoded[field] as String? : null;
    } on FormatException {
      return null;
    }
  }

  Future<void> _saveMappingReviewMetadata(
    StudyQuestion question, {
    String? status,
    String? reviewedBy,
    String? reviewedAt,
  }) async {
    await database
        .into(database.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(
            key: _mappingReviewKey(question.id),
            value: jsonEncode({
              'status': status ?? question.mappingReviewStatus,
              'reviewedBy': reviewedBy ?? question.mappingReviewedBy,
              'reviewedAt': reviewedAt ?? question.mappingReviewedAt,
            }),
          ),
        );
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
    final metadataSetting =
        await (database.select(database.appSettings)..where(
          (table) => table.key.equals('canonical_question_metadata_version'),
        )).getSingleOrNull();
    if (setting?.value == fingerprint &&
        metadataSetting?.value == '1' &&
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
    await database
        .into(database.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(
            key: 'canonical_question_metadata_version',
            value: '1',
          ),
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

  Future<bool> isQuestionBookmarked(String questionId) async {
    final row =
        await (database.select(database.questionBookmarks)..where(
          (bookmark) => bookmark.questionId.equals(questionId),
        )).getSingleOrNull();
    return row != null;
  }

  Future<List<StudyQuestion>> loadBookmarkedQuestions() async {
    final bookmarks =
        await (database.select(database.questionBookmarks)..orderBy([
          (bookmark) => OrderingTerm.desc(bookmark.updatedAtMs),
        ])).get();
    if (bookmarks.isEmpty) return const <StudyQuestion>[];
    final questions =
        await (database.select(database.questions)..where(
          (question) => question.id.isIn(
            bookmarks.map((bookmark) => bookmark.questionId),
          ),
        )).get();
    final byId = {for (final question in questions) question.id: question};
    return [
      for (final bookmark in bookmarks)
        if (byId[bookmark.questionId] case final question?)
          StudyQuestion.fromRow(question),
    ];
  }

  Future<void> bookmarkQuestion(String questionId, {int? nowMs}) async {
    final question =
        await (database.select(database.questions)
          ..where((row) => row.id.equals(questionId))).getSingleOrNull();
    if (question == null) throw StateError('Question was not found.');
    final now = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    final existing =
        await (database.select(database.questionBookmarks)..where(
          (bookmark) => bookmark.questionId.equals(questionId),
        )).getSingleOrNull();
    await database
        .into(database.questionBookmarks)
        .insertOnConflictUpdate(
          QuestionBookmarksCompanion.insert(
            questionId: questionId,
            createdAtMs: existing?.createdAtMs ?? now,
            updatedAtMs: now,
          ),
        );
    await _markCloudDataChanged();
  }

  Future<List<String>> loadBookmarkedQuestionIds() async {
    final rows =
        await (database.select(database.questionBookmarks)..orderBy([
          (bookmark) => OrderingTerm.desc(bookmark.updatedAtMs),
        ])).get();
    return [for (final row in rows) row.questionId];
  }

  Future<void> unbookmarkQuestion(String questionId) async {
    final deleted =
        await (database.delete(database.questionBookmarks)
          ..where((bookmark) => bookmark.questionId.equals(questionId))).go();
    if (deleted > 0) await _markCloudDataChanged();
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
      await database.delete(database.questionBookmarks).go();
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
    final bookmarks = await database.select(database.questionBookmarks).get();
    final sessions = await database.select(database.studySessions).get();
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
      'bookmarks': [
        for (final bookmark in bookmarks)
          {
            'questionId': bookmark.questionId,
            'createdAtMs': bookmark.createdAtMs,
            'updatedAtMs': bookmark.updatedAtMs,
          },
      ],
      'sessions': sessionData,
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
  };

  bool _isLocalOnlyCloudSetting(String key) =>
      _localOnlyCloudSettingKeys.contains(key) ||
      key.startsWith('cloud_sync_server_revision_') ||
      key.startsWith('leaderboard_cache_');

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
    await database.transaction(() async {
      final localSettingRows =
          preferLocalSettings
              ? await database.select(database.appSettings).get()
              : const <AppSetting>[];
      final localSettingKeys = {for (final row in localSettingRows) row.key};
      for (final entry in settings.entries) {
        if (entry.key is! String || entry.value is! String) continue;
        final key = entry.key as String;
        if (_isLocalOnlyCloudSetting(key) || localSettingKeys.contains(key)) {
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
      final bookmarks = data['bookmarks'];
      // Pre-v7 snapshots omit this field. Missing data is not a delete signal.
      final shouldApplyBookmarks =
          bookmarks is List && (preferRemoteRecords || !preferLocalRecords);
      if (shouldApplyBookmarks) {
        await database.delete(database.questionBookmarks).go();
        for (final rawBookmark in bookmarks) {
          if (rawBookmark is! Map || rawBookmark['questionId'] is! String) {
            continue;
          }
          await database
              .into(database.questionBookmarks)
              .insert(
                QuestionBookmarksCompanion.insert(
                  questionId: rawBookmark['questionId'] as String,
                  createdAtMs: _cloudInt(rawBookmark['createdAtMs']),
                  updatedAtMs: _cloudInt(rawBookmark['updatedAtMs']),
                ),
              );
        }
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
    });
  }

  int _cloudInt(dynamic value) => value is int ? value : int.parse('$value');

  int? _cloudNullableInt(dynamic value) =>
      value == null ? null : _cloudInt(value);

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
    final rows =
        await (database.selectOnly(database.questions)
              ..addColumns([subjectExp, countExp])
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
  Future<List<TopicStat>> topicPerformance() async {
    final rows =
        await database
            .customSelect(
              'SELECT q.subject_id AS subjectId, q.topic_id AS topic, '
              'COUNT(*) AS attempted, '
              'SUM(CASE WHEN a.selected_option_id = q.correct_option_id '
              'THEN 1 ELSE 0 END) AS correct '
              'FROM session_answers AS a '
              'INNER JOIN questions AS q ON q.id = a.question_id '
              'WHERE a.selected_option_id IS NOT NULL '
              "AND q.mapping_status = 'verified' "
              "AND q.topic_id IS NOT NULL AND TRIM(q.topic_id) <> '' "
              'GROUP BY q.subject_id, q.topic_id',
            )
            .get();
    final stats = [
      for (final row in rows)
        TopicStat(
          topic: row.read<String>('topic'),
          subjectId: row.read<String>('subjectId'),
          attempted: row.read<int>('attempted'),
          correct: row.read<int>('correct'),
        ),
    ]..sort((a, b) => a.accuracy.compareTo(b.accuracy));
    return stats;
  }

  /// Coverage of every canonical syllabus topic. Availability is split by
  /// mapping status; only verified availability and mastery feed canonical
  /// topic analytics.
  Future<List<TopicCoverage>> syllabusCoverage(
    List<SyllabusSubject> syllabus,
  ) async {
    final availabilityRows =
        await database
            .customSelect(
              'SELECT subject_id AS subjectId, topic_id AS topicId, '
              'mapping_status AS mappingStatus, COUNT(*) AS count '
              'FROM questions WHERE topic_id IS NOT NULL AND TRIM(topic_id) <> \'\' '
              'GROUP BY subject_id, topic_id, mapping_status',
            )
            .get();
    final availabilityByTopic = <String, Map<String, int>>{};
    for (final row in availabilityRows) {
      final key =
          '${row.read<String>('subjectId').toLowerCase()}|'
          '${row.read<String>('topicId').toLowerCase()}';
      final status = row.read<String>('mappingStatus');
      availabilityByTopic.putIfAbsent(key, () => <String, int>{})[status] = row
          .read<int>('count');
    }
    final performance = await topicPerformance();
    final performanceByTopic = <String, TopicStat>{
      for (final stat in performance)
        '${stat.subjectId.toLowerCase()}|${stat.topic.toLowerCase()}': stat,
    };
    TopicCoverage entryFor(SyllabusSubject subject, SyllabusTopic topic) {
      final key = '${subject.id.toLowerCase()}|${topic.id.toLowerCase()}';
      final stat = performanceByTopic[key];
      final available = availabilityByTopic[key] ?? const <String, int>{};
      return TopicCoverage(
        subjectId: subject.id,
        subjectName: subject.name,
        topic: topic.name,
        topicId: topic.id,
        available: available['verified'] ?? 0,
        suggested: available['suggested'] ?? 0,
        ambiguous: available['ambiguous'] ?? 0,
        unmapped: available['unmapped'] ?? 0,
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
    Map<String, Set<String>>? topicsBySubject,
    Map<String, int>? subjectQuotas,
    SessionMode mode = SessionMode.practice,
    Duration? timeLimit,
    PomodoroPreset? pomodoroPreset,
  }) async {
    if (subjectQuotas != null) {
      if (questionLimit != null ||
          subjectId != null ||
          topicsBySubject != null) {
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
    if (pomodoroPreset != null && mode != SessionMode.practice) {
      throw ArgumentError.value(
        pomodoroPreset,
        'pomodoroPreset',
        'Pomodoro presets are only available for practice sessions.',
      );
    }

    final idExp = database.questions.id;
    final selectedIds = <String>[];
    if (subjectQuotas != null) {
      // Full JAMB-style exams draw a fixed number of questions per subject and
      // keep them grouped, so the navigator reads as consecutive sections.
      for (final entry in subjectQuotas.entries) {
        final subjectRows =
            await (database.selectOnly(database.questions)
                  ..addColumns([idExp])
                  ..where(database.questions.subjectId.equals(entry.key)))
                .get();
        final subjectIds = [for (final row in subjectRows) row.read(idExp)!]
          ..shuffle();
        if (subjectIds.isEmpty) {
          throw StateError(
            'No downloaded questions are available for ${entry.key}.',
          );
        }
        selectedIds.addAll(subjectIds.take(entry.value));
      }
      if (selectedIds.isEmpty) {
        throw StateError('No downloaded questions are available.');
      }
    } else {
      final idQuery = database.selectOnly(database.questions)
        ..addColumns([idExp]);
      if (subjectId != null) {
        idQuery.where(database.questions.subjectId.equals(subjectId));
      }
      if (topicsBySubject != null) {
        final topicFilters = <Expression<bool>>[
          for (final entry in topicsBySubject.entries)
            if (entry.value.isNotEmpty)
              database.questions.subjectId.equals(entry.key) &
                  (database.questions.topic.isIn(entry.value) |
                      (database.questions.topicId.isIn(entry.value) &
                          database.questions.mappingStatus.equals('verified'))),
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
        throw StateError('No downloaded questions are available.');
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
    final deadlineAtMs =
        timeLimit != null
            ? now + timeLimit.inMilliseconds
            : pomodoroPreset == null
            ? null
            : now + pomodoroPreset.focusSeconds * 1000;
    await database.transaction(() async {
      final activeSession =
          await (database.select(database.studySessions)
                ..where((table) => table.status.equals('in_progress'))
                ..limit(1))
              .getSingleOrNull();
      if (activeSession != null) {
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
              pomodoroFocusSeconds: Value(pomodoroPreset?.focusSeconds),
              pomodoroBreakSeconds: Value(pomodoroPreset?.breakSeconds),
              pomodoroPhase: Value(
                pomodoroPreset == null ? null : PomodoroPhase.focus.name,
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
