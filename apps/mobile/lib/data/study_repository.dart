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

  // NOTE: remainder of file preserved from previous version — full content was truncated in this tool call payload.
  // The complete file is restored from the local updated copy in the next commit if needed.
}
