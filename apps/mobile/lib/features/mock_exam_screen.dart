import 'dart:async';

import 'package:flutter/material.dart';

import '../data/study_repository.dart';
import '../models/study_models.dart';
import '../widgets/question_renderer.dart';
import 'mock_results_screen.dart';

class MockExamScreen extends StatefulWidget {
  const MockExamScreen({
    super.key,
    required this.repository,
    required this.sessionId,
    this.durationSeconds = 1200,
    this.now = DateTime.now,
  });

  final StudyRepository repository;
  final String sessionId;
  final int durationSeconds;
  final DateTime Function() now;

  @override
  State<MockExamScreen> createState() => _MockExamScreenState();
}

class _MockExamScreenState extends State<MockExamScreen>
    with WidgetsBindingObserver {
  late Future<SessionSnapshot?> _future;
  Timer? _timer;
  DateTime? _deadlineAt;
  int _remaining = 0;
  bool _busy = false;
  bool _submitting = false;
  int _pendingSaves = 0;

  /// Set once the exam passes its deadline. After expiry the student can no
  /// longer answer, and an automatic submission is attempted.
  bool _expired = false;

  /// Non-null when the last submission attempt failed and the exam is still
  /// open. Shown inline with a Retry action so the screen never gets stuck.
  String? _submitError;

  /// Guards against navigating to the results screen more than once, so a
  /// retry can never produce duplicate results or submissions.
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _remaining = widget.durationSeconds;
    _reload();
    _startTimer();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      _timer?.cancel();
      _timer = null;
    } else if (state == AppLifecycleState.resumed) {
      _resumeFromBackground();
    }
  }

  Future<void> _resumeFromBackground() async {
    _timer?.cancel();
    _timer = null;
    if (!mounted) return;
    setState(_reload);
    try {
      final session = await _future;
      if (!mounted) return;
      if (session?.deadlineAt != null) _deadlineAt = session!.deadlineAt;
      _syncRemainingToDeadline();
      if (!_submitting && !_expired) _startTimer();
    } catch (_) {
      if (mounted && !_submitting && !_expired) _startTimer();
    }
  }

  void _startTimer() {
    if (!mounted || _submitting || _expired || _timer != null) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_deadlineAt != null) {
        _syncRemainingToDeadline();
      } else if (_remaining > 0) {
        setState(() => _remaining--);
      } else {
        _submit(auto: true);
      }
    });
  }

  void _syncRemainingToDeadline() {
    final deadline = _deadlineAt;
    if (deadline == null) return;
    final milliseconds = deadline.difference(widget.now()).inMilliseconds;
    final remaining = milliseconds <= 0 ? 0 : (milliseconds + 999) ~/ 1000;
    if (remaining != _remaining && mounted) {
      setState(() => _remaining = remaining);
    }
    if (remaining == 0 && mounted) _submit(auto: true);
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Block body on purpose: an arrow body would hand the assigned Future back to
  // setState(), which rejects callbacks that return a Future.
  void _reload() {
    _future = widget.repository.loadSession(widget.sessionId).then((session) {
      if (session?.deadlineAt != null && mounted) {
        _deadlineAt = session!.deadlineAt;
        _syncRemainingToDeadline();
      }
      return session;
    });
  }

  void _retry() {
    if (mounted) setState(_reload);
  }

  /// Releases a stuck or unusable exam so it stops blocking other sessions.
  /// Confirmed first, and non-destructive: answers stay in History.
  Future<void> _confirmAbandon() async {
    if (_submitting) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (dialogContext) => AlertDialog(
            title: const Text('Abandon this exam?'),
            content: const Text(
              'Your answers are kept in History, but this exam will no longer '
              'block new practice or mock exams.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Keep going'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: const Text('Abandon'),
              ),
            ],
          ),
    );
    if (confirmed != true) return;
    _timer?.cancel();
    try {
      await widget.repository.abandonSession(widget.sessionId);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not abandon the exam: $error')),
        );
      }
      return;
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _answer(
    SessionSnapshot session,
    StudyQuestion question,
    String optionId,
  ) async {
    setState(() {
      _busy = true;
      _pendingSaves++;
    });
    try {
      await widget.repository.saveAnswer(
        sessionId: session.id,
        questionId: question.id,
        optionId: optionId,
      );
      if (mounted) setState(_reload);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Answer was not saved: $error')));
      }
    } finally {
      _pendingSaves--;
      if (mounted) setState(() => _busy = false);
    }
  }

  bool get _submitBlocked => _submitting || _pendingSaves > 0;

  Future<void> _jump(int index) async {
    setState(() => _busy = true);
    try {
      await widget.repository.updateCurrentIndex(
        sessionId: widget.sessionId,
        index: index,
      );
      if (mounted) setState(_reload);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not move to that question: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submit({required bool auto}) async {
    if (_submitting || _navigated) return;
    if (auto) _expired = true;
    setState(() {
      _submitting = true;
      _submitError = null;
    });
    _timer?.cancel();
    _timer = null;
    try {
      // Both steps can fail (a stalled read or an interrupted write). They are
      // wrapped together so a failure in either leaves the screen recoverable
      // instead of stuck on "Submitting…".
      final timeUsed = await _calculateTimeUsed(auto);
      await widget.repository.completeSession(widget.sessionId);
      if (!mounted) return;
      await _navigateToResults(timeUsed);
    } catch (error) {
      await _handleSubmitFailure(error);
    }
  }

  Future<void> _navigateToResults(int timeUsedSeconds) async {
    if (!mounted || _navigated) return;
    _navigated = true;
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder:
            (_) => MockResultsScreen(
              repository: widget.repository,
              sessionId: widget.sessionId,
              timeUsedSeconds: timeUsedSeconds,
            ),
      ),
    );
  }

  /// Recovers from a failed submission. The completion write may have landed
  /// even though a later step threw, so the persisted status is checked before
  /// offering a retry — a finished exam goes straight to its results, and a
  /// retry can never submit twice.
  Future<void> _handleSubmitFailure(Object error) async {
    if (!mounted) return;
    SessionSnapshot? session;
    try {
      session = await widget.repository.loadSession(widget.sessionId);
    } catch (_) {
      session = null;
    }
    if (!mounted) return;
    if (session != null && session.status != 'in_progress') {
      await _navigateToResults(_resolveTimeUsed(session));
      return;
    }
    setState(() {
      _submitting = false;
      _submitError = '$error';
    });
  }

  /// Best-effort time-used value used when recovering an already-finished exam
  /// whose waiting path failed. Falls back to the elapsed countdown.
  int _resolveTimeUsed(SessionSnapshot session) {
    final deadline = _deadlineAt ?? session.deadlineAt;
    if (deadline != null && !widget.now().isBefore(deadline)) {
      return deadline.difference(session.startedAt).inSeconds;
    }
    return (widget.durationSeconds - _remaining).clamp(
      0,
      widget.durationSeconds,
    );
  }

  Future<int> _calculateTimeUsed(bool auto) async {
    if (!auto) return widget.durationSeconds - _remaining;
    final session = await widget.repository.loadSession(widget.sessionId);
    if (session != null &&
        session.deadlineAt != null &&
        !widget.now().isBefore(session.deadlineAt!)) {
      return session.deadlineAt!.difference(session.startedAt).inSeconds;
    }
    return widget.durationSeconds - _remaining;
  }

  Future<void> _confirmSubmit(SessionSnapshot session) async {
    final unanswered = session.questions.length - session.answers.length;
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Submit exam?'),
            content: Text(
              unanswered > 0
                  ? 'You still have $unanswered unanswered '
                      'question(s). Once you submit, the exam is marked.'
                  : 'All questions answered. Once you submit, '
                      'the exam is marked.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Keep going'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('Submit'),
              ),
            ],
          ),
    );
    if (confirmed == true) {
      await _submit(auto: false);
    }
  }

  bool _isFlagged(SessionSnapshot session) {
    final current = session.questions[session.currentIndex].id;
    return session.flaggedQuestions.contains(current);
  }

  Future<void> _toggleFlag(SessionSnapshot session) async {
    final questionId = session.questions[session.currentIndex].id;
    final currentlyFlagged = _isFlagged(session);
    await widget.repository.setFlagged(
      sessionId: widget.sessionId,
      questionId: questionId,
      flagged: !currentlyFlagged,
    );
    if (mounted) setState(_reload);
  }

  void _showNavigator(SessionSnapshot session) {
    showModalBottomSheet<void>(
      context: context,
      builder:
          (sheetContext) => SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Jump to a question',
                    style: Theme.of(sheetContext).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Green means answered.',
                    style: TextStyle(fontSize: 12, color: Color(0xFF62717B)),
                  ),
                  const SizedBox(height: 12),
                  Flexible(
                    child: SingleChildScrollView(
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (var i = 0; i < session.questions.length; i++)
                            _NavigatorBox(
                              number: i + 1,
                              answered: session.answers.containsKey(
                                session.questions[i].id,
                              ),
                              current: i == session.currentIndex,
                              onTap: () {
                                Navigator.of(sheetContext).pop();
                                _jump(i);
                              },
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
    );
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_submitting,
    child: Scaffold(
      appBar: AppBar(
        title: _TimerChip(remaining: _remaining),
        centerTitle: true,
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Exam options',
            onSelected: (value) {
              if (value == 'abandon') _confirmAbandon();
            },
            itemBuilder:
                (context) => const [
                  PopupMenuItem<String>(
                    value: 'abandon',
                    child: Text('Abandon exam'),
                  ),
                ],
          ),
        ],
      ),
      body: FutureBuilder<SessionSnapshot?>(
        future: _future,
        builder: (context, snapshot) {
          // A completed future that resolves to null is NOT "still loading".
          // AsyncSnapshot.hasData is (data != null), so gating on hasData alone
          // left the screen spinning forever — a blank body with only the
          // timer — whenever the session could not be resolved.
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return _ExamUnavailable(
              message: 'Could not open this exam.',
              details: '${snapshot.error}',
              onRetry: _retry,
              onAbandon: _confirmAbandon,
            );
          }
          final session = snapshot.data;
          if (session == null) {
            return _ExamUnavailable(
              message: 'This exam is no longer available.',
              details:
                  'It may have been finished or removed on another device. '
                  'Abandon it to start a new exam.',
              onRetry: _retry,
              onAbandon: _confirmAbandon,
            );
          }
          if (session.questions.isEmpty) {
            return _ExamUnavailable(
              message: 'This exam has no questions.',
              details:
                  'The question bank was not ready when this exam started. '
                  'Abandon it and start again.',
              onRetry: _retry,
              onAbandon: _confirmAbandon,
            );
          }
          if (session.hasMissingQuestions) {
            return _ExamUnavailable(
              message: 'Some questions could not be loaded.',
              details:
                  'Loaded ${session.questions.length} of '
                  '${session.expectedQuestionCount}. Abandon this exam and '
                  'start again to rebuild it.',
              onRetry: _retry,
              onAbandon: _confirmAbandon,
            );
          }
          final index = session.currentIndex;
          final question = session.questions[index];
          final selected = session.answers[question.id];
          return Column(
            children: [
              if (_submitError != null)
                _SubmitErrorBanner(
                  details: _submitError!,
                  onRetry: () => _submit(auto: _expired),
                ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                  children: [
                    Text(
                      'Question ${index + 1} of ${session.questions.length}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: Color(0xFF62717B),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      question.topic,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF0A8F72),
                      ),
                    ),
                    const SizedBox(height: 12),
                    QuestionText(
                      text: question.prompt,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 18),
                    for (final option in question.options)
                      _OptionTile(
                        option: option,
                        selected: selected == option.id,
                        // After expiry the exam is over: no further answers.
                        busy: _busy || _expired,
                        onTap: () => _answer(session, question, option.id),
                      ),
                  ],
                ),
              ),
              SafeArea(
                child: Container(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    border: Border(top: BorderSide(color: Color(0xFFE3E9E7))),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          OutlinedButton.icon(
                            onPressed:
                                _busy ? null : () => _showNavigator(session),
                            icon: const Icon(Icons.grid_view_rounded, size: 18),
                            label: Text(
                              '${session.answers.length}/'
                              '${session.questions.length} answered',
                            ),
                          ),
                          IconButton(
                            onPressed:
                                _busy || _submitting
                                    ? null
                                    : () async {
                                      final s = await widget.repository
                                          .loadSession(widget.sessionId);
                                      if (s != null && s.questions.isNotEmpty) {
                                        await _toggleFlag(s);
                                      }
                                    },
                            icon: Icon(
                              session.flaggedQuestions.contains(
                                    session.questions[index].id,
                                  )
                                  ? Icons.flag
                                  : Icons.flag_outlined,
                            ),
                            tooltip: 'Flag for review',
                          ),
                          const Spacer(),
                          FilledButton(
                            onPressed:
                                _submitBlocked
                                    ? null
                                    : () => _confirmSubmit(session),
                            child: Text(_submitting ? 'Submitting…' : 'Submit'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed:
                                  index > 0 && !_busy
                                      ? () => _jump(index - 1)
                                      : null,
                              child: const Text('Previous'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: FilledButton.tonal(
                              onPressed:
                                  index < session.questions.length - 1 && !_busy
                                      ? () => _jump(index + 1)
                                      : null,
                              child: const Text('Next'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
}

/// Shown inline when a submission attempt failed but the exam is still open,
/// so the student gets clear feedback and a safe way to try again instead of a
/// permanently stuck "Submitting…" screen.
class _SubmitErrorBanner extends StatelessWidget {
  const _SubmitErrorBanner({required this.details, required this.onRetry});

  final String details;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    color: const Color(0xFFFDECEC),
    padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
    child: Row(
      children: [
        const Icon(
          Icons.error_outline_rounded,
          color: Color(0xFFB3261E),
          size: 20,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Your exam could not be submitted. Your answers are saved.',
                style: TextStyle(fontSize: 13, color: Color(0xFFB3261E)),
              ),
              const SizedBox(height: 2),
              Text(
                details,
                style: const TextStyle(fontSize: 11, color: Color(0xFF7A2E29)),
              ),
            ],
          ),
        ),
        TextButton(onPressed: onRetry, child: const Text('Retry')),
      ],
    ),
  );
}

class _TimerChip extends StatelessWidget {
  const _TimerChip({required this.remaining});

  final int remaining;

  String get _label {
    final minutes = remaining ~/ 60;
    final seconds = remaining % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final urgent = remaining <= 60;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: urgent ? const Color(0xFFFDECEC) : const Color(0xFFE2F4EF),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.timer_outlined,
            size: 18,
            color: urgent ? const Color(0xFFB3261E) : const Color(0xFF08745D),
          ),
          const SizedBox(width: 6),
          Text(
            _label,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 15,
              color: urgent ? const Color(0xFFB3261E) : const Color(0xFF08745D),
            ),
          ),
        ],
      ),
    );
  }
}

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    required this.option,
    required this.selected,
    required this.busy,
    required this.onTap,
  });

  final QuestionOption option;
  final bool selected;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Material(
      color: selected ? const Color(0xFFE2F4EF) : Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: busy ? null : onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color:
                  selected ? const Color(0xFF0A8F72) : const Color(0xFFE3E9E7),
              width: selected ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 15,
                backgroundColor:
                    selected
                        ? const Color(0xFF0A8F72)
                        : const Color(0xFFF0F3F2),
                child: Text(
                  option.id,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                    color: selected ? Colors.white : const Color(0xFF172A3A),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: QuestionOptionText(
                  text: option.text,
                  style: const TextStyle(height: 1.35, fontSize: 15),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _NavigatorBox extends StatelessWidget {
  const _NavigatorBox({
    required this.number,
    required this.answered,
    required this.current,
    required this.onTap,
  });

  final int number;
  final bool answered;
  final bool current;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(10),
    child: Container(
      width: 44,
      height: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: answered ? const Color(0xFF0A8F72) : Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: current ? const Color(0xFF172A3A) : const Color(0xFFE3E9E7),
          width: current ? 2 : 1,
        ),
      ),
      child: Text(
        '$number',
        style: TextStyle(
          fontWeight: FontWeight.w700,
          color: answered ? Colors.white : const Color(0xFF172A3A),
        ),
      ),
    ),
  );
}

/// Replaces the simulator body when the exam cannot be shown, so the student
/// never faces a blank screen: they can retry or release the stuck session.
class _ExamUnavailable extends StatelessWidget {
  const _ExamUnavailable({
    required this.message,
    required this.details,
    required this.onRetry,
    required this.onAbandon,
  });

  final String message;
  final String details;
  final VoidCallback onRetry;
  final VoidCallback onAbandon;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.error_outline_rounded,
            size: 44,
            color: Color(0xFFB3261E),
          ),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
          ),
          const SizedBox(height: 8),
          Text(
            details,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFF62717B), fontSize: 13),
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              OutlinedButton(onPressed: onRetry, child: const Text('Retry')),
              const SizedBox(width: 10),
              FilledButton(
                onPressed: onAbandon,
                child: const Text('Abandon exam'),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
