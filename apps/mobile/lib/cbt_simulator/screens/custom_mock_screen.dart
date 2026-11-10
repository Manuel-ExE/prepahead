import 'dart:math';

import 'package:flutter/material.dart';

import '../models/question.dart';
import '../services/quiz_loader.dart';
import 'quiz_screen.dart';

/// Build a custom timed mock: any subjects, any question count, any
/// duration. Empty subject selection means every subject in the bank.
class CustomMockScreen extends StatefulWidget {
  const CustomMockScreen({super.key});

  @override
  State<CustomMockScreen> createState() => _CustomMockScreenState();
}

class _CustomMockScreenState extends State<CustomMockScreen> {
  static const List<int> _countChoices = [20, 30, 50, 75, 100];
  static const List<int> _minuteChoices = [15, 30, 45, 60, 90, 120];

  List<Question> _bank = [];
  bool _loading = true;
  final Set<String> _selectedSubjects = {};
  int _count = 50;
  int _minutes = 60;

  @override
  void initState() {
    super.initState();
    QuizLoader.loadBank().then((bank) {
      if (!mounted) return;
      setState(() {
        _bank = bank;
        _loading = false;
      });
    });
  }

  /// Every distinct subject in the bank, in a stable order.
  List<String> get _subjects {
    final seen = <String>{};
    final subjects = <String>[];
    for (final q in _bank) {
      if (seen.add(q.subject)) subjects.add(q.subject);
    }
    return subjects;
  }

  /// Questions from the bank matching the selection; empty selection
  /// means all subjects.
  List<Question> get _pool {
    if (_selectedSubjects.isEmpty) return List<Question>.from(_bank);
    return _bank.where((q) => _selectedSubjects.contains(q.subject)).toList();
  }

  /// The count actually used, capped at what the selection can supply.
  int get _effectiveCount {
    final available = _pool.length;
    return _count > available ? available : _count;
  }

  OutlineInputBorder get _border {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: Theme.of(context).colorScheme.outline),
    );
  }

  Future<void> _startMock() async {
    final pool = _pool;
    pool.shuffle(Random());
    final questions = pool.take(_effectiveCount).toList();
    if (questions.isEmpty) return;

    final subjectLabel =
        _selectedSubjects.length == 1 ? _selectedSubjects.first : 'Custom mock';

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder:
            (_) => QuizScreen(
              questions: questions,
              config: QuizConfig(
                subject: subjectLabel,
                count: questions.length,
                durationMinutes: _minutes,
              ),
            ),
      ),
    );

    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    if (_loading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Custom mock')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final subjects = _subjects;
    final available = _pool.length;

    return Scaffold(
      appBar: AppBar(title: const Text('Custom mock')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Subjects',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      TextButton(
                        onPressed:
                            () => setState(
                              () => _selectedSubjects.addAll(subjects),
                            ),
                        child: const Text('Select all'),
                      ),
                      TextButton(
                        onPressed:
                            () => setState(() => _selectedSubjects.clear()),
                        child: const Text('Clear'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children:
                        subjects.map((subject) {
                          final selected = _selectedSubjects.contains(subject);
                          return FilterChip(
                            label: Text(subject),
                            selected: selected,
                            onSelected:
                                (value) => setState(() {
                                  if (value) {
                                    _selectedSubjects.add(subject);
                                  } else {
                                    _selectedSubjects.remove(subject);
                                  }
                                }),
                          );
                        }).toList(),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Leave empty to use every subject.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Settings',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    value:
                        _countChoices.contains(_count)
                            ? _count
                            : _countChoices.first,
                    decoration: InputDecoration(
                      labelText: 'Number of questions',
                      border: _border,
                    ),
                    items:
                        _countChoices
                            .map(
                              (n) => DropdownMenuItem(
                                value: n,
                                child: Text('$n questions'),
                              ),
                            )
                            .toList(),
                    onChanged: (value) {
                      if (value != null) setState(() => _count = value);
                    },
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<int>(
                    value:
                        _minuteChoices.contains(_minutes)
                            ? _minutes
                            : _minuteChoices.first,
                    decoration: InputDecoration(
                      labelText: 'Duration (minutes)',
                      border: _border,
                    ),
                    items:
                        _minuteChoices
                            .map(
                              (n) => DropdownMenuItem(
                                value: n,
                                child: Text('$n minutes'),
                              ),
                            )
                            .toList(),
                    onChanged: (value) {
                      if (value != null) setState(() => _minutes = value);
                    },
                  ),
                  const SizedBox(height: 16),
                  Text(
                    '$available questions available',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: colorScheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: available == 0 ? null : _startMock,
            icon: const Icon(Icons.play_arrow),
            label: const Text('Start mock'),
          ),
        ],
      ),
    );
  }
}
