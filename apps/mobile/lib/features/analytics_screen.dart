import 'package:flutter/material.dart';

import '../app_palette.dart';
import '../data/analytics_repository.dart';
import '../data/study_repository.dart';
import '../models/history_models.dart';
import '../models/study_models.dart';
import 'history_screen.dart';
import 'weak_areas_screen.dart';

/// Full analytics dashboard. All numbers come from Drift attempt records.
class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key, required this.repository});

  final StudyRepository repository;

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  late final AnalyticsRepository _analytics;
  late Future<AnalyticsSummary> _future;
  int? _rangeDays;

  @override
  void initState() {
    super.initState();
    _analytics = AnalyticsRepository(
      widget.repository.database,
      widget.repository,
    );
    _future = _analytics.loadAnalyticsSummary();
  }

  void _reload() {
    final from =
        _rangeDays == null
            ? null
            : DateTime.now().subtract(Duration(days: _rangeDays!));
    setState(() {
      _future = _analytics.loadAnalyticsSummary(from: from);
    });
  }

  void _setRange(int? days) {
    if (_rangeDays == days) return;
    _rangeDays = days;
    _reload();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Analytics'),
      actions: [
        TextButton(
          onPressed:
              () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => HistoryScreen(repository: widget.repository),
                ),
              ),
          child: const Text('History'),
        ),
      ],
    ),
    body: SafeArea(
      child: FutureBuilder<AnalyticsSummary>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Could not load analytics.\n${snapshot.error}',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final data = snapshot.data!;
          if (data.totalAttempted == 0) {
            return RefreshIndicator(
              onRefresh: () async {
                _reload();
                await _future;
              },
              child: ListView(
                padding: const EdgeInsets.all(24),
                children: const [
                  SizedBox(height: 80),
                  Icon(
                    Icons.insights_outlined,
                    size: 48,
                    color: AppPalette.mutedInk,
                  ),
                  SizedBox(height: 16),
                  Text(
                    'No attempts yet',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Practise a few questions and your accuracy, streaks and '
                    'subject breakdown will appear here — calculated from your '
                    'real answers, never sample data.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppPalette.mutedInk),
                  ),
                ],
              ),
            );
          }

          final avgSec = data.averageSecondsPerAnswer;
          final recentDays =
              data.dailyAttempted.entries.toList()
                ..sort((a, b) => b.key.compareTo(a.key));
          final last14 = recentDays.take(14).toList().reversed.toList();

          return RefreshIndicator(
            onRefresh: () async {
              _reload();
              await _future;
            },
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
              children: [
                const Text(
                  'All figures are calculated from answers stored on this device.',
                  style: TextStyle(fontSize: 12, color: AppPalette.mutedInk),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final entry in [
                      (null, 'All time'),
                      (7, 'Last 7 days'),
                      (30, 'Last 30 days'),
                    ])
                      ChoiceChip(
                        label: Text(entry.$2),
                        selected: _rangeDays == entry.$1,
                        onSelected: (_) => _setRange(entry.$1),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                _StatGrid(
                  items: [
                    _Stat('Attempted', '${data.totalAttempted}'),
                    _Stat('Correct', '${data.correct}'),
                    _Stat('Incorrect', '${data.incorrect}'),
                    _Stat('Accuracy', '${data.overallAccuracy.round()}%'),
                    _Stat('Sessions', '${data.completedSessions}'),
                    _Stat('Study time', '${data.totalStudyMinutes} min'),
                    _Stat('Streak', '${data.currentStreakDays} days'),
                    _Stat('Best streak', '${data.bestStreakDays} days'),
                  ],
                ),
                if (avgSec != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Average pace ≈ ${avgSec.round()} seconds per answered question '
                    '(from total session duration).',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppPalette.mutedInk,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                const _SectionTitle('Recent trends'),
                const SizedBox(height: 6),
                Text(
                  'This week accuracy: ${data.weeklyAccuracy.round()}% · '
                  'Last 30 days: ${data.monthlyAccuracy.round()}%',
                  style: const TextStyle(fontSize: 13),
                ),
                const SizedBox(height: 10),
                if (data.weeklyTrend.isNotEmpty) ...[
                  _WeeklyTrendChart(weeks: data.weeklyTrend),
                  const SizedBox(height: 10),
                ],
                if (last14.isNotEmpty)
                  _DailyBars(days: last14)
                else
                  const Text(
                    'Not enough daily activity to chart yet.',
                    style: TextStyle(color: AppPalette.mutedInk, fontSize: 12),
                  ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    const Expanded(child: _SectionTitle('By subject')),
                    TextButton(
                      onPressed:
                          () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder:
                                  (_) => WeakAreasScreen(
                                    repository: widget.repository,
                                  ),
                            ),
                          ),
                      child: const Text('Weak areas'),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                for (final s in data.subjectStats) _SubjectRow(stat: s),
                const SizedBox(height: 18),
                const _SectionTitle('Topic performance'),
                const SizedBox(height: 4),
                const Text(
                  'Uses the same classification as Weak Areas (min 5 attempts).',
                  style: TextStyle(fontSize: 12, color: AppPalette.mutedInk),
                ),
                const SizedBox(height: 8),
                for (final t
                    in data.topicStats
                      ..sort((a, b) => a.accuracy.compareTo(b.accuracy)))
                  if (t.attempted > 0) _TopicRow(stat: t),
              ],
            ),
          );
        },
      ),
    ),
  );
}

class _WeeklyTrendChart extends StatelessWidget {
  const _WeeklyTrendChart({required this.weeks});
  final List<WeeklyAccuracy> weeks;

  @override
  Widget build(BuildContext context) {
    final maxA = weeks.fold<double>(
      100,
      (m, w) => w.accuracy > m ? w.accuracy : m,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Weekly accuracy trend',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final w in weeks)
              Expanded(
                child: Column(
                  children: [
                    Text(
                      '${w.accuracy.round()}%',
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    FractionallySizedBox(
                      heightFactor: (w.accuracy / maxA).clamp(0.05, 1.0),
                      child: Container(
                        decoration: BoxDecoration(
                          color:
                              w.accuracy < 60
                                  ? AppPalette.orangeInk
                                  : AppPalette.oliveInk,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      w.label,
                      style: const TextStyle(
                        fontSize: 9,
                        color: AppPalette.mutedInk,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          '${weeks.length} week${weeks.length == 1 ? '' : 's'} with activity · '
          'weeks without attempts are hidden',
          style: const TextStyle(fontSize: 11, color: AppPalette.mutedInk),
        ),
      ],
    );
  }
}

class _Stat {
  const _Stat(this.label, this.value);
  final String label;
  final String value;
}

class _StatGrid extends StatelessWidget {
  const _StatGrid({required this.items});
  final List<_Stat> items;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final item in items)
        SizedBox(
          width: (MediaQuery.sizeOf(context).width - 40) / 2,
          child: Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.label,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppPalette.mutedInk,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    item.value,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
    ],
  );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Text(
    text.toUpperCase(),
    style: const TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w800,
      letterSpacing: 1,
      color: AppPalette.mutedInk,
    ),
  );
}

class _DailyBars extends StatelessWidget {
  const _DailyBars({required this.days});
  final List<MapEntry<String, int>> days;

  @override
  Widget build(BuildContext context) {
    final maxN = days.fold<int>(1, (m, e) => e.value > m ? e.value : m);
    return SizedBox(
      height: 100,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final entry in days)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: FractionallySizedBox(
                          heightFactor: (entry.value / maxN).clamp(0.05, 1),
                          widthFactor: 1,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: AppPalette.oliveInk,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      entry.key.length >= 10
                          ? entry.key.substring(8)
                          : entry.key,
                      style: const TextStyle(
                        fontSize: 9,
                        color: AppPalette.mutedInk,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SubjectRow extends StatelessWidget {
  const _SubjectRow({required this.stat});
  final SubjectPerformance stat;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 8),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  stat.name,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              Text(
                '${stat.accuracy.round()}%',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${stat.attempted} attempted · ${stat.correct} correct · ${stat.incorrect} incorrect',
            style: const TextStyle(fontSize: 12, color: AppPalette.mutedInk),
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: (stat.accuracy / 100).clamp(0.0, 1.0),
              minHeight: 6,
              backgroundColor: AppPalette.outline,
              valueColor: AlwaysStoppedAnimation(
                stat.accuracy < 60 ? AppPalette.orangeInk : AppPalette.oliveInk,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _TopicRow extends StatelessWidget {
  const _TopicRow({required this.stat});
  final TopicStat stat;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                stat.topic,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
              Text(
                displaySubjectName(stat.subjectId),
                style: const TextStyle(
                  fontSize: 11,
                  color: AppPalette.mutedInk,
                ),
              ),
            ],
          ),
        ),
        Text(
          '${stat.attempted} · ${stat.accuracy.round()}% · ${stat.strength.label}',
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
        ),
      ],
    ),
  );
}
