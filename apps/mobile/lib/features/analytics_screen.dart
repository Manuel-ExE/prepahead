import 'package:flutter/material.dart';

import '../app_palette.dart';
import '../data/analytics_service.dart';
import '../data/gamification_service.dart';
import '../data/study_repository.dart';
import '../models/study_models.dart';

/// Analytics dashboard. Every figure comes from recorded attempts and
/// pomodoro sessions via [AnalyticsService]; nothing is fabricated.
class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key, required this.repository});

  final StudyRepository repository;

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  late AnalyticsService _analytics;
  late GamificationService _gamification;
  late Future<OverviewStats> _overview;
  late Future<List<SubjectStats>> _subjects;
  late Future<List<DailyPoint>> _daily;
  late Future<List<String>> _insights;
  late Future<LevelInfo> _level;

  @override
  void initState() {
    super.initState();
    _analytics = AnalyticsService(widget.repository.database);
    _gamification = GamificationService(widget.repository.database);
    _refresh();
  }

  void _refresh() {
    _overview = _analytics.overview();
    _subjects = _analytics.subjectBreakdown();
    _daily = _analytics.dailySeries(days: 14);
    _insights = _analytics.insights();
    _level = _gamification.levelInfo();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Analytics'),
        actions: [
          IconButton(
            onPressed: () => setState(_refresh),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async => setState(_refresh),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
            FutureBuilder<LevelInfo>(
              future: _level,
              builder: (context, snapshot) {
                final level = snapshot.data;
                if (level == null) return const SizedBox.shrink();
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Level ${level.level} · ${level.name}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 17,
                          ),
                        ),
                        const SizedBox(height: 8),
                        LinearProgressIndicator(value: level.progress),
                        const SizedBox(height: 6),
                        Text(
                          level.isMaxLevel
                              ? '${level.totalXp} XP total'
                              : '${level.totalXp} XP · ${level.xpForNext} XP to next level',
                          style: const TextStyle(
                            color: AppPalette.mutedInk,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
            FutureBuilder<OverviewStats>(
              future: _overview,
              builder: (context, snapshot) {
                if (!snapshot.hasData) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: CircularProgressIndicator(),
                    ),
                  );
                }
                final o = snapshot.data!;
                return Column(
                  children: [
                    _StatGrid(overview: o),
                    const SizedBox(height: 20),
                    const _SectionTitle('Daily performance (14 days)'),
                    const SizedBox(height: 8),
                    FutureBuilder<List<DailyPoint>>(
                      future: _daily,
                      builder: (context, snap) {
                        final points = snap.data ?? const [];
                        if (points.every((p) => p.attempts == 0)) {
                          return const _EmptyNote(
                            'No questions answered in the last 14 days yet.',
                          );
                        }
                        final maxAttempts = points
                            .map((p) => p.attempts)
                            .fold(1, (a, b) => a > b ? a : b);
                        return Column(
                          children: [
                            for (final p in points.where(
                              (p) => p.attempts > 0,
                            ))
                              Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Row(
                                  children: [
                                    SizedBox(
                                      width: 52,
                                      child: Text(
                                        '${p.day.day}/${p.day.month}',
                                        style: const TextStyle(fontSize: 12),
                                      ),
                                    ),
                                    Expanded(
                                      child: LinearProgressIndicator(
                                        value: p.attempts / maxAttempts,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      '${(p.accuracy * 100).round()}%',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 20),
            const _SectionTitle('Subject performance'),
            const SizedBox(height: 8),
            FutureBuilder<List<SubjectStats>>(
              future: _subjects,
              builder: (context, snap) {
                final subjects = snap.data ?? const [];
                if (subjects.isEmpty) {
                  return const _EmptyNote(
                    'Answer some practice questions and your subject stats will appear here.',
                  );
                }
                return Column(
                  children: [
                    for (final s in subjects)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      displaySubjectName(s.subjectId),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    '${(s.accuracy * 100).round()}%',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              LinearProgressIndicator(value: s.accuracy),
                              const SizedBox(height: 4),
                              Text(
                                '${s.correct}/${s.attempts} correct',
                                style: const TextStyle(
                                  color: AppPalette.mutedInk,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 20),
            const _SectionTitle('Insights'),
            const SizedBox(height: 8),
            FutureBuilder<List<String>>(
              future: _insights,
              builder: (context, snap) {
                final items = snap.data ?? const [];
                if (items.isEmpty) {
                  return const _EmptyNote(
                    'Insights appear once you have enough recorded attempts.',
                  );
                }
                return Column(
                  children: [
                    for (final message in items)
                      Card(
                        child: ListTile(
                          leading: const Icon(
                            Icons.lightbulb_outline_rounded,
                            color: AppPalette.spruce,
                          ),
                          title: Text(message),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _StatGrid extends StatelessWidget {
  const _StatGrid({required this.overview});
  final OverviewStats overview;

  @override
  Widget build(BuildContext context) {
    final stats = [
      ('Attempted', '${overview.attempts}'),
      ('Correct', '${overview.correct}'),
      ('Incorrect', '${overview.incorrect}'),
      ('Accuracy', '${(overview.accuracy * 100).round()}%'),
      ('Avg time', '${overview.averageTimeSeconds.round()}s'),
      ('Study time', '${(overview.totalStudySeconds / 3600).toStringAsFixed(1)}h'),
      ('Streak', '${overview.currentStreak} days'),
      ('Best streak', '${overview.longestStreak} days'),
    ];
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: 2.4,
      children: [
        for (final s in stats)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    s.$2,
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 18,
                    ),
                  ),
                  Text(
                    s.$1,
                    style: const TextStyle(
                      color: AppPalette.mutedInk,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
  );
}

class _EmptyNote extends StatelessWidget {
  const _EmptyNote(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Text(text, style: const TextStyle(color: AppPalette.mutedInk)),
    ),
  );
}
