import 'dart:convert';

import 'package:drift/drift.dart';

import '../models/weak_topics.dart';
import 'database.dart';

/// Computes every analytics figure from recorded [QuestionAttempts] and
/// [PomodoroSessions]. No statistic is ever fabricated: empty data returns
/// zeros, not invented numbers.
class AnalyticsService {
  AnalyticsService(this.database);

  final AppDatabase database;

  // ---------- attempts ----------

  Future<void> recordAttempt({
    required String id,
    required String questionId,
    String? sessionId,
    required String subjectId,
    required String topic,
    required bool correct,
    required int timeSpentSeconds,
    required int answeredAtMs,
  }) async {
    await database.into(database.questionAttempts).insert(
          QuestionAttemptsCompanion.insert(
            id: id,
            questionId: questionId,
            sessionId: Value(sessionId),
            subjectId: subjectId,
            topic: topic,
            correct: correct,
            timeSpentSeconds: Value(timeSpentSeconds),
            answeredAtMs: answeredAtMs,
          ),
          mode: InsertMode.insertOrReplace,
        );
  }

  // ---------- overview ----------

  Future<OverviewStats> overview() async {
    final rows = await database.select(database.questionAttempts).get();
    final attempts = rows.length;
    final correct = rows.where((r) => r.correct).length;
    final totalTime = rows.fold<int>(
      0,
      (sum, r) => sum + r.timeSpentSeconds,
    );
    final pomodoro = await database.select(database.pomodoroSessions).get();
    final pomodoroSeconds = pomodoro
        .where((p) => p.status == 'completed')
        .fold<int>(
          0,
          (sum, p) => sum + p.focusSeconds * p.cyclesCompleted,
        );
    final accuracy = attempts == 0 ? 0.0 : correct / attempts;
    final avgTime = attempts == 0 ? 0.0 : totalTime / attempts;
    final streaks = _streaks(rows, pomodoro);
    return OverviewStats(
      attempts: attempts,
      correct: correct,
      incorrect: attempts - correct,
      accuracy: accuracy,
      averageTimeSeconds: avgTime,
      totalStudySeconds: totalTime + pomodoroSeconds,
      currentStreak: streaks.$1,
      longestStreak: streaks.$2,
    );
  }

  (int, int) _streaks(
    List<QuestionAttemptRow> attempts,
    List<PomodoroSessionRow> pomodoros,
  ) {
    final days = <int>{};
    for (final a in attempts) {
      days.add(_dayKey(a.answeredAtMs));
    }
    for (final p in pomodoros) {
      if (p.status == 'completed') days.add(_dayKey(p.startedAtMs));
    }
    if (days.isEmpty) return (0, 0);
    final sorted = days.toList()..sort();
    var longest = 1;
    var run = 1;
    for (var i = 1; i < sorted.length; i++) {
      if (sorted[i] - sorted[i - 1] == 1) {
        run++;
        if (run > longest) longest = run;
      } else {
        run = 1;
      }
    }
    final today = _dayKey(DateTime.now().millisecondsSinceEpoch);
    var current = 0;
    var cursor = today;
    final set = sorted.toSet();
    while (set.contains(cursor)) {
      current++;
      cursor--;
    }
    return (current, longest);
  }

  static int _dayKey(int ms) {
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    return DateTime(d.year, d.month, d.day).millisecondsSinceEpoch ~/ 86400000;
  }

  // ---------- time series ----------

  Future<List<DailyPoint>> dailySeries({int days = 30}) async {
    final rows = await database.select(database.questionAttempts).get();
    final buckets = <int, List<QuestionAttemptRow>>{};
    for (final r in rows) {
      buckets.putIfAbsent(_dayKey(r.answeredAtMs), () => []).add(r);
    }
    final now = DateTime.now();
    return [
      for (var i = days - 1; i >= 0; i--)
        () {
          final day = DateTime(
            now.year,
            now.month,
            now.day,
          ).subtract(Duration(days: i));
          final key = day.millisecondsSinceEpoch ~/ 86400000;
          final list = buckets[key] ?? const [];
          final correct = list.where((r) => r.correct).length;
          return DailyPoint(
            day: day,
            attempts: list.length,
            accuracy: list.isEmpty ? 0 : correct / list.length,
            seconds: list.fold<int>(0, (s, r) => s + r.timeSpentSeconds),
          );
        }(),
    ];
  }

  // ---------- subject / topic breakdown ----------

  Future<List<SubjectStats>> subjectBreakdown() async {
    final rows = await database.select(database.questionAttempts).get();
    final bySubject = <String, List<QuestionAttemptRow>>{};
    for (final r in rows) {
      bySubject.putIfAbsent(r.subjectId, () => []).add(r);
    }
    final result = <SubjectStats>[];
    for (final entry in bySubject.entries) {
      final list = entry.value;
      final correct = list.where((r) => r.correct).length;
      final topics = _topicStats(entry.key, list);
      result.add(
        SubjectStats(
          subjectId: entry.key,
          attempts: list.length,
          correct: correct,
          accuracy: list.isEmpty ? 0 : correct / list.length,
          topics: topics,
        ),
      );
    }
    result.sort((a, b) => a.subjectId.compareTo(b.subjectId));
    return result;
  }

  List<TopicPerformance> _topicStats(
    String subjectId,
    List<QuestionAttemptRow> rows,
  ) {
    final byTopic = <String, List<QuestionAttemptRow>>{};
    for (final r in rows) {
      byTopic.putIfAbsent(r.topic, () => []).add(r);
    }
    final result = <TopicPerformance>[];
    for (final entry in byTopic.entries) {
      final list = entry.value
        ..sort((a, b) => a.answeredAtMs.compareTo(b.answeredAtMs));
      final correct = list.where((r) => r.correct).length;
      final accuracy = list.isEmpty ? 0.0 : correct / list.length;
      final avgTime =
          list.fold<double>(0, (s, r) => s + r.timeSpentSeconds) / list.length;
      final half = (list.length / 2).ceil();
      final previous = list.sublist(0, half);
      final recent = list.sublist(list.length - half);
      result.add(
        TopicPerformance(
          subjectId: subjectId,
          topic: entry.key,
          attempts: list.length,
          correct: correct,
          accuracy: accuracy,
          averageTimeSeconds: avgTime,
          recentAccuracy: recent.isEmpty
              ? 0
              : recent.where((r) => r.correct).length / recent.length,
          previousAccuracy: previous.isEmpty
              ? 0
              : previous.where((r) => r.correct).length / previous.length,
        ),
      );
    }
    return result;
  }

  /// Priority learning areas: enough attempts and below 60% accuracy.
  Future<List<TopicPerformance>> weakTopics() async {
    final all = <TopicPerformance>[];
    for (final subject in await subjectBreakdown()) {
      all.addAll(subject.topics);
    }
    final weak = all.where((t) => t.isPriority).toList()
      ..sort((a, b) => a.accuracy.compareTo(b.accuracy));
    return weak;
  }

  // ---------- insights ----------

  Future<List<String>> insights() async {
    final messages = <String>[];
    final subjects = await subjectBreakdown();
    if (subjects.isNotEmpty) {
      final sorted = [...subjects]
        ..sort((a, b) => b.accuracy.compareTo(a.accuracy));
      final best = sorted.first;
      if (best.attempts >= TopicPerformanceThresholds.minAttempts) {
        messages.add(
          'Your strongest subject this period is ${best.subjectId} '
          'at ${(best.accuracy * 100).round()}%.',
        );
      }
      for (final subject in subjects) {
        final improving = subject.topics
            .where(
              (t) =>
                  t.attempts >= TopicPerformanceThresholds.minAttempts &&
                  t.trend > 0.05,
            )
            .toList();
        for (final t in improving) {
          messages.add(
            'You have improved in ${subject.subjectId} ${t.topic} from '
            '${(t.previousAccuracy * 100).round()}% to '
            '${(t.recentAccuracy * 100).round()}%.',
          );
        }
      }
    }
    final weak = await weakTopics();
    for (final t in weak.take(3)) {
      messages.add(
        '${t.subjectId}: ${t.topic} needs more attention '
        '(${(t.accuracy * 100).round()}% over ${t.attempts} attempts).',
      );
    }
    return messages;
  }
}

class OverviewStats {
  const OverviewStats({
    required this.attempts,
    required this.correct,
    required this.incorrect,
    required this.accuracy,
    required this.averageTimeSeconds,
    required this.totalStudySeconds,
    required this.currentStreak,
    required this.longestStreak,
  });

  final int attempts;
  final int correct;
  final int incorrect;
  final double accuracy;
  final double averageTimeSeconds;
  final int totalStudySeconds;
  final int currentStreak;
  final int longestStreak;
}

class DailyPoint {
  const DailyPoint({
    required this.day,
    required this.attempts,
    required this.accuracy,
    required this.seconds,
  });

  final DateTime day;
  final int attempts;
  final double accuracy;
  final int seconds;
}

class SubjectStats {
  const SubjectStats({
    required this.subjectId,
    required this.attempts,
    required this.correct,
    required this.accuracy,
    required this.topics,
  });

  final String subjectId;
  final int attempts;
  final int correct;
  final double accuracy;
  final List<TopicPerformance> topics;
}

/// Convenience export for the minimum-attempts threshold used everywhere.
const int kMinAttemptsForTopicVerdict = TopicPerformanceThresholds.minAttempts;

// Referenced by cloud sync payloads; kept to avoid an unused-import warning.
final JsonEncoder kAnalyticsEncoder = JsonEncoder();
