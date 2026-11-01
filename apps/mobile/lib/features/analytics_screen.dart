import 'package:flutter/material.dart';

import '../data/study_repository.dart';
import '../models/study_models.dart';
import '../models/student_progress.dart';

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({
    super.key,
    required this.repository,
    this.refreshToken = 0,
  });

  final StudyRepository repository;
  final int refreshToken;

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  late Future<_AnalyticsSnapshot> _analytics;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant AnalyticsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) _load();
  }

  void _load() {
    _analytics = Future.wait<Object?>([
      widget.repository.loadStudyProgress(),
      widget.repository.topicPerformance(),
    ]).then(
      (values) => _AnalyticsSnapshot(
        progress: values[0] as StudyProgress,
        topics: values[1] as List<TopicStat>,
      ),
    );
  }

  Future<void> _refresh() async {
    setState(() {
      _load();
    });
    try {
      await _analytics;
    } catch (_) {
      // The FutureBuilder shows the refresh error in the screen.
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Analytics')),
        body: SafeArea(
          child: FutureBuilder<_AnalyticsSnapshot>(
            future: _analytics,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'Could not load your analytics. ${snapshot.error}',
                      textAlign: TextAlign.center,
                    ),
                  ),
                );
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }

              final data = snapshot.data!;
              final answered = data.topics.fold<int>(
                0,
                (total, topic) => total + topic.attempted,
              );
              final correct = data.topics.fold<int>(
                0,
                (total, topic) => total + topic.correct,
              );
              final accuracy = answered == 0 ? 0.0 : correct * 100 / answered;
              final strongest = data.topics
                  .where(
                      (topic) => topic.attempted >= 2 && topic.accuracy >= 80)
                  .toList()
                ..sort((a, b) => b.accuracy.compareTo(a.accuracy));
              final needsWork = data.topics
                  .where((topic) => topic.isWeak)
                  .toList()
                ..sort((a, b) => a.accuracy.compareTo(b.accuracy));

              return RefreshIndicator(
                onRefresh: _refresh,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(18, 10, 18, 28),
                  children: [
                    Text(
                      'Your learning, in focus.',
                      style: Theme.of(context)
                          .textTheme
                          .headlineMedium
                          ?.copyWith(fontSize: 26),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'See what is getting stronger and where your next study session can help.',
                      style: TextStyle(color: Color(0xFF62717B), height: 1.4),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: _AnalyticsMetricCard(
                            icon: Icons.track_changes_rounded,
                            label: 'Accuracy',
                            value: '${accuracy.round()}%',
                            color: const Color(0xFFE2F4EF),
                            iconColor: const Color(0xFF0A8F72),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _AnalyticsMetricCard(
                            icon: Icons.quiz_outlined,
                            label: 'Answers',
                            value: '$answered',
                            color: const Color(0xFFFFE8D5),
                            iconColor: const Color(0xFFDB5A25),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Card(
                      color: const Color(0xFF332D27),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.local_fire_department_rounded,
                              color: Color(0xFFFFA25C),
                              size: 26,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Study momentum',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${data.progress.streakDays} day streak · ${data.progress.weeklyXp} XP this week',
                                    style: const TextStyle(
                                      color: Color(0xFFFFBE8D),
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              '${data.progress.completedSessions} sets',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    _InsightSection(
                      title: 'Your strengths',
                      subtitle: 'Topics at 80%+ after at least two answers',
                      topics: strongest.take(5).toList(),
                      emptyMessage: answered == 0
                          ? 'Answer a few questions to discover your strengths.'
                          : 'Keep practising—your strongest topics will appear here.',
                      color: const Color(0xFF13765D),
                      icon: Icons.verified_rounded,
                    ),
                    const SizedBox(height: 16),
                    _InsightSection(
                      title: 'Needs more work',
                      subtitle: 'Topics below 70% after at least two answers',
                      topics: needsWork.take(5).toList(),
                      emptyMessage: answered == 0
                          ? 'Your focus areas will appear after you answer questions.'
                          : 'Nothing flagged yet. Keep reviewing to maintain your progress.',
                      color: const Color(0xFFDB5A25),
                      icon: Icons.refresh_rounded,
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Topic signals use your saved practice and mock-exam answers. Small samples are not classified as strengths or weaknesses.',
                      style: TextStyle(
                        color: Color(0xFF71808A),
                        fontSize: 12,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      );
}

class _AnalyticsSnapshot {
  const _AnalyticsSnapshot({required this.progress, required this.topics});

  final StudyProgress progress;
  final List<TopicStat> topics;
}

class _AnalyticsMetricCard extends StatelessWidget {
  const _AnalyticsMetricCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    required this.iconColor,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;
  final Color iconColor;

  @override
  Widget build(BuildContext context) => Card(
        color: color,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: iconColor, size: 22),
              const SizedBox(height: 9),
              Text(
                value,
                style: const TextStyle(
                  color: Color(0xFF172A3A),
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                label,
                style: const TextStyle(
                  color: Color(0xFF62717B),
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      );
}

class _InsightSection extends StatelessWidget {
  const _InsightSection({
    required this.title,
    required this.subtitle,
    required this.topics,
    required this.emptyMessage,
    required this.color,
    required this.icon,
  });

  final String title;
  final String subtitle;
  final List<TopicStat> topics;
  final String emptyMessage;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 21),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: Color(0xFF172A3A),
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(subtitle,
              style: const TextStyle(color: Color(0xFF71808A), fontSize: 12)),
          const SizedBox(height: 8),
          if (topics.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text(
                  emptyMessage,
                  style: const TextStyle(color: Color(0xFF62717B), height: 1.4),
                ),
              ),
            )
          else
            for (final topic in topics) ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 11),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${topic.topic} · ${displaySubjectName(topic.subjectId)}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Color(0xFF172A3A),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${topic.accuracy.round()}%',
                            style: TextStyle(
                              color: color,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value:
                              (topic.accuracy / 100).clamp(0.0, 1.0).toDouble(),
                          minHeight: 6,
                          backgroundColor: const Color(0xFFE9E5DF),
                          valueColor: AlwaysStoppedAnimation<Color>(color),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        '${topic.correct} correct of ${topic.attempted} answers',
                        style: const TextStyle(
                          color: Color(0xFF71808A),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 7),
            ],
        ],
      );
}
