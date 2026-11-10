import 'package:flutter/material.dart';

import '../models/attempt.dart';
import '../models/question.dart';
import '../services/analytics_service.dart';
import '../services/progress_service.dart';
import '../services/quiz_loader.dart';
import '../services/storage_service.dart';

/// Detailed performance analysis: performance trends, subject-level
/// comparison, topic-level analytics and study recommendations.
class AnalyticsScreen extends StatelessWidget {
  const AnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Performance analysis'),
          bottom: const TabBar(
            tabs: [
              Tab(icon: Icon(Icons.trending_up), text: 'Trends'),
              Tab(icon: Icon(Icons.balance), text: 'Subjects'),
              Tab(icon: Icon(Icons.category), text: 'Topics'),
            ],
          ),
        ),
        body: FutureBuilder<_AllData>(
          future: _loadAll(),
          builder: (context, snap) {
            if (!snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            return TabBarView(
              children: [
                _TrendsTab(data: snap.data!),
                _SubjectsTab(data: snap.data!),
                _TopicsTab(data: snap.data!),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<_AllData> _loadAll() async {
    final bank = await QuizLoader.loadBank();
    final attempts = await StorageService.loadAttempts();
    final progress = await ProgressService.load();
    return _AllData(bank: bank, attempts: attempts, progress: progress);
  }
}

class _AllData {
  final List<Question> bank;
  final List<SavedAttempt> attempts;
  final ProgressData progress;

  const _AllData({
    required this.bank,
    required this.attempts,
    required this.progress,
  });
}

Color _bandColor(double pct) {
  if (pct < 50) return Colors.red;
  if (pct < 75) return Colors.orange;
  return Colors.green;
}

/// Tab 1: performance trends over time, plus recommendations.
class _TrendsTab extends StatelessWidget {
  final _AllData data;

  const _TrendsTab({required this.data});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final points = AnalyticsService.trends(data.attempts);
    final improvement = AnalyticsService.improvement(points);
    final recs = AnalyticsService.recommendations(
      data.bank,
      data.progress,
      data.attempts,
    );

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Score trend',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    if (improvement != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: (improvement >= 0 ? Colors.green : Colors.red)
                              .withOpacity(0.15),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '${improvement >= 0 ? '+' : ''}${improvement.round()}% '
                          '${improvement >= 0 ? 'improving' : 'declining'}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: improvement >= 0 ? Colors.green : Colors.red,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                if (points.length < 2)
                  const Text(
                    'Take at least two tests to see your improvement '
                    'trend here.',
                  )
                else
                  SizedBox(
                    height: 160,
                    child: CustomPaint(
                      painter: _TrendPainter(points, cs),
                      child: const SizedBox.expand(),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'What to study next',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        ...recs.map(
          (r) => Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: Icon(r.icon, color: cs.primary),
              title: Text(
                r.title,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(r.detail),
            ),
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}

/// Simple line chart of attempt scores drawn with a CustomPainter, so
/// the app needs no chart dependency.
class _TrendPainter extends CustomPainter {
  final List<TrendPoint> points;
  final ColorScheme cs;

  _TrendPainter(this.points, this.cs);

  @override
  void paint(Canvas canvas, Size size) {
    final maxY = 100.0;
    final n = points.length;
    Offset pointAt(int i) => Offset(
      n == 1 ? size.width / 2 : i / (n - 1) * size.width,
      size.height - points[i].score / maxY * size.height,
    );

    // Grid lines at 25/50/75/100.
    final grid =
        Paint()
          ..strokeWidth = 1
          ..color = cs.outlineVariant;
    for (final v in [25.0, 50.0, 75.0, 100.0]) {
      final y = size.height - v / maxY * size.height;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    // Fill under the line.
    final fillPath = Path()..moveTo(0, size.height);
    for (var i = 0; i < n; i++) {
      fillPath.lineTo(pointAt(i).dx, pointAt(i).dy);
    }
    fillPath.lineTo(size.width, size.height);
    fillPath.close();
    canvas.drawPath(
      fillPath,
      Paint()
        ..color = cs.primary.withOpacity(0.12)
        ..style = PaintingStyle.fill,
    );

    // The line itself.
    final line =
        Paint()
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round
          ..color = cs.primary;
    for (var i = 0; i < n - 1; i++) {
      canvas.drawLine(pointAt(i), pointAt(i + 1), line);
    }

    // Dots, coloured by band.
    for (var i = 0; i < n; i++) {
      canvas.drawCircle(
        pointAt(i),
        4,
        Paint()..color = _bandColor(points[i].score),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _TrendPainter old) =>
      old.points.length != points.length;
}

/// Tab 2: subject-level comparison.
class _SubjectsTab extends StatelessWidget {
  final _AllData data;

  const _SubjectsTab({required this.data});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final stats = AnalyticsService.subjectStats(data.attempts);

    if (stats.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Text('Take a test to build your subject comparison.'),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'All-time accuracy per subject, weakest first',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
        ...stats.map((s) {
          final pct = s.pct;
          return Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        s.subject,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      Text(
                        '${pct.round()}%',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: _bandColor(pct),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  LinearProgressIndicator(
                    value: pct / 100,
                    minHeight: 8,
                    borderRadius: BorderRadius.circular(4),
                    color: _bandColor(pct),
                    backgroundColor: cs.surfaceContainerHighest,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${s.correct}/${s.total} questions correct',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          );
        }),
        const SizedBox(height: 24),
      ],
    );
  }
}

/// Tab 3: topic-level analytics with the gap score.
class _TopicsTab extends StatelessWidget {
  final _AllData data;

  const _TopicsTab({required this.data});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final gaps = AnalyticsService.topicGaps(data.bank, data.progress);

    Color gapColor(double score) {
      if (score >= 65) return Colors.red;
      if (score >= 45) return Colors.orange;
      if (score >= 25) return Colors.amber.shade700;
      return Colors.green;
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Every topic ranked by learning gap, most urgent first',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
        ...gaps.map((g) {
          final color = gapColor(g.gapScore);
          return Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${g.topic} (${g.subject})',
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: color.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          g.label,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: color,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: LinearProgressIndicator(
                          value: g.mastery / 100,
                          minHeight: 6,
                          borderRadius: BorderRadius.circular(3),
                          color: color,
                          backgroundColor: cs.surfaceContainerHighest,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'gap ${g.gapScore.round()}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: color,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${g.reason} • coverage ${g.seen}/${g.totalInBank}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          );
        }),
        const SizedBox(height: 24),
      ],
    );
  }
}
