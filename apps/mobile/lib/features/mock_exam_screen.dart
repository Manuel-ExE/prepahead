import 'dart:async';

import 'package:flutter/material.dart';

import '../data/study_repository.dart';
import '../models/study_models.dart';
import 'mock_results_screen.dart';

class MockExamScreen extends StatefulWidget {
  const MockExamScreen({
    super.key,
    required this.repository,
    required this.sessionId,
    this.durationSeconds = 1200,
  });

  final StudyRepository repository;
  final String sessionId;
  final int durationSeconds;

  @override
  State<MockExamScreen> createState() => _MockExamScreenState();
}

class _MockExamScreenState extends State<MockExamScreen>
    with WidgetsBindingObserver {
  late Future<SessionSnapshot?> _future;
  Timer? _timer;
  SessionSnapshot? _session;
  int _remaining = 0;
  bool _busy = false;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _remaining = widget.durationSeconds;
    _reload();
    _timer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => _syncCountdown(),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _syncCountdown();
  }

  void _reload() {
    _future = widget.repository.loadSession(widget.sessionId);
    unawaited(_rememberSession(_future));
  }

  Future<void> _rememberSession(Future<SessionSnapshot?> future) async {
    try {
      final session = await future;
      if (!mounted || session == null) return;
      _session = session;
      _syncCountdown();
    } catch (_) {
      // FutureBuilder below presents the load error to the learner.
    }
  }

  void _syncCountdown() {
    if (!mounted || _submitting) return;
    final session = _session;
    final deadline = session?.deadlineAt;
    final remaining =
        deadline == null
            ? (_remaining - 1).clamp(0, widget.durationSeconds).toInt()
            : deadline
                .difference(DateTime.now())
                .inSeconds
                .clamp(0, widget.durationSeconds)
                .toInt();
    setState(() => _remaining = remaining);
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
    setState(() => _busy = true);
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
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggleFlag(
    SessionSnapshot session,
    StudyQuestion question,
  ) async {
    final flagged = session.flaggedQuestions.contains(question.id);
    setState(() => _busy = true);
    try {
      await widget.repository.setFlagged(
        sessionId: session.id,
        questionId: question.id,
        flagged: !flagged,
      );
      if (mounted) setState(_reload);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update the review flag: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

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
    if (_submitting) return;
    setState(() => _submitting = true);
    _timer?.cancel();
    final session = _session;
    final maxDuration =
        session?.deadlineAt == null
            ? widget.durationSeconds
            : session!.deadlineAt!
                .difference(session.startedAt)
                .inSeconds
                .clamp(0, 86400)
                .toInt();
    final elapsed =
        session == null
            ? widget.durationSeconds - _remaining
            : DateTime.now().difference(session.startedAt).inSeconds;
    final timeUsed = elapsed.clamp(0, maxDuration).toInt();
    try {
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
  Widget build(BuildContext context) => Scaffold(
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
        final index = session.currentIndex;
        final question = session.questions[index];
        final selected = session.answers[question.id];
        final isFlagged = session.flaggedQuestions.contains(question.id);
        return Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Question ${index + 1} of ${session.questions.length}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                            color: Color(0xFF62717B),
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip:
                            isFlagged
                                ? 'Remove review flag'
                                : 'Flag for review',
                        onPressed:
                            _busy ? null : () => _toggleFlag(session, question),
                        color: isFlagged ? const Color(0xFFA65A1A) : null,
                        icon: Icon(
                          isFlagged ? Icons.flag_rounded : Icons.outlined_flag,
                        ),
                      ),
                    ],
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
                      busy: _busy,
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
                            '${session.answers.length}/${session.questions.length} answered',
                          ),
                        ),
                        const Spacer(),
                        FilledButton(
                          onPressed:
                              _submitting || _busy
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
