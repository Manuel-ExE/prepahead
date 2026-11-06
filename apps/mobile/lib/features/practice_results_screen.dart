import 'package:flutter/material.dart';

import '../app_palette.dart';
import '../models/study_models.dart';
import '../widgets/playful_ui.dart';
import 'assessment_analytics_panel.dart';

class PracticeResultsScreen extends StatelessWidget {
  const PracticeResultsScreen({super.key, required this.session});
  final SessionSnapshot session;

  @override
  Widget build(BuildContext context) {
    final score = calculateScore(session.questions, session.answers);
    return Scaffold(
      appBar: AppBar(title: const Text('Practice review')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                children: [
                  const Text(
                    'Session complete',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 19),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${score.correct} / ${score.total}',
                    style: const TextStyle(
                      fontSize: 42,
                      fontWeight: FontWeight.w800,
                      color: AppPalette.oliveInk,
                    ),
                  ),
                  Text(
                    '${score.percentage.toStringAsFixed(0)}% · ${score.incorrect} incorrect · ${score.unanswered} unanswered',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppPalette.mutedInk),
                  ),
                  if (session.pomodoroFocusSeconds != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      '${session.pomodoroCyclesCompleted} Pomodoro focus blocks completed',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppPalette.mutedInk,
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  const PracticeScoreBanner(),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          AssessmentAnalyticsPanel(
            questions: session.questions,
            answers: session.answers,
          ),
          const SizedBox(height: 18),
          const Text(
            'Review answers',
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < session.questions.length; i++)
            _ReviewQuestion(
              index: i + 1,
              question: session.questions[i],
              selectedOptionId: session.answers[session.questions[i].id],
            ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed:
                () => Navigator.of(context).popUntil((route) => route.isFirst),
            child: const Text('Back to home'),
          ),
        ],
      ),
    );
  }
}

class _ReviewQuestion extends StatelessWidget {
  const _ReviewQuestion({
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
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(14),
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
                  ? 'Not answered · Correct: ${question.correctOptionId}'
                  : correct
                  ? 'Your answer is correct'
                  : 'Your answer: $selectedOptionId · Correct: ${question.correctOptionId}',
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
          ],
        ),
      ),
    );
  }
}
