import 'package:flutter/material.dart';

import '../app_palette.dart';
import '../data/analytics_service.dart';
import '../data/study_repository.dart';
import '../models/study_models.dart';
import '../models/weak_topics.dart';

/// Weak Areas page: priority topics computed from real attempt accuracy with
/// a minimum-attempt threshold, plus why each topic was flagged and whether
/// it is improving.
class WeakAreasScreen extends StatefulWidget {
  const WeakAreasScreen({super.key, required this.repository});

  final StudyRepository repository;

  @override
  State<WeakAreasScreen> createState() => _WeakAreasScreenState();
}

class _WeakAreasScreenState extends State<WeakAreasScreen> {
  late Future<List<TopicPerformance>> _weak;
  late Future<List<TopicPerformance>> _all;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  void _refresh() {
    final analytics = AnalyticsService(widget.repository.database);
    _weak = analytics.weakTopics();
    _all = analytics.subjectBreakdown().then(
      (subjects) => subjects.expand((s) => s.topics).toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Weak areas'),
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
            const Text(
              'Topics are flagged only after enough attempts, using your real accuracy. A single bad exam year never marks a topic as weak.',
              style: TextStyle(color: AppPalette.mutedInk, height: 1.4),
            ),
            const SizedBox(height: 16),
            FutureBuilder<List<TopicPerformance>>(
              future: _weak,
              builder: (context, snapshot) {
                final weak = snapshot.data ?? const [];
                if (weak.isEmpty) {
                  return const Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text(
                        'No priority weak areas yet. Keep practising and this page will highlight topics that need attention.',
                      ),
                    ),
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Priority learning areas',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 8),
                    for (final t in weak) _WeakTopicCard(topic: t),
                  ],
                );
              },
            ),
            const SizedBox(height: 20),
            const Text(
              'All topics',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 8),
            FutureBuilder<List<TopicPerformance>>(
              future: _all,
              builder: (context, snapshot) {
                final all = snapshot.data ?? const [];
                if (all.isEmpty) {
                  return const Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('No attempts recorded yet.'),
                    ),
                  );
                }
                final sorted = [...all]
                  ..sort((a, b) => a.accuracy.compareTo(b.accuracy));
                return Column(
                  children: [
                    for (final t in sorted) _WeakTopicCard(topic: t),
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

class _WeakTopicCard extends StatelessWidget {
  const _WeakTopicCard({required this.topic});
  final TopicPerformance topic;

  @override
  Widget build(BuildContext context) {
    final pct = (topic.accuracy * 100).round();
    final trendPct = (topic.trend * 100).round();
    final trendText =
        topic.trend > 0.02
            ? 'improving +$trendPct pts'
            : topic.trend < -0.02
            ? 'declining $trendPct pts'
            : 'stable';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${displaySubjectName(topic.subjectId)} · ${topic.topic}',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                Chip(
                  label: Text(topic.band.label),
                  backgroundColor: AppPalette.blueTint,
                ),
              ],
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(value: topic.accuracy),
            const SizedBox(height: 6),
            Text(
              '$pct% accuracy over ${topic.attempts} attempts · $trendText',
              style: const TextStyle(color: AppPalette.mutedInk, fontSize: 13),
            ),
            if (topic.isPriority) ...[
              const SizedBox(height: 6),
              Text(
                'Why: accuracy is below 60% across at least '
                '${TopicPerformanceThresholds.minAttempts} attempts. Review the lesson notes for this topic, practise its questions, then re-check here.',
                style: const TextStyle(fontSize: 13, height: 1.4),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
