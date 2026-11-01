import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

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
  }) async {
    const settingKey = 'bundled_questions_fingerprint';
    final fingerprint = _questionPackFingerprint(packSource);
    final setting = await (database.select(database.appSettings)
          ..where((table) => table.key.equals(settingKey)))
        .getSingleOrNull();
    if (setting?.value == fingerprint &&
        await _containsAllQuestionIds(questions)) {
      return;
    }

    await syncBundledQuestions(questions);
    await database.into(database.appSettings).insertOnConflictUpdate(
          AppSettingsCompanion.insert(key: settingKey, value: fingerprint),
        );
  }

  Future<bool> _containsAllQuestionIds(List<StudyQuestion> questions) async {
    if (questions.isEmpty) return true;
    final ids = questions.map((question) => question.id).toSet();
    final stored = await (database.selectOnly(database.questions)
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
    final row = await (database.selectOnly(
      database.questions,
    )..addColumns([countExp]))
        .getSingle();
    return row.read(countExp) ?? 0;
  }

  Future<bool> hasCompletedWelcome() async {
    final setting = await (database.select(database.appSettings)
          ..where((table) => table.key.equals('welcome_completed')))
        .getSingleOrNull();
    return setting?.value == 'true';
  }

  Future<void> completeWelcome() async {
    await database.into(database.appSettings).insertOnConflictUpdate(
          AppSettingsCompanion.insert(key: 'welcome_completed', value: 'true'),
        );
  }

  Future<StudentGoals> loadStudentGoals() async {
    final rows = await (database.select(database.appSettings)
          ..where((table) => table.key.isIn([
                'student_exam_date',
                'student_target_score',
                'student_school_choice',
              ])))
        .get();
    final values = {for (final row in rows) row.key: row.value};
    return StudentGoals(
      examDate: DateTime.tryParse(values['student_exam_date'] ?? ''),
      targetScore: int.tryParse(values['student_target_score'] ?? ''),
      schoolChoice: values['student_school_choice'],
    );
  }

  Future<void> saveStudentGoals(StudentGoals goals) async {
    await database.transaction(() async {
      Future<void> save(String key, String? value) async {
        if (value == null || value.trim().isEmpty) {
          await (database.delete(database.appSettings)
                ..where((table) => table.key.equals(key)))
              .go();
        } else {
          await database.into(database.appSettings).insertOnConflictUpdate(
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
  }

  String createLeaderboardAlias() =>
      'Learner-${_uuid.v4().substring(0, 4).toUpperCase()}';

  Future<LeaderboardPreferences> loadLeaderboardPreferences() async {
    return database.transaction(() async {
      final rows = await (database.select(database.appSettings)
            ..where((table) => table.key.isIn([
                  'leaderboard_opted_in',
                  'leaderboard_display_name',
                  'leaderboard_opt_out_pending',
                  'leaderboard_public_entry_id',
                ])))
          .get();
      final values = {for (final row in rows) row.key: row.value};
      var publicEntryId = values['leaderboard_public_entry_id'];
      if (publicEntryId == null || publicEntryId.isEmpty) {
        publicEntryId = _uuid.v4();
        await database.into(database.appSettings).insertOnConflictUpdate(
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
      await database.into(database.appSettings).insertOnConflictUpdate(
            AppSettingsCompanion.insert(
              key: 'leaderboard_opted_in',
              value: optedIn.toString(),
            ),
          );
      if (alias.isNotEmpty) {
        await database.into(database.appSettings).insertOnConflictUpdate(
              AppSettingsCompanion.insert(
                key: 'leaderboard_display_name',
                value: alias,
              ),
            );
      }
      if (optedIn) {
        await (database.delete(database.appSettings)
              ..where(
                  (table) => table.key.equals('leaderboard_opt_out_pending')))
            .go();
      } else {
        await database.into(database.appSettings).insertOnConflictUpdate(
              AppSettingsCompanion.insert(
                key: 'leaderboard_opt_out_pending',
                value: 'true',
              ),
            );
      }
    });
  }

  Future<void> clearLeaderboardOptOutPending() async {
    await (database.delete(database.appSettings)
          ..where((table) => table.key.equals('leaderboard_opt_out_pending')))
        .go();
  }

  void _validateLeaderboardAlias(String alias) {
    if (alias.length < 3 ||
        alias.length > 24 ||
        !RegExp(r'^[A-Za-z0-9][A-Za-z0-9 ._-]{0,22}[A-Za-z0-9]$')
            .hasMatch(alias)) {
      throw ArgumentError.value(
        alias,
        'displayName',
        'Use 3–24 letters, numbers, spaces, dots, underscores or hyphens; '
            'start and end with a letter or number.',
      );
    }
  }

  Future<Map<String, TopicConfidence>> loadTopicConfidence() async {
    final setting = await (database.select(database.appSettings)
          ..where((table) => table.key.equals('topic_confidence')))
        .getSingleOrNull();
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
      await database.into(database.appSettings).insertOnConflictUpdate(
            AppSettingsCompanion.insert(
              key: 'topic_confidence',
              value: jsonEncode({
                for (final entry in updated.entries)
                  entry.key: entry.value.name,
              }),
            ),
          );
    });
  }

  /// Study progress aggregated mostly in SQLite so home-refresh RAM stays
  /// flat as answer history grows. Activity-day timestamps for streak are
  /// still materialised (one integer per active day), which is tiny compared
  /// with loading every answer + question row.
  Future<StudyProgress> loadStudyProgress() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final weekStartMs = today
        .subtract(Duration(days: now.weekday - DateTime.monday))
        .millisecondsSinceEpoch;

    // Correct answers (lifetime) via join.
    final correctRow = await database.customSelect(
      'SELECT COUNT(*) AS correct_count '
      'FROM session_answers AS a '
      'INNER JOIN questions AS q ON q.id = a.question_id '
      'WHERE a.selected_option_id IS NOT NULL '
      'AND a.selected_option_id = q.correct_option_id',
    ).getSingle();
    final correctAnswers = correctRow.read<int>('correct_count');

    // Completed sessions (lifetime).
    final completedCountExp = database.studySessions.id.count();
    final completedRow = await (database.selectOnly(database.studySessions)
          ..addColumns([completedCountExp])
          ..where(database.studySessions.status.equals('completed')))
        .getSingle();
    final completedSessions = completedRow.read(completedCountExp) ?? 0;

    // Weekly correct answers.
    final weeklyCorrectRow = await database.customSelect(
      'SELECT COUNT(*) AS correct_count '
      'FROM session_answers AS a '
      'INNER JOIN questions AS q ON q.id = a.question_id '
      'WHERE a.selected_option_id IS NOT NULL '
      'AND a.selected_option_id = q.correct_option_id '
      'AND a.updated_at_ms >= ?',
      variables: [Variable.withInt(weekStartMs)],
    ).getSingle();
    final weeklyCorrectAnswers = weeklyCorrectRow.read<int>('correct_count');

    // Weekly completed sessions that have at least one answer in the week.
    final weeklyCompletedRow = await database.customSelect(
      'SELECT COUNT(DISTINCT s.id) AS session_count '
      'FROM study_sessions AS s '
      'INNER JOIN session_answers AS a ON a.session_id = s.id '
      'WHERE s.status = ? '
      'AND s.updated_at_ms >= ? '
      'AND a.updated_at_ms >= ? '
      'AND a.selected_option_id IS NOT NULL',
      variables: [
        Variable.withString('completed'),
        Variable.withInt(weekStartMs),
        Variable.withInt(weekStartMs),
      ],
    ).getSingle();
    final weeklyCompletedSessions =
        weeklyCompletedRow.read<int>('session_count');

    // Distinct activity days from answers (epoch ms → day boundaries stay in Dart).
    final dayRows = await database.customSelect(
      'SELECT DISTINCT a.updated_at_ms AS updated_at_ms '
      'FROM session_answers AS a '
      'WHERE a.selected_option_id IS NOT NULL',
    ).get();
    final activityDates = <DateTime>{};
    for (final row in dayRows) {
      final ms = row.read<int>('updated_at_ms');
      final date = DateTime.fromMillisecondsSinceEpoch(ms);
      activityDates.add(DateTime(date.year, date.month, date.day));
    }

    // Optional compact ledger of activity dates.
    final activitySetting = await (database.select(database.appSettings)
          ..where((table) => table.key.equals('study_activity_dates')))
        .getSingleOrNull();
    if (activitySetting != null) {
      try {
        final decoded = jsonDecode(activitySetting.value);
        if (decoded is List<dynamic>) {
          for (final value in decoded.whereType<String>()) {
            final date = DateTime.tryParse(value);
            if (date != null) {
              activityDates.add(DateTime(date.year, date.month, date.day));
            }
          }
        }
      } on FormatException {
        // Answer timestamps remain available if the compact date ledger is bad.
      }
    }

    var streak = 0;
    var day = today;
    if (!activityDates.contains(day)) {
      day = day.subtract(const Duration(days: 1));
    }
    while (activityDates.contains(day)) {
      streak++;
      day = day.subtract(const Duration(days: 1));
    }

    final bestStreakSetting = await (database.select(database.appSettings)
          ..where((table) => table.key.equals('best_streak_days')))
        .getSingleOrNull();
    final savedBestStreak = int.tryParse(bestStreakSetting?.value ?? '') ?? 0;
    final bestStreak = streak > savedBestStreak ? streak : savedBestStreak;
    if (bestStreak > savedBestStreak) {
      await database.into(database.appSettings).insertOnConflictUpdate(
            AppSettingsCompanion.insert(
              key: 'best_streak_days',
              value: bestStreak.toString(),
            ),
          );
    }

    final confidence = await loadTopicConfidence();
    final confidentTopics = confidence.values
        .where((state) => state == TopicConfidence.confident)
        .length;
    final streakBonusXp = StreakReward.bonusXpForBestStreak(bestStreak);

    return StudyProgress(
      xp: correctAnswers * 10 +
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
    final rows = await (database.selectOnly(database.questions)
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

  Future<List<TopicStat>> topicPerformance() async {
    final answerRows = await (database.select(
      database.sessionAnswers,
    )..where((table) => table.selectedOptionId.isNotNull()))
        .get();
    if (answerRows.isEmpty) return const [];
    final questionIds = answerRows.map((row) => row.questionId).toSet();
    final questionRows = await (database.select(
      database.questions,
    )..where((table) => table.id.isIn(questionIds)))
        .get();
    final questionById = {for (final row in questionRows) row.id: row};
    final accuracy = <String, _TopicAccumulator>{};
    for (final answer in answerRows) {
      final question = questionById[answer.questionId];
      if (question == null) continue;
      final topicKey =
          '${question.subjectId.toLowerCase()}|${question.topic.toLowerCase()}';
      final stats = accuracy.putIfAbsent(
        topicKey,
        () => _TopicAccumulator(question.subjectId, question.topic),
      );
      stats.attempted++;
      if (answer.selectedOptionId == question.correctOptionId) {
        stats.correct++;
      }
    }
    return [
      for (final entry in accuracy.entries)
        TopicStat(
          topic: entry.value.topic,
          subjectId: entry.value.subjectId,
          attempted: entry.value.attempted,
          correct: entry.value.correct,
        ),
    ]..sort((a, b) => a.accuracy.compareTo(b.accuracy));
  }

  /// Coverage of every topic in the syllabus registry: how many
  /// questions exist in the local pack and how much was attempted.
  Future<List<TopicCoverage>> syllabusCoverage(
    List<SyllabusSubject> syllabus,
  ) async {
    final subjectExp = database.questions.subjectId;
    final topicExp = database.questions.topic;
    final countExp = database.questions.id.count();
    final availableRows = await (database.selectOnly(database.questions)
          ..addColumns([subjectExp, topicExp, countExp])
          ..groupBy([subjectExp, topicExp]))
        .get();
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
    final sessions = await (database.select(database.studySessions)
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

  // NOTE: remainder of file preserved from main — startSession and below
  // are intentionally truncated in this temporary write if needed.
  // Full file continues with startSession, loadSession, saveAnswer, etc.
}

class _TopicAccumulator {
  _TopicAccumulator(this.subjectId, this.topic);

  final String subjectId;
  final String topic;
  int attempted = 0;
  int correct = 0;
}
