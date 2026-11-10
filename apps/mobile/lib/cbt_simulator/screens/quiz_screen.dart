import 'dart:async';

import 'package:flutter/material.dart';

import '../models/attempt.dart';
import '../models/question.dart';
import '../services/analyzer.dart';
import '../services/gamification_service.dart';
import '../services/progress_service.dart';
import '../services/quiz_loader.dart';
import '../services/storage_service.dart';
import 'result_screen.dart';

class QuizScreen extends StatefulWidget {
  final List<Question> questions;
  final QuizConfig config;

  const QuizScreen({super.key, required this.questions, required this.config});

  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  late List<int?> _selections;
  final Set<int> _flagged = {};
  int _current = 0;
  late int _remaining; // seconds
  Timer? _timer;
  bool _submitted = false;
  Set<int> _bookmarks = {};
  final Map<int, String?> _confidence = {};

  /// JAMB mode: where each subject starts in the question list.
  late final List<MapEntry<String, int>> _subjectStarts;

  @override
  void initState() {
    super.initState();
    _selections = List<int?>.filled(widget.questions.length, null);
    _remaining = widget.config.durationMinutes * 60;
    _startTimer();
    ProgressService.loadBookmarkIds().then((ids) {
      if (mounted) setState(() => _bookmarks = ids);
    });
    _subjectStarts = [];
    for (var i = 0; i < widget.questions.length; i++) {
      final s = widget.questions[i].subject;
      if (_subjectStarts.isEmpty || _subjectStarts.last.key != s) {
        _subjectStarts.add(MapEntry(s, i));
      }
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startTimer() {
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        if (_remaining > 0) _remaining--;
      });
      if (_remaining == 0) {
        _submit(timeUp: true);
      }
    });
  }

  String get _timeLabel {
    final m = (_remaining ~/ 60).toString().padLeft(2, '0');
    final s = (_remaining % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  int get _answeredCount => _selections.where((s) => s != null).length;

  void _submit({required bool timeUp}) {
    if (_submitted) return;
    _submitted = true;
    _timer?.cancel();

    final records = Analyzer.buildRecords(
      widget.questions,
      _selections,
      _confidence,
    );
    final result = AttemptResult(
      date: DateTime.now(),
      records: records,
      secondsUsed: widget.config.durationMinutes * 60 - _remaining,
      timeUp: timeUp,
    );
    // Persist for the history screen, record progress, then award XP
    // and achievements. Fire and forget from the timer path.
    StorageService.saveAttempt(Analyzer.toSavedAttempt(result));
    _awardAndShow(result, records);
  }

  Future<void> _awardAndShow(
    AttemptResult result,
    List<AnswerRecord> records,
  ) async {
    await ProgressService.recordAnswers(records);
    final reward = await GamificationService.awardAttempt(
      records: records,
      correct: result.correctCount,
      isJamb: widget.config.isJamb,
      isPractice: false,
    );
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder:
            (_) => ResultScreen(
              result: result,
              config: widget.config,
              reward: reward,
            ),
      ),
    );
  }

  Future<void> _confirmSubmit() async {
    final unanswered = widget.questions.length - _answeredCount;
    final message =
        unanswered == 0
            ? 'You have answered every question. Submit the test?'
            : 'You have $unanswered unanswered question(s). Submit anyway?';
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: const Text('Submit test'),
            content: Text(message),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Keep going'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Submit'),
              ),
            ],
          ),
    );
    if (ok == true) _submit(timeUp: false);
  }

  void _openGrid() {
    showModalBottomSheet(
      context: context,
      builder:
          (ctx) => SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: GridView.count(
                crossAxisCount: 6,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 1,
                children: List.generate(widget.questions.length, (i) {
                  final answered = _selections[i] != null;
                  final flagged = _flagged.contains(i);
                  final isCurrent = i == _current;
                  final cs = Theme.of(ctx).colorScheme;
                  return InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () {
                      setState(() => _current = i);
                      Navigator.pop(ctx);
                    },
                    child: Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color:
                            answered
                                ? cs.primary
                                : flagged
                                ? Colors.orange
                                : cs.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(8),
                        border:
                            isCurrent
                                ? Border.all(width: 2, color: cs.outline)
                                : null,
                      ),
                      child: Text(
                        '${i + 1}',
                        style: TextStyle(
                          color: answered ? Colors.white : null,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final q = widget.questions[_current];
    final isLast = _current == widget.questions.length - 1;

    return PopScope(
      canPop: false,
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.close),
            onPressed: () => _confirmQuit(),
          ),
          title: Row(
            children: [
              Expanded(
                child: Text(
                  'Question ${_current + 1} of ${widget.questions.length}',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Icon(
                Icons.timer,
                size: 18,
                color: _remaining < 60 ? Colors.red : cs.primary,
              ),
              const SizedBox(width: 4),
              Text(
                _timeLabel,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: _remaining < 60 ? Colors.red : cs.primary,
                ),
              ),
            ],
          ),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(4),
            child: LinearProgressIndicator(
              value:
                  widget.questions.isEmpty
                      ? 0
                      : _answeredCount / widget.questions.length,
              minHeight: 4,
            ),
          ),
          actions: [
            IconButton(
              tooltip: 'Bookmark question',
              icon: Icon(
                _bookmarks.contains(q.id)
                    ? Icons.bookmark
                    : Icons.bookmark_border,
                color: _bookmarks.contains(q.id) ? Colors.amber : null,
              ),
              onPressed: () async {
                final added = await ProgressService.toggleBookmark(q.id);
                setState(() {
                  added ? _bookmarks.add(q.id) : _bookmarks.remove(q.id);
                });
              },
            ),
            IconButton(
              tooltip: 'Flag for review',
              icon: Icon(
                _flagged.contains(_current) ? Icons.flag : Icons.flag_outlined,
                color: _flagged.contains(_current) ? Colors.orange : null,
              ),
              onPressed:
                  () => setState(() {
                    if (!_flagged.remove(_current)) _flagged.add(_current);
                  }),
            ),
            IconButton(
              tooltip: 'Mark: sure / guess',
              icon: Icon(
                _confidence[_current] == 'sure'
                    ? Icons.thumb_up
                    : _confidence[_current] == 'guess'
                    ? Icons.casino
                    : Icons.psychology_alt_outlined,
                color:
                    _confidence[_current] == 'sure'
                        ? Colors.green
                        : _confidence[_current] == 'guess'
                        ? Colors.orange
                        : null,
              ),
              onPressed:
                  () => setState(() {
                    final current = _confidence[_current];
                    _confidence[_current] =
                        current == null
                            ? 'sure'
                            : current == 'sure'
                            ? 'guess'
                            : null;
                  }),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (widget.config.isJamb && _subjectStarts.length > 1) ...[
              SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children:
                      _subjectStarts
                          .map(
                            (e) => Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                label: Text(e.key),
                                selected: q.subject == e.key,
                                onSelected:
                                    (_) => setState(() => _current = e.value),
                              ),
                            ),
                          )
                          .toList(),
                ),
              ),
              const SizedBox(height: 8),
            ],
            Wrap(
              spacing: 8,
              children: [
                Chip(
                  label: Text(q.subject, style: const TextStyle(fontSize: 12)),
                  visualDensity: VisualDensity.compact,
                ),
                Chip(
                  label: Text(q.topic, style: const TextStyle(fontSize: 12)),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(q.text, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            for (var i = 0; i < q.options.length; i++) _optionTile(q, i),
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                OutlinedButton(
                  onPressed:
                      _current == 0 ? null : () => setState(() => _current--),
                  child: const Text('Prev'),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: _openGrid,
                  icon: const Icon(Icons.grid_view, size: 18),
                  label: const Text('Grid'),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed:
                      isLast
                          ? _confirmSubmit
                          : () => setState(() => _current++),
                  child: Text(isLast ? 'Submit' : 'Next'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _confirmQuit() async {
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: const Text('Leave the test?'),
            content: const Text(
              'Your answers in this attempt will not be saved.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Stay'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Leave'),
              ),
            ],
          ),
    );
    if (ok == true && mounted) {
      _timer?.cancel();
      Navigator.pop(context);
    }
  }

  Widget _optionTile(Question q, int optIndex) {
    final cs = Theme.of(context).colorScheme;
    final selected = _selections[_current] == optIndex;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => setState(() => _selections[_current] = optIndex),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: selected ? cs.primaryContainer : null,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? cs.primary : cs.outlineVariant,
              width: selected ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 13,
                backgroundColor:
                    selected ? cs.primary : cs.surfaceContainerHighest,
                child: Text(
                  String.fromCharCode(65 + optIndex),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: selected ? Colors.white : null,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(child: Text(q.options[optIndex])),
            ],
          ),
        ),
      ),
    );
  }
}
