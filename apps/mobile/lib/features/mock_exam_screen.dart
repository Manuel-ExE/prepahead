import 'dart:async';

import 'package:flutter/material.dart';

import '../app_palette.dart';
import '../data/study_repository.dart';
import '../models/study_models.dart';
import 'mock_results_screen.dart';

class MockExamScreen extends StatefulWidget {
  const MockExamScreen({
    super.key,
    required this.repository,
    required this.sessionId,
  });

  final StudyRepository repository;
  final String sessionId;

  @override
  State<MockExamScreen> createState() => _MockExamScreenState();
}

class _MockExamScreenState extends State<MockExamScreen>
    with WidgetsBindingObserver {
  late Future<SessionSnapshot?> _future;
  Timer? _timer;
  DateTime? _deadlineAt;
  int _durationSeconds = 0;
  int _remaining = 0;
  Future<void>? _pendingAnswerSave;
  bool _busy = false;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _reload();
    _timer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => _refreshRemaining(),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refreshRemaining();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  void _reload() {
    final load = widget.repository.loadSession(widget.sessionId);
    _future = load;
    unawaited(
      load
          .then<void>((session) {
            if (!mounted ||
                session == null ||
                session.mode != SessionMode.timedMock ||
                session.deadlineAt == null) {
              return;
            }
            _deadlineAt = session.deadlineAt;
            final durationSeconds =
                session.deadlineAt!.difference(session.startedAt).inSeconds;
            _durationSeconds = durationSeconds > 0 ? durationSeconds : 0;
            _refreshRemaining();
          })
          .catchError((Object _) {}),
    );
  }

  void _refreshRemaining() {
    final deadline = _deadlineAt;
    if (!mounted || deadline == null || _submitting) return;
    final milliseconds = deadline.difference(DateTime.now()).inMilliseconds;
    final remaining = milliseconds <= 0 ? 0 : (milliseconds + 999) ~/ 1000;
    if (_remaining != remaining) {
      setState(() => _remaining = remaining);
    }
    if (remaining == 0) {
      _timer?.cancel();
      unawaited(_submit(auto: true));
    }
  }

  Future<void> _answer(
    SessionSnapshot session,
    StudyQuestion question,
    String optionId,
  ) async {
    if (_busy || _submitting) return;
    setState(() => _busy = true);
    final save = widget.repository.saveAnswer(
      sessionId: session.id,
      questionId: question.id,
      optionId: optionId,
    );
    _pendingAnswerSave = save;
    try {
      await save;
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
      if (identical(_pendingAnswerSave, save)) _pendingAnswerSave = null;
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggleFlag(
    SessionSnapshot session,
    StudyQuestion question,
  ) async {
    if (_busy || _submitting) return;
    setState(() => _busy = true);
    try {
      await widget.repository.setFlagged(
        sessionId: session.id,
        questionId: question.id,
        flagged: !session.flaggedQuestions.contains(question.id),
      );
      if (mounted) {
        setState(() {
          _reload();
        });
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update the flag: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _jump(int index) async {
    if (_busy || _submitting) return;
    setState(() => _busy = true);
    try {
      await widget.repository.updateCurrentIndex(
        sessionId: widget.sessionId,
        index: index,
      );
      if (mounted) {
        setState(() {
          _reload();
        });
      }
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
    if (_submitting) return;
    setState(() => _submitting = true);
    _timer?.cancel();
    final timeUsed =
        (_durationSeconds - _remaining).clamp(0, _durationSeconds).toInt();
    try {
      final pendingSave = _pendingAnswerSave;
      if (pendingSave != null) {
        try {
          await pendingSave;
        } catch (_) {
          // A failed answer write should not prevent submission.
        }
      }
      await widget.repository.completeSession(widget.sessionId);
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder:
              (_) => MockResultsScreen(
                repository: widget.repository,
                sessionId: widget.sessionId,
                timeUsedSeconds: timeUsed,
              ),
        ),
      );
    } catch (error) {
      if (mounted) {
        setState(() => _submitting = false);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not submit: $error')));
      }
    }
  }

  Future<void> _confirmSubmit(SessionSnapshot session) async {
    if (_busy || _submitting) return;
    final unanswered = session.questions.length - session.answers.length;
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Submit exam?'),
            content: Text(
              unanswered > 0
                  ? 'You still have $unanswered unanswered question(s). Once you submit, the exam is marked.'
                  : 'All questions answered. Once you submit, the exam is marked.',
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
                    'Green means answered. A flag marks a question to revisit.',
                    style: TextStyle(fontSize: 12, color: AppPalette.mutedInk),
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
                              flagged: session.flaggedQuestions.contains(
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
  Widget build(BuildContext context) =>
      PopScope(canPop: !_submitting, child: _buildScaffold(context));

  Widget _buildScaffold(BuildContext context) => Scaffold(
    appBar: AppBar(title: _TimerChip(remaining: _remaining), centerTitle: true),
    body: FutureBuilder<SessionSnapshot?>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Text('Could not open the exam. ${snapshot.error}'),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final session = snapshot.data;
        if (session == null || session.questions.isEmpty) {
          return const Center(child: Text('This exam has no questions.'));
        }
        if (session.mode != SessionMode.timedMock ||
            session.deadlineAt == null) {
          return const Center(
            child: Text('This timed exam could not be restored.'),
          );
        }
        final index = session.currentIndex;
        final question = session.questions[index];
        final selected = session.answers[question.id];
        return Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                children: [
                  Text(
                    'Question ${index + 1} of ${session.questions.length}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: AppPalette.mutedInk,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          question.topic,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppPalette.oliveInk,
                          ),
                        ),
                      ),
                      _FlagButton(
                        flagged: session.flaggedQuestions.contains(question.id),
                        busy: _busy || _submitting,
                        onTap: () => _toggleFlag(session, question),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    question.prompt,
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
                      busy: _busy || _submitting,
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
                  border: Border(top: BorderSide(color: AppPalette.outline)),
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final navigatorButton = OutlinedButton.icon(
                      onPressed:
                          _busy || _submitting
                              ? null
                              : () => _showNavigator(session),
                      icon: const Icon(Icons.grid_view_rounded, size: 18),
                      label: Text(
                        '${session.answers.length}/${session.questions.length} answered',
                      ),
                    );
                    final submitButton = FilledButton(
                      onPressed:
                          _submitting || _busy
                              ? null
                              : () => _confirmSubmit(session),
                      child: Text(_submitting ? 'Submitting…' : 'Submit'),
                    );
                    final previousButton = OutlinedButton(
                      onPressed:
                          index > 0 && !_busy && !_submitting
                              ? () => _jump(index - 1)
                              : null,
                      child: const Text('Previous'),
                    );
                    final nextButton = FilledButton.tonal(
                      onPressed:
                          index < session.questions.length - 1 &&
                                  !_busy &&
                                  !_submitting
                              ? () => _jump(index + 1)
                              : null,
                      child: const Text('Next'),
                    );
                    final largeText =
                        MediaQuery.textScalerOf(context).scale(14) > 18;

                    if (constraints.maxWidth < 360 || largeText) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          navigatorButton,
                          const SizedBox(height: 8),
                          submitButton,
                          const SizedBox(height: 8),
                          previousButton,
                          const SizedBox(height: 8),
                          nextButton,
                        ],
                      );
                    }
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            navigatorButton,
                            const Spacer(),
                            submitButton,
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(child: previousButton),
                            const SizedBox(width: 10),
                            Expanded(child: nextButton),
                          ],
                        ),
                      ],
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
        color: urgent ? AppPalette.orangeTint : AppPalette.blueTint,
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.timer_outlined,
            size: 18,
            color: urgent ? AppPalette.orangeInk : AppPalette.oliveInk,
          ),
          const SizedBox(width: 6),
          Text(
            _label,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 15,
              color: urgent ? AppPalette.orangeInk : AppPalette.oliveInk,
            ),
          ),
        ],
      ),
    );
  }
}

class _FlagButton extends StatelessWidget {
  const _FlagButton({
    required this.flagged,
    required this.busy,
    required this.onTap,
  });

  final bool flagged;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 48,
    height: 48,
    child: IconButton(
      onPressed: busy ? null : onTap,
      padding: EdgeInsets.zero,
      icon: Icon(
        flagged ? Icons.flag_rounded : Icons.flag_outlined,
        size: 20,
        color: flagged ? AppPalette.orangeInk : AppPalette.mutedInk,
      ),
      tooltip: flagged ? 'Remove review flag' : 'Flag for review',
    ),
  );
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
      color: selected ? AppPalette.blueTint : Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: busy ? null : onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? AppPalette.oliveInk : AppPalette.outline,
              width: selected ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 15,
                backgroundColor:
                    selected ? AppPalette.oliveInk : AppPalette.blueTint,
                child: Text(
                  option.id,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                    color: selected ? Colors.white : AppPalette.ink,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  option.text,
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
    required this.flagged,
    required this.current,
    required this.onTap,
  });

  final int number;
  final bool answered;
  final bool flagged;
  final bool current;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final states = [
      if (answered) 'answered' else 'unanswered',
      if (flagged) 'flagged for review' else 'not flagged',
      if (current) 'current question',
    ].join(', ');
    return Semantics(
      container: true,
      button: true,
      onTap: onTap,
      selected: current,
      label: 'Question $number, $states',
      child: ExcludeSemantics(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: answered ? AppPalette.oliveInk : Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: current ? AppPalette.ink : AppPalette.outline,
                width: current ? 2 : 1,
              ),
            ),
            child: Stack(
              children: [
                if (flagged)
                  Positioned(
                    top: 3,
                    right: 3,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: AppPalette.orangeInk,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                Center(
                  child: Text(
                    '$number',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: answered ? Colors.white : AppPalette.ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
