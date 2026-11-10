import 'package:flutter/material.dart';

import '../models/question.dart';
import '../services/progress_service.dart';
import '../services/quiz_loader.dart';

/// Study progress: streaks, topic mastery and syllabus coverage.
class ProgressScreen extends StatefulWidget {
  const ProgressScreen({super.key});

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> {
  late Future<ProgressData> _progress;

  @override
  void initState() {
    super.initState();
    _progress = ProgressService.load();
  }

  Color _levelColor(String level) {
    switch (level) {
      case 'Novice':
        return Colors.red;
      case 'Learning':
        return Colors.orange;
      case 'Proficient':
        return Colors.lightGreen;
      default:
        return Colors.green;
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('My progress')),
      body: FutureBuilder<ProgressData>(
        future: _progress,
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final progress = snapshot.data!;

          return FutureBuilder<List<Question>>(
            future: QuizLoader.loadBank(),
            builder: (context, bankSnap) {
              if (!bankSnap.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final bank = bankSnap.data!;

              // All topics in the bank, in subject then topic order.
              final topicQuestions = <String, List<Question>>{};
              for (final q in bank) {
                topicQuestions
                    .putIfAbsent(ProgressService.topicKey(q), () => [])
                    .add(q);
              }

              final masteryList =
                  topicQuestions.keys.map((key) {
                      final first = topicQuestions[key]!.first;
                      final m = progress.mastery[key];
                      return TopicMastery(
                        subject: first.subject,
                        topic: first.topic,
                        correct: m?.correct ?? 0,
                        total: m?.total ?? 0,
                        mastery: m?.mastery ?? 0,
                      );
                    }).toList()
                    ..sort((a, b) => a.mastery.compareTo(b.mastery));

              final subjects =
                  topicQuestions.keys
                      .map((k) => k.split('|')[0])
                      .toSet()
                      .toList()
                    ..sort();

              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _streakCard(progress, cs),
                  const SizedBox(height: 16),
                  Text(
                    'Topic mastery',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  if (masteryList.every((m) => m.total == 0))
                    const Text(
                      'Take a test or practise to build your mastery map.',
                    )
                  else
                    ...masteryList.map((m) => _masteryTile(m)),
                  const SizedBox(height: 16),
                  Text(
                    'Syllabus coverage',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  ...subjects.map(
                    (subject) =>
                        _coverageTile(subject, topicQuestions, progress),
                  ),
                  const SizedBox(height: 24),
                ],
              );
            },
          );
        },
      ),
    );
  }

  Widget _streakCard(ProgressData progress, ColorScheme cs) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            Column(
              children: [
                Icon(
                  Icons.local_fire_department,
                  color:
                      progress.streakCurrent > 0 ? Colors.orange : cs.outline,
                  size: 32,
                ),
                const SizedBox(height: 4),
                Text(
                  '${progress.streakCurrent}',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  'Day streak',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
            Column(
              children: [
                Icon(Icons.emoji_events, color: Colors.amber, size: 32),
                const SizedBox(height: 4),
                Text(
                  '${progress.streakBest}',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  'Best streak',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
            Column(
              children: [
                const Icon(Icons.av_timer, size: 32),
                const SizedBox(height: 4),
                Text(
                  '${progress.pomodoros}',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text('Pomodoros', style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _masteryTile(TopicMastery m) {
    final color = _levelColor(m.level);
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
                    '${m.topic} (${m.subject})',
                    overflow: TextOverflow.ellipsis,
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
                    m.total == 0 ? 'Not started' : m.level,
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
            LinearProgressIndicator(
              value: m.mastery / 100,
              minHeight: 6,
              borderRadius: BorderRadius.circular(3),
              color: color,
              backgroundColor:
                  Theme.of(context).colorScheme.surfaceContainerHighest,
            ),
            const SizedBox(height: 4),
            Text(
              m.total == 0
                  ? 'No questions answered yet'
                  : '${m.correct}/${m.total} all-time • mastery ${m.mastery.round()}%',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  Widget _coverageTile(
    String subject,
    Map<String, List<Question>> topicQuestions,
    ProgressData progress,
  ) {
    final topics =
        topicQuestions.entries
            .where((e) => e.value.first.subject == subject)
            .toList();
    final totalQs = topics.map((e) => e.value.length).fold(0, (a, b) => a + b);
    final seenQs = topics
        .map((e) => e.value.where((q) => progress.seen.contains(q.id)).length)
        .fold(0, (a, b) => a + b);

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ExpansionTile(
        title: Text(subject),
        subtitle: LinearProgressIndicator(
          value: totalQs == 0 ? 0 : seenQs / totalQs,
          minHeight: 6,
          borderRadius: BorderRadius.circular(3),
        ),
        trailing: Text('$seenQs/$totalQs'),
        childrenPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 8,
        ),
        children:
            topics.map((e) {
              final qs = e.value;
              final seen = qs.where((q) => progress.seen.contains(q.id)).length;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        qs.first.topic,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    SizedBox(
                      width: 120,
                      child: LinearProgressIndicator(
                        value: qs.isEmpty ? 0 : seen / qs.length,
                        minHeight: 5,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text('${seen}/${qs.length}'),
                  ],
                ),
              );
            }).toList(),
      ),
    );
  }
}
