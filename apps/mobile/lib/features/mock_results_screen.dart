import 'package:flutter/material.dart';

import '../app_palette.dart';
import '../data/study_repository.dart';
import '../models/study_models.dart';
import '../features/assessment_analytics_panel.dart';

class MockResultsScreen extends StatefulWidget {
  const MockResultsScreen({
    super.key,
    required this.repository,
    required this.sessionId,
    required this.timeUsedSeconds,
  });

  final StudyRepository repository;
  final String sessionId;
  final int timeUsedSeconds;

  @override
  State<MockResultsScreen> createState() => _MockResultsScreenState();
}

class _MockResultsScreenState extends State<MockResultsScreen> {
  late final Future<SessionSnapshot?> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.repository.loadSession(widget.sessionId);
  }

  String get _timeLabel {
    final minutes = widget.timeUsedSeconds ~/ 60;
    final seconds = widget.timeUsedSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Exam results')),
    body: SafeArea(
      child: FutureBuilder<SessionSnapshot?>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Text('Could not load your results. ${snapshot.error}'),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final session = snapshot.data;
          if (session == null || session.questions.isEmpty) {
            return const Center(child: Text('No questions in this exam.'));
          }
          final score = calculateScore(session.questions, session.answers);
          final subjectScores = calculateSubjectScores(
            session.questions,
            session.answers,
          );
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            children: [
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: AppPalette.ink,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${score.percentage.toStringAsFixed(0)}%',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 52,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -1.5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${score.correct} of ${score.total} questions correct',
                      style: const TextStyle(
                        color: AppPalette.softSlate,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _ResultChip(
                          label: '${score.correct} correct',
                          color: AppPalette.oliveInk,
                        ),
                        _ResultChip(
                          label: '${score.incorrect} incorrect',
                          color: AppPalette.orangeInk,
                        ),
                        _ResultChip(
                          label: '${score.unanswered} unanswered',
                          color: AppPalette.mutedInk,
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Time used: $_timeLabel',
                      style: const TextStyle(
                        color: AppPalette.softSlate,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              if (subjectScores.length > 1) ...[
                const SizedBox(height: 20),
                Text(
                  'Score by subject',
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontSize: 18),
                ),
                const SizedBox(height: 10),
                for (final entry in subjectScores.entries)
                  _SubjectScoreRow(
                    subjectName: displaySubjectName(entry.key),
                    score: entry.value,
                  ),
              ],
              const SizedBox(height: 20),
              AssessmentAnalyticsPanel(
                questions: session.questions,
                answers: session.answers,
              ),
              const SizedBox(height: 22),
              Text(
                'Review your answers',
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontSize: 18),
              ),
              const SizedBox(height: 10),
              for (var i = 0; i < session.questions.length; i++)
                _ReviewCard(
                  index: i + 1,
                  question: session.questions[i],
                  selectedOptionId: session.answers[session.questions[i].id],
                ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed:
                    () => Navigator.of(
                      context,
                    ).popUntil((route) => route.isFirst),
                icon: const Icon(Icons.home_rounded),
                label: const Text('Back to home'),
              ),
            ],
          );
        },
      ),
    ),
  );
}

class _ResultChip extends StatelessWidget {
  const _ResultChip({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(30),
      border: Border.all(color: color),
    ),
    child: Text(
      label,
      style: const TextStyle(
        color: Colors.white,
        fontWeight: FontWeight.w600,
        fontSize: 12,
      ),
    ),
  );
}

class _SubjectScoreRow extends StatelessWidget {
  const _SubjectScoreRow({required this.subjectName, required this.score});

  final String subjectName;
  final StudyScore score;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.symmetric(vertical: 5),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              subjectName,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          Text(
            '${score.correct}/${score.total}',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 44,
            child: Text(
              '${score.percentage.toStringAsFixed(0)}%',
              textAlign: TextAlign.end,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color:
                    score.percentage >= 50
                        ? AppPalette.oliveInk
                        : AppPalette.orangeInk,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({
    required this.index,
    required this.question,
    required this.selectedOptionId,
  });

  final int index;
  final StudyQuestion question;
  final String? selectedOptionId;

  @override
  Widget build(BuildContext context) {
    final correct = selectedOptionId == question.correctOptionId;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 5),
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$index. ${question.prompt}',
              style: const TextStyle(fontWeight: FontWeight.w600, height: 1.35),
            ),
            const SizedBox(height: 8),
            Text(
              selectedOptionId == null
                  ? 'Not answered · Correct answer: ${question.correctOptionId}'
                  : correct
                  ? 'Your answer is correct'
                  : 'Your answer: $selectedOptionId · Correct answer: ${question.correctOptionId}',
              style: TextStyle(
                color: correct ? AppPalette.oliveInk : AppPalette.orangeInk,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              question.explanation,
              style: const TextStyle(height: 1.4, color: AppPalette.mutedInk),
            ),
            if (question.sourceLabel.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                'Source: ${question.sourceLabel}',
                style: const TextStyle(
                  fontSize: 11,
                  color: AppPalette.regentBlue,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
