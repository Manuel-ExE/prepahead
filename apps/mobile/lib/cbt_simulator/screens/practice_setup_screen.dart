import 'package:flutter/material.dart';

import '../models/question.dart';
import '../services/quiz_loader.dart';
import 'practice_screen.dart';

/// Practice setup with multiple-subject selection: pick one or many
/// subjects, and the practice set combines them.
class PracticeSetupScreen extends StatefulWidget {
  const PracticeSetupScreen({super.key});

  @override
  State<PracticeSetupScreen> createState() => _PracticeSetupScreenState();
}

class _PracticeSetupScreenState extends State<PracticeSetupScreen> {
  final Set<String> _selected = {};
  String _count = '15';
  List<Question> _bank = [];
  bool _loading = true;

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

  List<String> get _subjects {
    final set = _bank.map((q) => q.subject).toSet().toList()..sort();
    return set;
  }

  int get _countInt => _count == 'All' ? _bank.length : int.parse(_count);

  Future<void> _start() async {
    if (_selected.isEmpty) return;
    // Combine every selected subject, shuffle the mix.
    final pool =
        _bank.where((q) => _selected.contains(q.subject)).toList()..shuffle();
    final questions = pool.take(_countInt).toList();
    if (questions.isEmpty) return;

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder:
            (_) => PracticeScreen(
              questions: questions,
              config: QuizConfig(
                subject:
                    _selected.length == 1
                        ? _selected.first
                        : 'Mixed (${_selected.length} subjects)',
                count: questions.length,
                durationMinutes: 0,
              ),
            ),
      ),
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final subjects = _subjects;

    return Scaffold(
      appBar: AppBar(title: const Text('Practice setup')),
      body:
          _loading
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    'Choose subjects',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Select one or more. Questions from all selected '
                    'subjects are mixed together.',
                    style: TextStyle(fontSize: 12),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children:
                        subjects
                            .map(
                              (s) => FilterChip(
                                label: Text(s),
                                selected: _selected.contains(s),
                                onSelected:
                                    (v) => setState(() {
                                      v
                                          ? _selected.add(s)
                                          : _selected.remove(s);
                                    }),
                              ),
                            )
                            .toList(),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed:
                            () => setState(() => _selected.addAll(subjects)),
                        child: const Text('Select all'),
                      ),
                      TextButton(
                        onPressed: () => setState(() => _selected.clear()),
                        child: const Text('Clear'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: _count,
                    decoration: const InputDecoration(
                      labelText: 'Questions',
                      border: OutlineInputBorder(),
                    ),
                    items:
                        const ['10', '15', '20', '30', '50', 'All']
                            .map(
                              (c) => DropdownMenuItem(value: c, child: Text(c)),
                            )
                            .toList(),
                    onChanged: (v) => setState(() => _count = v ?? _count),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: _selected.isEmpty ? null : _start,
                    icon: const Icon(Icons.edit_note),
                    label: Text(
                      _selected.isEmpty
                          ? 'Pick at least one subject'
                          : 'Start practice (${_selected.length} subject'
                              '${_selected.length == 1 ? '' : 's'})',
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
    );
  }
}
