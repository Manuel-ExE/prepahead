import 'dart:convert';

import '../models/spaced_repetition.dart';
import '../models/study_models.dart';
import 'content_safety.dart';
import 'database.dart';

/// A question paired with its spaced-repetition schedule.
class ScheduledStudyCard {
  const ScheduledStudyCard({required this.question, required this.schedule});

  final StudyQuestion question;
  final SpacedRepetitionSchedule schedule;
}

/// Persists flashcard review schedules on-device using versioned
/// `AppSettings` JSON keys. No Drift schema change is required, so this works
/// offline and survives app restarts without a migration.
class StudyToolsRepository {
  StudyToolsRepository(this.database, {this.onCloudDataChanged});

  final AppDatabase database;

  /// Invoked after a flashcard change is persisted so the caller can mark the
  /// cloud snapshot as changed. Without this, flashcard schedules would stay
  /// local until some other edit happened to trigger a sync.
  final Future<void> Function()? onCloudDataChanged;

  static const _flashcardsKey = 'study_tools_flashcards_v1';

  Future<void> _notifyChanged() async {
    final callback = onCloudDataChanged;
    if (callback != null) await callback();
  }

  /// Returns true when a review schedule exists for [questionId].
  Future<bool> hasFlashcard(String questionId) async {
    final schedules = await _readScheduleMap();
    return schedules.containsKey(questionId);
  }

  /// Turns [questionId] into a recall card. Idempotent: returns `true` only
  /// when a new card was created.
  Future<bool> addFlashcard(String questionId, {int? nowMs}) async {
    if (isQuestionBlockedFromSessions(questionId)) {
      throw StateError('That question is blocked from new study sessions.');
    }
    if (await _findQuestion(questionId) == null) {
      throw StateError('That question is not available on this device.');
    }
    var added = false;
    await database.transaction(() async {
      final schedules = await _readScheduleMap();
      if (!schedules.containsKey(questionId)) {
        schedules[questionId] =
            SpacedRepetitionSchedule.newCard(nowMs: nowMs).toJson();
        await _writeJson(_flashcardsKey, schedules);
        added = true;
      }
    });
    if (added) await _notifyChanged();
    return added;
  }

  /// Removes the review schedule for [questionId].
  Future<void> removeFlashcard(String questionId) async {
    var removed = false;
    await database.transaction(() async {
      final schedules = await _readScheduleMap();
      removed = schedules.remove(questionId) != null;
      await _writeJson(_flashcardsKey, schedules);
    });
    if (removed) await _notifyChanged();
  }

  /// Rates [questionId] with [rating] and reschedules its next review.
  Future<SpacedRepetitionSchedule> rateFlashcard(
    String questionId,
    RecallRating rating, {
    int? nowMs,
  }) async {
    if (isQuestionBlockedFromSessions(questionId)) {
      throw StateError('That question is blocked from new study sessions.');
    }
    if (await _findQuestion(questionId) == null) {
      throw StateError('That question is not available on this device.');
    }
    final now = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    final schedule = await database.transaction(() async {
      final schedules = await _readScheduleMap();
      final current =
          schedules.containsKey(questionId)
              ? SpacedRepetitionSchedule.fromJson(schedules[questionId]!)
              : SpacedRepetitionSchedule.newCard(nowMs: now);
      final next = current.review(rating, nowMs: now);
      schedules[questionId] = next.toJson();
      await _writeJson(_flashcardsKey, schedules);
      return next;
    });
    await _notifyChanged();
    return schedule;
  }

  /// Returns flashcards due for review, optionally filtered by subject and/or
  /// topic, sorted by earliest due time.
  Future<List<ScheduledStudyCard>> loadDueFlashcards({
    int limit = 20,
    int? nowMs,
    String? subjectId,
    String? topic,
  }) async {
    final now = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    final schedules = await _readScheduleMap();
    final dueEntries = <MapEntry<String, SpacedRepetitionSchedule>>[];
    for (final entry in schedules.entries) {
      if (isQuestionBlockedFromSessions(entry.key)) continue;
      final schedule = SpacedRepetitionSchedule.fromJson(entry.value);
      if (schedule.isDue(nowMs: now)) {
        dueEntries.add(MapEntry(entry.key, schedule));
      }
    }
    dueEntries.sort((a, b) => a.value.dueAtMs.compareTo(b.value.dueAtMs));
    if (dueEntries.isEmpty) return const [];

    final ids = dueEntries.map((entry) => entry.key).toSet();
    final query = database.select(database.questions)
      ..where((table) => table.id.isIn(ids));
    if (subjectId != null) {
      query.where((table) => table.subjectId.equals(subjectId));
    }
    if (topic != null) {
      query.where((table) => table.topic.equals(topic));
    }
    final rows = await query.get();
    final byId = {for (final row in rows) row.id: row};

    final maxCards = limit.clamp(1, 100).toInt();
    return dueEntries
        .where((entry) => byId.containsKey(entry.key))
        .take(maxCards)
        .map(
          (entry) => ScheduledStudyCard(
            question: StudyQuestion.fromRow(byId[entry.key]!),
            schedule: entry.value,
          ),
        )
        .toList();
  }

  /// Returns every flashcard schedule, optionally filtered by subject/topic.
  Future<List<ScheduledStudyCard>> loadAllFlashcards({
    String? subjectId,
    String? topic,
  }) async {
    final schedules = await _readScheduleMap();
    if (schedules.isEmpty) return const [];
    final ids =
        schedules.keys
            .where((id) => !isQuestionBlockedFromSessions(id))
            .toSet();
    if (ids.isEmpty) return const [];
    final rows =
        await (database.select(database.questions)
          ..where((table) => table.id.isIn(ids))).get();
    final byId = {for (final row in rows) row.id: row};

    return schedules.entries
        .where((entry) {
          final row = byId[entry.key];
          if (row == null) return false;
          if (subjectId != null && row.subjectId != subjectId) return false;
          if (topic != null && row.topic != topic) return false;
          return true;
        })
        .map(
          (entry) => ScheduledStudyCard(
            question: StudyQuestion.fromRow(byId[entry.key]!),
            schedule: SpacedRepetitionSchedule.fromJson(entry.value),
          ),
        )
        .toList()
      ..sort((a, b) => a.schedule.dueAtMs.compareTo(b.schedule.dueAtMs));
  }

  /// Total number of scheduled flashcards.
  Future<int> flashcardCount() async =>
      (await _readScheduleMap()).keys
          .where((id) => !isQuestionBlockedFromSessions(id))
          .length;

  /// Distinct subject IDs that currently have at least one flashcard.
  Future<List<String>> flashcardSubjectIds() async {
    final cards = await loadAllFlashcards();
    return cards.map((card) => card.question.subjectId).toSet().toList()
      ..sort();
  }

  /// Distinct topic IDs within [subjectId] that have flashcards. When
  /// [subjectId] is null, returns topics across all flashcards.
  Future<List<String>> flashcardTopicIds({String? subjectId}) async {
    final cards = await loadAllFlashcards(subjectId: subjectId);
    return cards.map((card) => card.question.topic).toSet().toList()..sort();
  }

  Future<Question?> _findQuestion(String id) =>
      (database.select(database.questions)
        ..where((table) => table.id.equals(id))).getSingleOrNull();

  Future<Map<String, Map<String, dynamic>>> _readScheduleMap() async {
    final row =
        await (database.select(database.appSettings)..where(
          (table) => table.key.equals(_flashcardsKey),
        )).getSingleOrNull();
    if (row == null) return {};
    try {
      final decoded = jsonDecode(row.value);
      if (decoded is! Map) return {};
      final result = <String, Map<String, dynamic>>{};
      for (final entry in decoded.entries) {
        if (entry.key is String && entry.value is Map) {
          result[entry.key as String] = Map<String, dynamic>.from(
            entry.value as Map,
          );
        }
      }
      return result;
    } on FormatException {
      return {};
    } on TypeError {
      return {};
    }
  }

  Future<void> _writeJson(String key, Object value) async {
    await database
        .into(database.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(key: key, value: jsonEncode(value)),
        );
  }
}
