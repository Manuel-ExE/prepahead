import 'package:flutter/material.dart' show IconData, Icons;

import '../models/attempt.dart';
import '../models/question.dart';
import 'progress_service.dart';

/// One point on the performance trend line.
class TrendPoint {
  final DateTime date;
  final double score;

  const TrendPoint({required this.date, required this.score});
}

/// All-time performance for one subject.
class SubjectStat {
  final String subject;
  final int correct;
  final int total;

  const SubjectStat({
    required this.subject,
    required this.correct,
    required this.total,
  });

  double get pct => total == 0 ? 0 : correct / total * 100;
}

/// A learning gap on one topic. The gap score blends every signal the
/// app has: current mastery (EWMA), all-time accuracy, how much of the
/// topic has even been attempted, and how recent the evidence is.
class TopicGap {
  final String subject;
  final String topic;
  final double mastery; // 0..100 EWMA, 0 if never attempted
  final double? accuracy; // all-time %, null if never attempted
  final int seen; // questions attempted at least once
  final int totalInBank;
  final double gapScore; // 0..100, higher = more urgent
  final String reason;

  const TopicGap({
    required this.subject,
    required this.topic,
    required this.mastery,
    required this.accuracy,
    required this.seen,
    required this.totalInBank,
    required this.gapScore,
    required this.reason,
  });

  String get label {
    if (accuracy == null) return 'Not started';
    if (gapScore >= 65) return 'Critical gap';
    if (gapScore >= 45) return 'Needs work';
    if (gapScore >= 25) return 'Shaky';
    return 'On track';
  }
}

/// One "what should I study next" suggestion.
class Recommendation {
  final String title;
  final String detail;
  final IconData icon;

  const Recommendation({
    required this.title,
    required this.detail,
    required this.icon,
  });
}

/// Detailed performance analysis: trends, subject and topic level
/// analytics, gap detection and study recommendations.
class AnalyticsService {
  /// Attempts in chronological order (oldest first).
  static List<TrendPoint> trends(List<SavedAttempt> attempts) {
    final sorted = attempts.toList()..sort((a, b) => a.date.compareTo(b.date));
    return sorted
        .map((a) => TrendPoint(date: a.date, score: a.scorePct))
        .toList();
  }

  /// Average of the first half of attempts vs the second half, so the
  /// student can see improvement in one number.
  static double? improvement(List<TrendPoint> points) {
    if (points.length < 2) return null;
    final half = (points.length / 2).floor().clamp(1, points.length - 1);
    double avg(List<TrendPoint> list) =>
        list.map((p) => p.score).reduce((a, b) => a + b) / list.length;
    return avg(points.sublist(half)) - avg(points.sublist(0, half));
  }

  /// All-time subject comparison across every saved attempt.
  static List<SubjectStat> subjectStats(List<SavedAttempt> attempts) {
    final map = <String, List<int>>{};
    for (final a in attempts) {
      a.subjectScores.forEach((subject, ct) {
        final entry = map.putIfAbsent(subject, () => [0, 0]);
        entry[0] += ct[0];
        entry[1] += ct[1];
      });
    }
    final stats =
        map.entries
            .map(
              (e) => SubjectStat(
                subject: e.key,
                correct: e.value[0],
                total: e.value[1],
              ),
            )
            .toList();
    stats.sort((a, b) => a.pct.compareTo(b.pct)); // weakest first
    return stats;
  }

  /// Comprehensive gap analysis across every topic in the bank.
  /// Topics are ranked by gap score, most urgent first.
  static List<TopicGap> topicGaps(List<Question> bank, ProgressData progress) {
    final byTopic = <String, List<Question>>{};
    for (final q in bank) {
      byTopic.putIfAbsent(ProgressService.topicKey(q), () => []).add(q);
    }

    final gaps = <TopicGap>[];
    byTopic.forEach((key, questions) {
      final m = progress.mastery[key];
      final subject = questions.first.subject;
      final topic = questions.first.topic;
      final seen = questions.where((q) => progress.seen.contains(q.id)).length;
      final coverage = seen / questions.length;

      if (m == null || m.total == 0) {
        // Never touched: a coverage gap worth flagging, but less
        // urgent than a topic the student is actively failing.
        gaps.add(
          TopicGap(
            subject: subject,
            topic: topic,
            mastery: 0,
            accuracy: null,
            seen: seen,
            totalInBank: questions.length,
            gapScore: 20 + coverage * 20, // 20..40
            reason: 'Not attempted yet',
          ),
        );
        return;
      }

      final accuracy = m.correct / m.total * 100;
      // Blend: mastery is the main signal (recency weighted), all-time
      // accuracy confirms it, thin coverage widens the gap.
      final gap =
          (100 - m.mastery) * 0.6 +
          (100 - accuracy) * 0.25 +
          (1 - coverage) * 15;
      String reason;
      if (m.mastery < 40) {
        reason = 'Mastery is low (${m.mastery.round()}%)';
      } else if (accuracy < 50) {
        reason = 'Only ${m.correct}/${m.total} correct overall';
      } else if (m.mastery < 70) {
        reason = 'Improving but not solid (${m.mastery.round()}%)';
      } else if (coverage < 0.5) {
        reason = 'Solid so far, but $seen/${questions.length} questions seen';
      } else {
        reason = 'Nearly there (${m.mastery.round()}%)';
      }
      gaps.add(
        TopicGap(
          subject: subject,
          topic: topic,
          mastery: m.mastery,
          accuracy: accuracy,
          seen: seen,
          totalInBank: questions.length,
          gapScore: gap.clamp(0, 100),
          reason: reason,
        ),
      );
    });

    gaps.sort((a, b) => b.gapScore.compareTo(a.gapScore));
    return gaps;
  }

  /// Personalised study recommendations: what to revise next, based on
  /// gaps, streak state and overall coverage.
  static List<Recommendation> recommendations(
    List<Question> bank,
    ProgressData progress,
    List<SavedAttempt> attempts,
  ) {
    final recs = <Recommendation>[];
    final gaps = topicGaps(bank, progress);

    // 1. The most urgent real gaps (answered and struggling).
    final failing = gaps
        .where((g) => g.accuracy != null && g.gapScore >= 45)
        .take(3);
    for (final g in failing) {
      recs.add(
        Recommendation(
          title: 'Revise ${g.topic}',
          detail:
              '${g.subject}: ${g.reason}. '
              'Try a focused practice set on this topic.',
          icon: Icons.build,
        ),
      );
    }

    // 2. Untouched topics worth starting.
    final untouched = gaps.where((g) => g.accuracy == null).take(2);
    for (final g in untouched) {
      recs.add(
        Recommendation(
          title: 'Start ${g.topic}',
          detail:
              'You have not attempted any ${g.subject} questions on this '
              'topic yet. Cover it before the exam.',
          icon: Icons.explore,
        ),
      );
    }

    // 3. Streak: keep it alive or rebuild it.
    final today = ProgressService.today();
    if (progress.streakCurrent == 0) {
      recs.add(
        Recommendation(
          title: 'Start a study streak',
          detail:
              'Any test, practice session or pomodoro today starts a new '
              'day-streak.',
          icon: Icons.local_fire_department,
        ),
      );
    } else if (progress.lastStudyDate != today) {
      recs.add(
        Recommendation(
          title: 'Keep your ${progress.streakCurrent}-day streak',
          detail:
              'You have not studied today. One quick practice set '
              'keeps the streak alive.',
          icon: Icons.local_fire_department,
        ),
      );
    }

    // 4. Weakest subject overall.
    final subjects = subjectStats(attempts);
    final weakest = subjects.where((s) => s.total >= 10).toList().firstOrNull;
    if (weakest != null && weakest.pct < 60) {
      recs.add(
        Recommendation(
          title: 'Focus on ${weakest.subject}',
          detail:
              'Your weakest subject overall: ${weakest.pct.round()}% across '
              '${weakest.total} questions.',
          icon: Icons.priority_high,
        ),
      );
    }

    // 5. Coverage push.
    final uncovered =
        gaps
            .where((g) => g.accuracy == null || g.seen < g.totalInBank * 0.5)
            .length;
    if (uncovered >= 5) {
      recs.add(
        Recommendation(
          title: 'Broaden your coverage',
          detail:
              '$uncovered topics are barely touched. Use Browse questions '
              'and practice mode to cover the full syllabus.',
          icon: Icons.map,
        ),
      );
    }

    // 6. On track: push to the next level.
    if (recs.isEmpty) {
      recs.add(
        Recommendation(
          title: 'You are on track',
          detail:
              'No urgent gaps right now. Sit a full mock exam to test '
              'yourself under exam conditions.',
          icon: Icons.verified,
        ),
      );
    }
    return recs.take(6).toList();
  }
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
