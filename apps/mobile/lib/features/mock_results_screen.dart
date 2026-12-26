import 'package:flutter/material.dart';

import '../data/study_repository.dart';
import '../models/study_models.dart';
import '../widgets/academic_review_notice.dart';
import '../widgets/question_renderer.dart';
import 'assessment_analytics_panel.dart';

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
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            children: [
              if (session.questions.any((q) => q.hasPendingAcademicReview)) ...[
                const AcademicReviewNotice(
                  message:
                      'This saved exam predates academic quarantine. Its stored '
                      'score may include keys still pending human review; '
                      'affected keys and explanations are not presented as verified.',
                ),
                const SizedBox(height: 12),
              ],
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: const Color(0xFF172A3A),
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
                        color: Color(0xFFB9C6CF),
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
                          color: const Color(0xFF0A8F72),
                        ),
                        _ResultChip(
                          label: '${score.incorrect} incorrect',
                          color: const Color(0xFFA65A1A),
                        ),
                        _ResultChip(
                          label: '${score.unanswered} unanswered',
                          color: const Color(0xFF71808A),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Time used: $_timeLabel',
                      style: const TextStyle(
                        color: Color(0xFFB9C6CF),
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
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
                MockResultsReviewCard(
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

class MockResultsReviewCard extends StatelessWidget {
  const MockResultsReviewCard({
    super.key,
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
    final selectedText = _optionText(selectedOptionId);
    final correctText =
        _optionText(question.correctOptionId) ?? 'Option text unavailable';
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 5),
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            QuestionText(
              text: question.prompt,
              prefix: '$index. ',
              style: const TextStyle(fontWeight: FontWeight.w600, height: 1.35),
            ),
            const SizedBox(height: 8),
            if (question.hasPendingAcademicReview) ...[
              if (selectedOptionId != null)
                QuestionOptionText(
                  prefix: 'Your saved answer: ',
                  text: selectedText ?? 'Option text unavailable',
                ),
              const AcademicReviewNotice(
                compact: true,
                message:
                    'The stored answer key and explanation are pending human '
                    'review and are not shown as verified.',
              ),
            ] else ...[
              if (selectedOptionId == null)
                const Text(
                  'Not answered',
                  style: TextStyle(
                    color: Color(0xFF62717B),
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                )
              else ...[
                QuestionOptionText(
                  prefix: 'Your answer: ',
                  text: selectedText ?? 'Option text unavailable',
                  style: TextStyle(
                    color:
                        correct
                            ? const Color(0xFF08745D)
                            : const Color(0xFFA65A1A),
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ],
              const SizedBox(height: 4),
              QuestionOptionText(
                prefix: 'Correct answer: ',
                text: correctText,
                style: const TextStyle(
                  color: Color(0xFF08745D),
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 6),
              if (question.explanationForDisplay case final explanation?)
                Text(
                  explanation,
                  style: const TextStyle(height: 1.4, color: Color(0xFF62717B)),
                ),
            ],
            if (question.sourceLabel.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                'Source: ${question.sourceLabel}',
                style: const TextStyle(fontSize: 11, color: Color(0xFF9AA7B0)),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String? _optionText(String? optionId) {
    if (optionId == null) return null;
    for (final option in question.options) {
      if (option.id == optionId) return option.text;
    }
    return null;
  }
}
