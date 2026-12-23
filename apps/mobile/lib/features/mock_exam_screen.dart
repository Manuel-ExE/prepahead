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

class _MockExamScreenState extends State<MockExamScreen> {
  late Future<SessionSnapshot?> _future;
  Timer? _timer;
  int _remaining = 0;
  bool _busy = false;
  bool _submitting = false;
  int _pendingSaves = 0;

  @override
  void initState() {
    super.initState();
    _remaining = widget.durationSeconds;
    _reload();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      if (_remaining > 0) {
        setState(() => _remaining--);
      }
      if (_remaining == 0) {
        timer.cancel();
        _submit(auto: true);
      }
    });
    _checkExpiry();
  }

  Future<void> _checkExpiry() async {
    final session = await widget.repository.loadSession(widget.sessionId);
    if (session != null &&
        session.deadlineAt != null &&
        DateTime.now().isAfter(session.deadlineAt!)) {
      _timer?.cancel();
      if (mounted) _submit(auto: true);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _reload() => _future = widget.repository.loadSession(widget.sessionId);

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
    if (_submitting) return;
    setState(() => _submitting = true);
    _timer?.cancel();
    final timeUsed = await _calculateTimeUsed(auto);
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

  Future<int> _calculateTimeUsed(bool auto) async {
    if (!auto) return widget.durationSeconds - _remaining;
    final session = await widget.repository.loadSession(widget.sessionId);
    if (session != null &&
        session.deadlineAt != null &&
        DateTime.now().isAfter(session.deadlineAt!)) {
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

  bool _isFlagged(SessionSnapshot session) =>
      session.flaggedQuestions.contains(session.questions[session.currentIndex].id);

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
                          IconButton(
                            onPressed: _busy || _submitting
                                ? null
                                : () async {
                                    final s =
                                        await widget.repository.loadSession(
                                            widget.sessionId);
                                    if (s != null &&
                                        s.questions.isNotEmpty) {
                                      await _toggleFlag(s);
                                    }
                                  },
                            icon: Icon(
                              session.flaggedQuestions.contains(
                                      session.questions[index].id)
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

class _TimerChip