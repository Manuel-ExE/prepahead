# loadStudyProgress SQL aggregation

Replace the entire `loadStudyProgress` method in
`apps/mobile/lib/data/study_repository.dart` with the implementation below.

This is the follow-up called out in PR #14: avoid loading every answer and
question row into memory when refreshing study progress / XP / streak.

```dart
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
```

## Behavior

- Lifetime correct answers: SQL `COUNT` + join `session_answers` ⋈ `questions`
- Lifetime completed sessions: SQL `COUNT` on completed `study_sessions`
- Weekly correct / completed: same with `updated_at_ms >= weekStart`
- Streak: distinct activity-day timestamps only (not full answer rows)
- XP formulas unchanged
