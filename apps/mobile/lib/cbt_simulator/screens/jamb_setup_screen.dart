import 'package:flutter/material.dart';

import '../models/question.dart';
import '../services/quiz_loader.dart';
import 'quiz_screen.dart';

/// Setup for a JAMB-style exam: English (compulsory) + exactly 3 other
/// subjects, one combined paper, 2 hours, aggregate over 400.
class JambSetupScreen extends StatefulWidget {
  const JambSetupScreen({super.key});

  @override
  State<JambSetupScreen> createState() => _JambSetupScreenState();
}

class _JambSetupScreenState extends State<JambSetupScreen> {
  static const String _english = QuizLoader.englishSubject;
  static const int _jambMinutes = 120; // 2 hours
  static const int _othersNeeded = 3;

  List<Question> _bank = [];
  bool _loading = true;
  final List<String> _others = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final bank = await QuizLoader.loadBank();
    if (!mounted) return;
    setState(() {
      _bank = bank;
      _loading = false;
    });
  }

  List<String> get _otherSubjects {
    final set =
        _bank.map((q) => q.subject).toSet().where((s) => s != _english).toList()
          ..sort();
    return set;
  }

  int _countFor(String subject) =>
      _bank.where((q) => q.subject == subject).length;

  int get _totalQuestions =>
      _countFor(_english) + _others.fold(0, (sum, s) => sum + _countFor(s));

  void _toggle(String subject) {
    setState(() {
      if (_others.contains(subject)) {
        _others.remove(subject);
      } else if (_others.length < _othersNeeded) {
        _others.add(subject);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('You can only choose 3 other subjects.'),
          ),
        );
      }
    });
  }

  Future<void> _start() async {
    final subjects = [_english, ..._others];
    final questions = QuizLoader.buildJambTest(_bank, subjects);
    if (questions.isEmpty) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder:
            (_) => QuizScreen(
              questions: questions,
              config: QuizConfig(
                subject: _english,
                count: questions.length,
                durationMinutes: _jambMinutes,
                isJamb: true,
                jambSubjects: subjects,
              ),
            ),
      ),
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        appBar: AppBar(title: const Text('JAMB exam')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('JAMB exam')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            color: Theme.of(context).colorScheme.secondaryContainer,
            child: const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'JAMB format: Use of English (compulsory) plus 3 other '
                'subjects, one combined paper, 2 hours. Your result is '
                'shown per subject out of 100, with an aggregate over 400.',
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Compulsory subject',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          FilterChip(
            selected: true,
            onSelected: (_) {},
            label: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
              child: Text('$_english  (${_countFor(_english)} questions)'),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Choose $_othersNeeded other subjects '
            '(${_others.length}/$_othersNeeded selected)',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children:
                _otherSubjects
                    .map(
                      (s) => FilterChip(
                        selected: _others.contains(s),
                        onSelected: (_) => _toggle(s),
                        label: Text('$s  (${_countFor(s)})'),
                      ),
                    )
                    .toList(),
          ),
          const SizedBox(height: 16),
          Text(
            'Duration: 2 hours (JAMB standard). '
            'Total questions in this paper: $_totalQuestions.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _others.length == _othersNeeded ? _start : null,
            icon: const Icon(Icons.play_arrow),
            label: const Text('Start JAMB exam'),
          ),
          const SizedBox(height: 8),
          const Text(
            'Tip: add more questions to assets/cbt_sim_questions.json to match '
            'the real JAMB counts (60 English, 40 per other subject).',
            style: TextStyle(fontStyle: FontStyle.italic),
          ),
        ],
      ),
    );
  }
}
