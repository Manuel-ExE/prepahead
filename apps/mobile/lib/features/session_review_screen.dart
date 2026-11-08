import 'package:flutter/material.dart';

import '../app_palette.dart';
import '../data/study_repository.dart';
import '../models/study_models.dart';
import 'assessment_analytics_panel.dart';
import 'practice_session_screen.dart';

/// Reopens a completed practice / Pomodoro session for full answer review.
class SessionReviewScreen extends StatefulWidget {
  const SessionReviewScreen({
    super.key,
    required this.repository,
    required this.sessionId,
  });

  final StudyRepository repository;
  final String sessionId;

  @override
  State<SessionReviewScreen> createState() => _SessionReviewScreenState();
}

class _SessionReviewScreenState extends State<SessionReviewScreen> {
  late final Future<SessionSnapshot?> _future;
  bool _retrying = false;

  @override
  void initState() {
    super.initState();
    _future = widget.repository.loadSession(widget.sessionId);
  }

  Future<void> _retryIncorrect(SessionSnapshot session) async {
    final incorrectIds =
        session.questions
            .where(
              (q) =>
                  session.answers[q.id] != null &&
                  session.answers[q.id] != q.correctOptionId,
            )
            .map((q) => q.topic)
            .toSet();
    if (incorrectIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No incorrect answers to retry.')),
      );
      return;
    }
    setState(() => _retrying = true);
    try {
      final topicsBySubject = <String, Set<String>>{};
      for (final q in session.questions) {
        final selected = session.answers[q.id];
        if (selected != null && selected != q.correctOptionId) {
          topicsBySubject.putIfAbsent(q.subjectId, () => {}).add(q.topic);
        }
      }
      final newSession = await widget.repository.startSession(
        topicsBySubject: topicsBySubject,
      );
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder:
              (_) => PracticeSessionScreen(
                repository: widget.repository,
                sessionId: newSession.id,
              ),
        ),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not start retry: $error')));
      }
    } finally {
      if (mounted) setState(() => _retrying = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Session review')),
    body: SafeArea(
      child: FutureBuilder<SessionSnapshot?>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text('Could not load session. ${snapshot.error}'));
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final session = snapshot.data;
          if (session == null || session.questions.isEmpty) {
            return const Center(child: Text('Session not found.'));
          }
          final score = calculateScore(session.questions, session.answers);
          final incorrectCount = score.incorrect;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            children: [
              Card(
                color: AppPalette.blueTint,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${score.percentage.toStringAsFixed(0)}%',
                        style: const TextStyle(
                          fontSize: 40,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -1,
                        ),
                      ),
                      Text(
                        '${score.correct} correct · ${score.incorrect} incorrect · '
                        '${score.unanswered} unanswered · ${score.total} total',
                        style: const TextStyle(color: AppPalette.mutedInk),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              AssessmentAnalyticsPanel(
                questions: session.questions,
                answers: session.answers,
              ),
              if (incorrectCount > 0) ...[
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _retrying ? null : () => _retryIncorrect(session),
                  icon:
                      _retrying
                          ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                          : const Icon(Icons.refresh_rounded),
                  label: Text(
                    _retrying
                        ? 'Starting…'
                        : 'Retry $incorrectCount incorrect',
                  ),
                ),
              ],
              const SizedBox(height: 18),
              const Text(
                'Answers',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
              ),
              const SizedBox(height: 8),
              for (var i = 0; i < session.questions.length; i++)
                _AnswerCard(
                  index: i + 1,
                  question: session.questions[i],
                  selected: session.answers[session.questions[i].id],
                ),
            ],
          );
        },
      ),
    ),
  );
}

class _AnswerCard extends StatelessWidget {
  const _AnswerCard({
    required this.index,
    required this.question,
    required this.selected,
  });

  final int index;
  final StudyQuestion question;
  final String? selected;

  @override
  Widget build(BuildContext context) {
    final isCorrect = selected == question.correctOptionId;
    final selectedText =
        selected == null
            ? null
            : question.options
                .where((o) => o.id == selected)
                .map((o) => o.text)
                .cast<String?>()
                .firstWhere((_) => true, orElse: () => selected);
    final correctText =
        question.options
            .where((o) => o.id == question.correctOptionId)
            .map((o) => o.text)
            .cast<String?>()
            .firstWhere((_) => true, orElse: () => question.correctOptionId);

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
            const SizedBox(height: 6),
            Text(
              selected == null
                  ? 'Not answered'
                  : isCorrect
                  ? 'Your answer is correct'
                  : 'Your answer: ${selectedText ?? selected}',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 13,
                color:
                    selected == null
                        ? AppPalette.mutedInk
                        : isCorrect
                        ? AppPalette.oliveInk
                        : AppPalette.orangeInk,
              ),
            ),
            if (!isCorrect || selected == null) ...[
              const SizedBox(height: 4),
              Text(
                'Correct: ${correctText ?? question.correctOptionId}',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppPalette.oliveInk,
                ),
              ),
            ],
            if (question.explanation.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                question.explanation,
                style: const TextStyle(
                  height: 1.4,
                  color: AppPalette.mutedInk,
                  fontSize: 13,
                ),
              ),
            ],
            const SizedBox(height: 4),
            Text(
              '${displaySubjectName(question.subjectId)} · ${question.topic}',
              style: const TextStyle(fontSize: 11, color: AppPalette.mutedInk),
            ),
          ],
        ),
      ),
    );
  }
}
