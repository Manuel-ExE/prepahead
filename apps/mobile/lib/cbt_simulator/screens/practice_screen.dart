import 'package:flutter/material.dart';

import '../models/attempt.dart';
import '../models/question.dart';
import '../services/analyzer.dart';
import '../services/gamification_service.dart';
import '../services/progress_service.dart';
import '../services/quiz_loader.dart';
import 'result_screen.dart';

/// Practice mode: no timer, instant feedback after each answer,
/// explanations shown, questions can be bookmarked.
class PracticeScreen extends StatefulWidget {
  final List<Question> questions;
  final QuizConfig config;

  const PracticeScreen({
    super.key,
    required this.questions,
    required this.config,
  });

  @override
  State<PracticeScreen> createState() => _PracticeScreenState();
}

class _PracticeScreenState extends State<PracticeScreen> {
  int _current = 0;
  bool _locked = false;
  late List<int?> _selections;
  final List<AnswerRecord> _records = [];
  Set<int> _bookmarks = {};
  final Map<int, String?> _confidence = {};

  @override
  void initState() {
    super.initState();
    _selections = List<int?>.filled(widget.questions.length, null);
    ProgressService.loadBookmarkIds().then((ids) {
      if (mounted) setState(() => _bookmarks = ids);
    });
  }

  Question get _q => widget.questions[_current];
  bool get _isLast => _current == widget.questions.length - 1;

  Future<void> _toggleBookmark() async {
    final added = await ProgressService.toggleBookmark(_q.id);
    setState(() {
      added ? _bookmarks.add(_q.id) : _bookmarks.remove(_q.id);
    });
  }

  Future<void> _next() async {
    if (!_isLast) {
      setState(() {
        _current++;
        _locked = false;
      });
      return;
    }
    final records = Analyzer.buildRecords(
      widget.questions,
      _selections,
      _confidence,
    );
    await ProgressService.recordAnswers(records);
    final reward = await GamificationService.awardAttempt(
      records: records,
      correct: records.where((r) => r.isCorrect).length,
      isJamb: false,
      isPractice: true,
    );
    if (!mounted) return;
    final finished = AttemptResult(
      date: DateTime.now(),
      records: records,
      secondsUsed: 0,
      timeUp: false,
    );
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder:
            (_) => ResultScreen(
              result: finished,
              config: widget.config,
              reward: reward,
            ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text('Practice ${_current + 1} of ${widget.questions.length}'),
        actions: [
          IconButton(
            tooltip: 'Bookmark',
            icon: Icon(
              _bookmarks.contains(_q.id)
                  ? Icons.bookmark
                  : Icons.bookmark_border,
              color: _bookmarks.contains(_q.id) ? cs.primary : null,
            ),
            onPressed: _toggleBookmark,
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
          Wrap(
            spacing: 8,
            children: [
              Chip(
                label: Text(_q.subject, style: const TextStyle(fontSize: 12)),
                visualDensity: VisualDensity.compact,
              ),
              Chip(
                label: Text(_q.topic, style: const TextStyle(fontSize: 12)),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(_q.text, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 16),
          for (var i = 0; i < _q.options.length; i++) _optionTile(i),
          if (_locked) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color:
                    _selections[_current] == _q.answerIndex
                        ? Colors.green.withOpacity(0.1)
                        : Colors.red.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color:
                      _selections[_current] == _q.answerIndex
                          ? Colors.green
                          : Colors.red,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _selections[_current] == _q.answerIndex
                        ? 'Correct!'
                        : 'Correct answer: ${_q.correctAnswer}',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color:
                          _selections[_current] == _q.answerIndex
                              ? Colors.green
                              : Colors.red,
                    ),
                  ),
                  if (_q.explanation.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      _q.explanation,
                      style: const TextStyle(fontStyle: FontStyle.italic),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton(
            onPressed: _next,
            child: Text(_isLast ? 'Finish' : 'Next'),
          ),
        ),
      ),
    );
  }

  Widget _optionTile(int i) {
    final cs = Theme.of(context).colorScheme;
    final selected = _selections[_current] == i;
    final isCorrect = i == _q.answerIndex;

    Color border = cs.outlineVariant;
    Color? bg;
    if (_locked && isCorrect) {
      border = Colors.green;
      bg = Colors.green.withOpacity(0.12);
    } else if (_locked && selected) {
      border = Colors.red;
      bg = Colors.red.withOpacity(0.12);
    } else if (selected) {
      border = cs.primary;
      bg = cs.primaryContainer;
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap:
            _locked
                ? null
                : () => setState(() {
                  _selections[_current] = i;
                  _locked = true;
                }),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: border, width: selected ? 2 : 1),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 13,
                backgroundColor:
                    _locked && isCorrect
                        ? Colors.green
                        : selected
                        ? cs.primary
                        : cs.surfaceContainerHighest,
                child: Text(
                  String.fromCharCode(65 + i),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color:
                        (_locked && isCorrect) || selected
                            ? Colors.white
                            : null,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(child: Text(_q.options[i])),
            ],
          ),
        ),
      ),
    );
  }
}
