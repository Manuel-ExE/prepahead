import 'dart:async';

import 'package:flutter/material.dart';

import '../app_palette.dart';
import '../data/study_repository.dart';
import '../models/study_models.dart';
import 'assessment_analytics_panel.dart';
import 'practice_pomodoro_banner.dart';
import 'practice_results_screen.dart';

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
        final correctOption = question.options.firstWhere(
          (option) => option.id == question.correctOptionId,
        );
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
              PracticePomodoroBanner(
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
                    Container(
                      padding: const EdgeInsets.all(15),
                      decoration: BoxDecoration(
                        color:
                            selected == question.correctOptionId
                                ? AppPalette.oliveTint
                                : AppPalette.orangeTint,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            selected == question.correctOptionId
                                ? "That's right · why it works"
                                : "Not quite · let's learn it",
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color:
                                  selected == question.correctOptionId
                                      ? AppPalette.oliveInk
                                      : AppPalette.orangeInk,
                            ),
                          ),
                          if (selected != question.correctOptionId) ...[
                            const SizedBox(height: 5),
                            Text(
                              'Correct answer: ${correctOption.id} · ${correctOption.text}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                          const SizedBox(height: 5),
                          Text(
                            question.explanation,
                            style: const TextStyle(height: 1.4),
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
