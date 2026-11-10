import 'package:flutter/material.dart';

import '../models/attempt.dart';
import '../services/analyzer.dart';
import '../services/gamification_service.dart';
import '../services/quiz_loader.dart';
import 'quiz_screen.dart';
import 'review_screen.dart';

class ResultScreen extends StatelessWidget {
  final AttemptResult result;
  final QuizConfig config;
  final RewardSummary? reward;

  const ResultScreen({
    super.key,
    required this.result,
    required this.config,
    this.reward,
  });

  Color _bandColor(double pct) {
    if (pct < 50) return Colors.red;
    if (pct < 75) return Colors.orange;
    return Colors.green;
  }

  Future<void> _retake(BuildContext context) async {
    final bank = await QuizLoader.loadBank();
    // Practice results have durationMinutes 0; retake them as a timed
    // test of 15 minutes.
    final minutes = config.durationMinutes > 0 ? config.durationMinutes : 15;
    final questions = config.isJamb
        ? QuizLoader.buildJambTest(bank, config.jambSubjects)
        : QuizLoader.buildTest(
            bank,
            subject: config.subject,
            count: config.count,
          );
    if (!context.mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => QuizScreen(
          questions: questions,
          config: QuizConfig(
            subject: config.subject,
            count: config.count,
            durationMinutes: minutes,
            isJamb: config.isJamb,
            jambSubjects: config.jambSubjects,
          ),
        ),
      ),
    );
  }

  /// JAMB mode: each subject scaled to 100, aggregate over 400.
  Widget _jambAggregateCard(List<TopicScore> topics, BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final subjects = topics.map((t) => t.subject).toSet().toList();
    var aggregate = 0;
    final rows = <Widget>[];
    for (final subject in subjects) {
      final st = topics.where((t) => t.subject == subject).toList();
      final correct =
          st.map((t) => t.correct).fold(0, (a, b) => a + b);
      final total = st.map((t) => t.total).fold(0, (a, b) => a + b);
      final score = total == 0 ? 0 : (correct / total * 100).round();
      aggregate += score;
      rows.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(child: Text(subject, overflow: TextOverflow.ellipsis)),
              Text('$score / 100'),
            ],
          ),
        ),
      );
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('JAMB score sheet',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            ...rows,
            const Divider(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Aggregate',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold)),
                Text(
                  '$aggregate / 400',
                  style: Theme.of(context)
                      .textTheme
                      .titleLarge
                      ?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: cs.primary,
                      ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final topics = Analyzer.topicScores(result.records);
    final weak = topics.where((t) => t.pct < 50).toList();
    final improving = topics
        .where((t) => t.pct >= 50 && t.pct < 75)
        .toList();
    final pct = result.scorePct;
    final color = _bandColor(pct);
    final luckyGuesses =
        result.records.where((r) => r.isLuckyGuess).length;
    final overconfident =
        result.records.where((r) => r.isOverconfident).length;
    final hasConfidenceData =
        result.records.any((r) => r.confidence != null);

    return Scaffold(
      appBar: AppBar(title: const Text('Result & analysis')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (reward != null && !reward!.isEmpty) ...[
            Card(
              color: cs.primaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.stars),
                        const SizedBox(width: 8),
                        Text(
                          '+${reward!.xpGained} XP earned',
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    if (reward!.unlocked.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Achievement${reward!.unlocked.length == 1 ? '' : 's'} '
                        'unlocked: ${reward!.unlocked.map((a) => a.title).join(', ')}',
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
          if (result.timeUp)
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text('Time was up. Your answers were submitted.',
                  style: TextStyle(fontStyle: FontStyle.italic)),
            ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox(
                        height: 120,
                        width: 120,
                        child: CircularProgressIndicator(
                          value: pct / 100,
                          strokeWidth: 10,
                          color: color,
                          backgroundColor:
                              cs.surfaceContainerHighest,
                        ),
                      ),
                      Text(
                        '${pct.round()}%',
                        style: Theme.of(context)
                            .textTheme
                            .headlineMedium
                            ?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: color,
                            ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'You scored ${result.correctCount} of ${result.total}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    pct >= 50 ? 'Passed. Keep it up.' : 'Below pass mark (50%).',
                    style: TextStyle(color: color, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (hasConfidenceData)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Confidence check',
                        style:
                            Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(Icons.casino, size: 18),
                        const SizedBox(width: 6),
                        Text(
                          'Lucky guesses: $luckyGuesses',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: luckyGuesses > 0
                                ? Colors.green
                                : null,
                          ),
                        ),
                        const SizedBox(width: 24),
                        const Icon(Icons.thumb_up, size: 18),
                        const SizedBox(width: 6),
                        Text(
                          'Overconfident: $overconfident',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: overconfident > 0
                                ? Colors.orange
                                : null,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Lucky guesses point to topics worth revisiting; '
                      'overconfident answers point to topics that need real study.',
                      style: TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 16),
          if (config.isJamb) ...[
            _jambAggregateCard(topics, context),
            const SizedBox(height: 16),
          ],
          Text('Subject breakdown',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          ...topics
              .map((t) => t.subject)
              .toSet()
              .map((subject) {
            final subjectTopics =
                topics.where((t) => t.subject == subject).toList();
            final correct = subjectTopics
                .map((t) => t.correct)
                .fold(0, (a, b) => a + b);
            final total =
                subjectTopics.map((t) => t.total).fold(0, (a, b) => a + b);
            final spct = total == 0 ? 0.0 : correct / total * 100;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(subject),
                      Text('$correct/$total (${spct.round()}%)'),
                    ],
                  ),
                  const SizedBox(height: 4),
                  LinearProgressIndicator(
                    value: spct / 100,
                    minHeight: 8,
                    borderRadius: BorderRadius.circular(4),
                    color: _bandColor(spct),
                    backgroundColor: cs.surfaceContainerHighest,
                  ),
                ],
              ),
            );
          }),
          const SizedBox(height: 16),
          if (weak.isEmpty && improving.isEmpty)
            Card(
              color: Colors.green.withOpacity(0.08),
              child: const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Great work: no weak topics in this attempt. Keep practising to stay sharp.',
                ),
              ),
            )
          else ...[
            Text('Areas to work on',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            if (weak.isEmpty)
              const Text('No topic scored below 50%. Well done.')
            else
              ...weak.map((t) => _topicTile(t, Colors.red)),
            if (improving.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text('Getting there (below 75%)',
                  style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 8),
              ...improving.map((t) => _topicTile(t, Colors.orange)),
            ],
            const SizedBox(height: 8),
            const Text(
              'Tip: retake the test and focus on the weak subject to watch these scores climb.',
            ),
          ],
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ReviewScreen(records: result.records),
              ),
            ),
            icon: const Icon(Icons.rate_review_outlined),
            label: const Text('Review answers'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => _retake(context),
            icon: const Icon(Icons.replay),
            label: const Text('Retake test'),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () =>
                Navigator.popUntil(context, (route) => route.isFirst),
            child: const Text('Back to home'),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _topicTile(TopicScore t, Color color) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Icon(Icons.priority_high, color: color),
        title: Text('${t.topic} (${t.subject})'),
        subtitle: LinearProgressIndicator(
          value: t.pct / 100,
          minHeight: 6,
          borderRadius: BorderRadius.circular(3),
          color: color,
        ),
        trailing: Text(
          '${t.correct}/${t.total}',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}
