import 'package:flutter/material.dart';

import '../app_palette.dart';
import '../data/study_repository.dart';
import '../models/explanation_status.dart';
import '../models/study_models.dart';
import 'assessment_analytics_panel.dart';
import 'practice_session_screen.dart';

/// Reopens a completed practice / Pomodoro session for full answer review.
class SessionReviewScreen extends StatefulWidget {
  const SessionReviewScreen({
n    super.key,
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
    final incorrectTopics =
        session.questions
            .where(
              (q) =>
                  session.answers[q.id] != null &&
                  session.answers[q.id] != q.correctOptionId,
            )
            .map((q) => q.topic)
            .toSet();
    if (incorrectTopics.isEmpty) {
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
                _RichAnswerCard(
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

/// Full answer review card: all options, status, explanation quality badge.
class _RichAnswerCard extends StatelessWidget {
  const _RichAnswerCard({
    required this.index,
    required this.question,
    required this.selected,
  });

  final int index;
  final StudyQuestion question;
  final String? selected;

  @override
  Widget build(BuildContext context) {
    final isCorrect = selected != null && selected == question.correctOptionId;
    final unanswered = selected == null;
    final status = classifyExplanation(
      explanation: question.explanation,
      correctOptionId: question.correctOptionId,
      optionIds: question.options.map((o) => o.id),
    );

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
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
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color:
                    unanswered
                        ? AppPalette.softSlate
                        : isCorrect
                        ? AppPalette.oliveTint
                        : AppPalette.orangeTint,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                unanswered
                    ? 'Not answered'
                    : isCorrect
                    ? 'Correct'
                    : 'Incorrect',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                  color:
                      unanswered
                          ? AppPalette.mutedInk
                          : isCorrect
                          ? AppPalette.oliveInk
                          : AppPalette.orangeInk,
                ),
              ),
            ),
            const SizedBox(height: 10),
            for (final option in question.options)
              _OptionRow(
                option: option,
                selectedId: selected,
                correctId: question.correctOptionId,
              ),
            const SizedBox(height: 10),
            if (status == ExplanationStatus.substantive ||
                status == ExplanationStatus.needsReview) ...[
              Text(
                question.explanation.trim().isEmpty
                    ? status.detail
                    : question.explanation,
                style: TextStyle(
                  height: 1.4,
                  color:
                      status == ExplanationStatus.needsReview
                          ? AppPalette.mutedInk
                          : AppPalette.ink,
                  fontSize: 13,
                  fontStyle:
                      status == ExplanationStatus.needsReview
                          ? FontStyle.italic
                          : FontStyle.normal,
                ),
              ),
              const SizedBox(height: 6),
            ],
            _ExplanationBadge(status: status),
            const SizedBox(height: 8),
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

class _OptionRow extends StatelessWidget {
  const _OptionRow({
    required this.option,
    required this.selectedId,
    required this.correctId,
  });

  final QuestionOption option;
  final String? selectedId;
  final String correctId;

  @override
  Widget build(BuildContext context) {
    final isCorrect = option.id == correctId;
    final isSelected = option.id == selectedId;
    Color? bg;
    Color border = AppPalette.outline;
    IconData? icon;
    Color iconColor = AppPalette.mutedInk;

    if (isCorrect) {
      bg = AppPalette.oliveTint;
      border = AppPalette.oliveInk;
      icon = Icons.check_circle_rounded;
      iconColor = AppPalette.oliveInk;
    } else if (isSelected) {
      bg = AppPalette.orangeTint;
      border = AppPalette.orangeInk;
      icon = Icons.cancel_rounded;
      iconColor = AppPalette.orangeInk;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${option.id}.',
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              option.text,
              style: const TextStyle(fontSize: 13, height: 1.3),
            ),
          ),
          if (icon != null) Icon(icon, size: 18, color: iconColor),
        ],
      ),
    );
  }
}

class _ExplanationBadge extends StatelessWidget {
  const _ExplanationBadge({required this.status});

  final ExplanationStatus status;

  @override
  Widget build(BuildContext context) {
    final Color bg;
    final Color fg;
    switch (status) {
      case ExplanationStatus.substantive:
        bg = AppPalette.oliveTint;
        fg = AppPalette.oliveInk;
      case ExplanationStatus.needsReview:
        bg = AppPalette.pinkTint;
        fg = AppPalette.pinkInk;
      case ExplanationStatus.missing:
      case ExplanationStatus.conflicting:
        bg = AppPalette.orangeTint;
        fg = AppPalette.orangeInk;
    }
    return Tooltip(
      message: status.detail,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          status.label,
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: fg),
        ),
      ),
    );
  }
}
