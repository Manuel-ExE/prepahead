import 'dart:async';

import 'package:flutter/material.dart';

import '../app_palette.dart';
import '../data/study_repository.dart';
import '../models/explanation_status.dart';
import '../models/study_models.dart';
import 'assessment_analytics_panel.dart';

class PracticeSessionScreen extends StatefulWidget {
  const PracticeSessionScreen({
    super.key,
    required this.repository,
    required this.sessionId,
  });
  final StudyRepository repository;
  final String sessionId;

  @override
  State<PracticeSessionScreen> createState() => _PracticeSessionScreenState();
}

class _PracticeSessionScreenState extends State<PracticeSessionScreen>
    with WidgetsBindingObserver {
  late Future<SessionSnapshot?> _future;
  Timer? _pomodoroTicker;
  SessionSnapshot? _loadedSession;
  int _pomodoroRemaining = 0;
  bool _busy = false;
  bool _changingPomodoroPhase = false;
  String? _pomodoroError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _reload();
    _pomodoroTicker = Timer.periodic(
      const Duration(seconds: 1),
      (_) => _refreshPomodoroCountdown(),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refreshPomodoroCountdown();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pomodoroTicker?.cancel();
    super.dispose();
  }

  void _reload() {
    final future = widget.repository.loadSession(widget.sessionId);
    _future = future;
    unawaited(
      future
          .then((session) {
            if (!mounted || session == null) return;
            _loadedSession = session;
            _refreshPomodoroCountdown();
          })
          .catchError((Object _) {}),
    );
  }

  bool _isOnPomodoroBreak(SessionSnapshot session) =>
      session.hasPomodoro && session.pomodoroPhase == PomodoroPhase.breakTime;

  void _refreshPomodoroCountdown() {
    final session = _loadedSession;
    if (!mounted || session == null || !session.hasPomodoro) return;
    final deadline = session.deadlineAt;
    if (deadline == null) return;
    final milliseconds = deadline.difference(DateTime.now()).inMilliseconds;
    final remaining = milliseconds <= 0 ? 0 : (milliseconds + 999) ~/ 1000;
    if (remaining == 0) {
      if (_pomodoroRemaining != 0) {
        setState(() => _pomodoroRemaining = 0);
      }
      unawaited(_advancePomodoroPhase(session.id));
      return;
    }
    if (_pomodoroRemaining != remaining) {
      setState(() => _pomodoroRemaining = remaining);
    }
  }

  Future<void> _advancePomodoroPhase(
    String sessionId, {
    bool skipBreak = false,
  }) async {
    if (_changingPomodoroPhase) return;
    setState(() => _changingPomodoroPhase = true);
    try {
      await widget.repository.advancePomodoroPhase(
        sessionId: sessionId,
        skipBreak: skipBreak,
      );
      if (!mounted) return;
      setState(() {
        _loadedSession = null;
        _pomodoroRemaining = 0;
        _pomodoroError = null;
        _reload();
      });
    } catch (error) {
      if (mounted) {
        setState(() => _pomodoroError = 'Timer could not update: $error');
      }
    } finally {
      if (mounted) setState(() => _changingPomodoroPhase = false);
    }
  }

  Future<void> _answer(
    SessionSnapshot session,
    StudyQuestion question,
    String optionId,
  ) async {
    if (_isOnPomodoroBreak(session) || _changingPomodoroPhase) return;
    setState(() => _busy = true);
    try {
      await widget.repository.saveAnswer(
        sessionId: session.id,
        questionId: question.id,
        optionId: optionId,
      );
      if (mounted) {
        setState(() {
          _reload();
        });
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Answer was not saved: $error')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _move(SessionSnapshot session, int nextIndex) async {
    if (nextIndex < 0 ||
        nextIndex >= session.questions.length ||
        _busy ||
        _isOnPomodoroBreak(session) ||
        _changingPomodoroPhase) {
      return;
    }
    setState(() => _busy = true);
    try {
      await widget.repository.updateCurrentIndex(
        sessionId: session.id,
        index: nextIndex,
      );
      if (mounted) {
        setState(() {
          _reload();
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _finish(SessionSnapshot session) async {
    final shouldFinish = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Finish this practice?'),
            content: const Text(
              'Your answers are saved on this device. You can review them after finishing.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Keep practicing'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Finish'),
              ),
            ],
          ),
    );
    if (shouldFinish != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await widget.repository.completeSession(session.id);
      final complete = await widget.repository.loadSession(session.id);
      if (!mounted || complete == null) return;
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => PracticeResultsScreen(session: complete),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Practice'),
      actions: [
        TextButton.icon(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.bookmark_border_rounded, size: 18),
          label: const Text('Save & exit'),
        ),
      ],
    ),
    body: FutureBuilder<SessionSnapshot?>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Text('Could not load this session. ${snapshot.error}'),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final session = snapshot.data;
        if (session == null || session.questions.isEmpty) {
          return const Center(
            child: Text('This practice session is no longer available.'),
          );
        }
        final index = session.currentIndex;
        final question = session.questions[index];
        final selected = session.answers[question.id];
        final answered =
            session.answers.values.where((answer) => answer != null).length;
        final progress = (index + 1) / session.questions.length;

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'Question ${index + 1}',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const Spacer(),
                      Text(
                        '${session.questions.length} total',
                        style: const TextStyle(color: AppPalette.mutedInk),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  LinearProgressIndicator(
                    value: progress,
                    minHeight: 6,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    '$answered answered · saved on this device',
                    style: const TextStyle(
                      color: AppPalette.mutedInk,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            if (session.hasPomodoro)
              _PomodoroBanner(
                phase: session.pomodoroPhase!,
                remainingSeconds: _pomodoroRemaining,
                completedBlocks: session.pomodoroCyclesCompleted,
                busy: _changingPomodoroPhase,
                error: _pomodoroError,
                onSkipBreak:
                    session.pomodoroPhase == PomodoroPhase.breakTime
                        ? () =>
                            _advancePomodoroPhase(session.id, skipBreak: true)
                        : null,
              ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 16),
                children: [
                  Text(
                    question.subjectId.replaceAll('-', ' ').toUpperCase(),
                    style: const TextStyle(
                      color: AppPalette.oliveInk,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                      letterSpacing: .7,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    question.topic,
                    style: const TextStyle(
                      color: AppPalette.mutedInk,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    question.prompt,
                    style: const TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w700,
                      height: 1.3,
                      color: AppPalette.ink,
                    ),
                  ),
                  const SizedBox(height: 18),
                  RadioGroup<String>(
                    groupValue: selected,
                    onChanged:
                        _busy ||
                                _changingPomodoroPhase ||
                                _isOnPomodoroBreak(session)
                            ? (_) {}
                            : (value) {
                              if (value != null) {
                                _answer(session, question, value);
                              }
                            },
                    child: Column(
                      children: [
                        for (final option in question.options)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 9),
                            child: Card(
                              child: RadioListTile<String>(
                                value: option.id,
                                title: Text(option.text),
                                secondary: CircleAvatar(
                                  radius: 15,
                                  backgroundColor: AppPalette.blueTint,
                                  child: Text(
                                    option.id,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 3,
                                ),
                                activeColor: AppPalette.oliveInk,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (selected != null) ...[
                    const SizedBox(height: 6),
                    _AnswerFeedbackPanel(
                      question: question,
                      selectedOptionId: selected,
                    ),
                  ],
                ],
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final previousButton = OutlinedButton.icon(
                      onPressed:
                          index > 0 &&
                                  !_busy &&
                                  !_changingPomodoroPhase &&
                                  !_isOnPomodoroBreak(session)
                              ? () => _move(session, index - 1)
                              : null,
                      icon: const Icon(Icons.arrow_back_rounded),
                      label: const Text('Previous'),
                    );
                    final nextButton =
                        index < session.questions.length - 1
                            ? FilledButton.icon(
                              onPressed:
                                  _busy ||
                                          _changingPomodoroPhase ||
                                          _isOnPomodoroBreak(session)
                                      ? null
                                      : () => _move(session, index + 1),
                              icon: const Icon(Icons.arrow_forward_rounded),
                              label: const Text('Next'),
                            )
                            : FilledButton(
                              onPressed: _busy ? null : () => _finish(session),
                              child: const Text('Finish practice'),
                            );
                    final largeText =
                        MediaQuery.textScalerOf(context).scale(14) > 18;

                    if (constraints.maxWidth < 360 || largeText) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          previousButton,
                          const SizedBox(height: 8),
                          nextButton,
                        ],
                      );
                    }
                    return Row(
                      children: [previousButton, const Spacer(), nextButton],
                    );
                  },
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
}

class _PomodoroBanner extends StatelessWidget {
  const _PomodoroBanner({
    required this.phase,
    required this.remainingSeconds,
    required this.completedBlocks,
    required this.busy,
    required this.error,
    required this.onSkipBreak,
  });

  final PomodoroPhase phase;
  final int remainingSeconds;
  final int completedBlocks;
  final bool busy;
  final String? error;
  final VoidCallback? onSkipBreak;

  @override
  Widget build(BuildContext context) {
    final onBreak = phase == PomodoroPhase.breakTime;
    final color = onBreak ? AppPalette.regentBlue : AppPalette.oliveInk;
    final background = onBreak ? AppPalette.blueTint : AppPalette.oliveTint;
    final minutes = remainingSeconds ~/ 60;
    final seconds = remainingSeconds % 60;
    return Card(
      color: background,
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            Icon(
              onBreak
                  ? Icons.coffee_rounded
                  : Icons.center_focus_strong_rounded,
              color: color,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    onBreak
                        ? 'Break time · $completedBlocks focus blocks complete'
                        : 'Focus block ${completedBlocks + 1}',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: color,
                    ),
                  ),
                  Text(
                    '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')} remaining',
                    style: TextStyle(color: color, fontSize: 13),
                  ),
                  if (error != null)
                    Text(error!, style: const TextStyle(fontSize: 12, color: AppPalette.orangeInk)),
                ],
              ),
            ),
            if (onSkipBreak != null)
              TextButton(
                onPressed: busy ? null : onSkipBreak,
                child: const Text('Skip break'),
              ),
          ],
        ),
      ),
    );
  }
}

class PracticeResultsScreen extends StatelessWidget {
  const PracticeResultsScreen({super.key, required this.session});

  final SessionSnapshot session;

  @override
  Widget build(BuildContext context) {
    final score = calculateScore(session.questions, session.answers);
    return Scaffold(
      appBar: AppBar(title: const Text('Practice results')),
      body: ListView(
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
          const SizedBox(height: 18),
          const Text(
            'Review',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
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
    final isCorrect =
        selectedOptionId != null &&
        selectedOptionId == question.correctOptionId;
    final unanswered = selectedOptionId == null;
    final status = classifyExplanation(
      explanation: question.explanation,
      correctOptionId: question.correctOptionId,
      optionIds: question.options.map((o) => o.id),
    );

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
              unanswered
                  ? 'Not answered'
                  : isCorrect
                  ? 'Correct'
                  : 'Incorrect',
              style: TextStyle(
                color:
                    unanswered
                        ? AppPalette.mutedInk
                        : isCorrect
                        ? AppPalette.oliveInk
                        : AppPalette.orangeInk,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 8),
            for (final option in question.options)
              _ReviewOptionRow(
                option: option,
                selectedId: selectedOptionId,
                correctId: question.correctOptionId,
              ),
            const SizedBox(height: 8),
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
                fontStyle:
                    status == ExplanationStatus.needsReview
                        ? FontStyle.italic
                        : FontStyle.normal,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              status.label,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AppPalette.mutedInk,
              ),
            ),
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

class _ReviewOptionRow extends StatelessWidget {
  const _ReviewOptionRow({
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
    if (isCorrect) {
      bg = AppPalette.oliveTint;
    } else if (isSelected) {
      bg = AppPalette.orangeTint;
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color:
              isCorrect
                  ? AppPalette.oliveInk
                  : isSelected
                  ? AppPalette.orangeInk
                  : AppPalette.outline,
        ),
      ),
      child: Row(
        children: [
          Text(
            '${option.id}.',
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(option.text, style: const TextStyle(fontSize: 13)),
          ),
          if (isCorrect)
            const Icon(Icons.check_circle_rounded, size: 16, color: AppPalette.oliveInk)
          else if (isSelected)
            const Icon(Icons.cancel_rounded, size: 16, color: AppPalette.orangeInk),
        ],
      ),
    );
  }
}

/// Immediate post-answer panel shown during practice.
class _AnswerFeedbackPanel extends StatelessWidget {
  const _AnswerFeedbackPanel({
    required this.question,
    required this.selectedOptionId,
  });

  final StudyQuestion question;
  final String selectedOptionId;

  @override
  Widget build(BuildContext context) {
    final isCorrect = selectedOptionId == question.correctOptionId;
    final status = classifyExplanation(
      explanation: question.explanation,
      correctOptionId: question.correctOptionId,
      optionIds: question.options.map((o) => o.id),
    );
    final correctOption = question.options.firstWhere(
      (o) => o.id == question.correctOptionId,
      orElse: () => QuestionOption(id: question.correctOptionId, text: ''),
    );

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: isCorrect ? AppPalette.oliveTint : AppPalette.orangeTint,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isCorrect ? 'That\'s right · why it works' : 'Not quite · let\'s learn it',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: isCorrect ? AppPalette.oliveInk : AppPalette.orangeInk,
            ),
          ),
          const SizedBox(height: 8),
          for (final option in question.options)
            _ReviewOptionRow(
              option: option,
              selectedId: selectedOptionId,
              correctId: question.correctOptionId,
            ),
          if (!isCorrect) ...[
            const SizedBox(height: 6),
            Text(
              'Correct answer: ${correctOption.id} · ${correctOption.text}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ],
          const SizedBox(height: 8),
          Text(
            question.explanation.trim().isEmpty
                ? status.detail
                : question.explanation,
            style: TextStyle(
              height: 1.4,
              fontStyle:
                  status == ExplanationStatus.needsReview
                      ? FontStyle.italic
                      : FontStyle.normal,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            status.label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: AppPalette.mutedInk,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${displaySubjectName(question.subjectId)} · ${question.topic}',
            style: const TextStyle(fontSize: 11, color: AppPalette.mutedInk),
          ),
          const SizedBox(height: 8),
          const Text(
            'Quick recall: explain the idea in your own words before moving on.',
            style: TextStyle(
              fontSize: 12,
              fontStyle: FontStyle.italic,
              color: AppPalette.mutedInk,
            ),
          ),
        ],
      ),
    );
  }
}
