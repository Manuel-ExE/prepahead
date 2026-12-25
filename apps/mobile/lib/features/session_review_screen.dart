import 'package:flutter/material.dart';

import '../app_palette.dart';
import '../data/study_repository.dart';
import '../models/study_models.dart';
import '../widgets/academic_review_notice.dart';
import '../widgets/question_renderer.dart';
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
  final Set<String> _bookmarkedInReview = <String>{};
  bool _bookmarkBusy = false;

  @override
  void initState() {
    super.initState();
    _future = widget.repository.loadSession(widget.sessionId).then((session) {
      _loadReviewBookmarks(session);
      return session;
    });
  }

  Future<void> _loadReviewBookmarks(SessionSnapshot? session) async {
    if (session == null) return;
    try {
      final loaded = <String>{};
      for (final question in session.questions) {
        final bookmarked = await widget.repository.isBookmarked(question.id);
        if (!mounted) return;
        if (bookmarked) loaded.add(question.id);
      }
      if (!mounted) return;
      setState(() {
        _bookmarkedInReview
          ..clear()
          ..addAll(loaded);
      });
    } catch (_) {
      // Keep review screen readable even if bookmark status cannot be read.
    }
  }

  Future<void> _toggleBookmarkInReview(String questionId) async {
    if (_bookmarkBusy) return;
    setState(() => _bookmarkBusy = true);
    try {
      await widget.repository.toggleBookmark(questionId);
      final bookmarked = await widget.repository.isBookmarked(questionId);
      if (!mounted) return;
      setState(() {
        if (bookmarked) {
          _bookmarkedInReview.add(questionId);
        } else {
          _bookmarkedInReview.remove(questionId);
        }
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not update bookmark: $error')),
      );
    } finally {
      if (mounted) setState(() => _bookmarkBusy = false);
    }
  }

  Future<void> _retryIncorrect(SessionSnapshot session) async {
    final incorrectIds =
        session.questions
            .where(
              (q) =>
                  !q.hasPendingAcademicReview &&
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
        if (!q.hasPendingAcademicReview &&
            selected != null &&
            selected != q.correctOptionId) {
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
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not start retry: $error')),
        );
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
            return Center(
              child: Text('Could not load session. ${snapshot.error}'),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final session = snapshot.data;
          if (session == null || session.questions.isEmpty) {
            return const Center(child: Text('Session not found.'));
          }
          final score = calculateScore(session.questions, session.answers);
          final incorrectCount =
              session.questions
                  .where(
                    (q) =>
                        !q.hasPendingAcademicReview &&
                        session.answers[q.id] != null &&
                        session.answers[q.id] != q.correctOptionId,
                  )
                  .length;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            children: [
              if (session.hasPendingAcademicReview) ...[
                AcademicReviewNotice(
                  message:
                      session.requiresReviewBeforeScoredResume
                          ? 'This in-progress session contains questions now '
                              'pending human review. It is opened here only so '
                              'your saved answers remain reviewable; it cannot '
                              'be continued as a scored exam. Any displayed '
                              'aggregate score may include unresolved keys.'
                          : 'This saved session predates academic quarantine. '
                              'Its stored score may include keys still pending '
                              'human review; affected keys and explanations '
                              'are not presented as verified.',
                ),
                const SizedBox(height: 12),
              ],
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
              if (!session.requiresReviewBeforeScoredResume &&
                  incorrectCount > 0) ...[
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
                    _retrying ? 'Starting…' : 'Retry $incorrectCount incorrect',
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
                  isBookmarked: _bookmarkedInReview.contains(
                    session.questions[i].id,
                  ),
                  onToggleBookmark: _toggleBookmarkInReview,
                  busy: _bookmarkBusy,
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
    required this.isBookmarked,
    required this.onToggleBookmark,
    required this.busy,
  });

  final int index;
  final StudyQuestion question;
  final String? selected;
  final bool isBookmarked;
  final Future<void> Function(String questionId) onToggleBookmark;
  final bool busy;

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
    final correctText = question.options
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
            Row(
              children: [
                Text(
                  '$index.',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    height: 1.35,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: QuestionText(
                    text: question.prompt,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      height: 1.35,
                    ),
                  ),
                ),
                IconButton(
                  icon: Icon(
                    isBookmarked
                        ? Icons.bookmark_rounded
                        : Icons.bookmark_border_rounded,
                    color: isBookmarked ? AppPalette.oliveInk : null,
                    size: 20,
                  ),
                  tooltip:
                      isBookmarked ? 'Remove bookmark' : 'Bookmark question',
                  onPressed: busy ? null : () => onToggleBookmark(question.id),
                  constraints: const BoxConstraints(),
                  padding: EdgeInsets.zero,
                ),
              ],
            ),
            const SizedBox(height: 6),
            if (question.hasPendingAcademicReview) ...[
              if (selected != null) Text('Your saved answer: $selectedText'),
              const SizedBox(height: 4),
              const AcademicReviewNotice(
                compact: true,
                message:
                    'This stored answer key and explanation are pending human '
                    'review; correctness is not presented as verified.',
              ),
            ] else if (selected == null)
              const Text(
                'Not answered',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  color: AppPalette.mutedInk,
                ),
              )
            else if (isCorrect)
              const Text(
                'Your answer is correct',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  color: AppPalette.oliveInk,
                ),
              )
            else
              QuestionOptionText(
                prefix: 'Your answer: ',
                text: selectedText ?? selected!,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  color: AppPalette.orangeInk,
                ),
              ),
            if (!question.hasPendingAcademicReview &&
                (!isCorrect || selected == null)) ...[
              const SizedBox(height: 4),
              QuestionOptionText(
                prefix: 'Correct: ',
                text: correctText ?? question.correctOptionId,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppPalette.oliveInk,
                ),
              ),
            ],
            if (question.explanationForDisplay case final explanation?) ...[
              const SizedBox(height: 8),
              Text(
                explanation,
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
