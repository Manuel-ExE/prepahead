part of 'study_repository.dart';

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
  }) async {
    const settingKey = 'bundled_questions_fingerprint';
    final fingerprint = _questionPackFingerprint(packSource);
    final setting =
        await (database.select(database.appSettings)
          ..where((table) => table.key.equals(settingKey))).getSingleOrNull();
    if (setting?.value == fingerprint &&
        await _containsAllQuestionIds(questions)) {
      return;
    }

    await syncBundledQuestions(questions);
    await database
        .into(database.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(key: settingKey, value: fingerprint),
        );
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
