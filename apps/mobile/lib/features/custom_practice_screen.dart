import 'package:flutter/material.dart';

import '../app_palette.dart';
import '../data/study_repository.dart';
import '../models/study_models.dart';

/// Configuration returned by [CustomPracticeScreen].
class CustomPracticeConfig {
  const CustomPracticeConfig({
    required this.subjectIds,
    required this.questionCount,
    this.pomodoroPreset,
    this.customFocusSeconds,
    this.customBreakSeconds,
  });

  final List<String> subjectIds;
  final int questionCount;
  final PomodoroPreset? pomodoroPreset;
  final int? customFocusSeconds;
  final int? customBreakSeconds;
}

/// Flexible practice setup: pick one or many subjects, how many questions in
/// total, and an optional Pomodoro timer (preset or custom durations).
class CustomPracticeScreen extends StatefulWidget {
  const CustomPracticeScreen({super.key, required this.repository});

  final StudyRepository repository;

  @override
  State<CustomPracticeScreen> createState() => _CustomPracticeScreenState();
}

class _CustomPracticeScreenState extends State<CustomPracticeScreen> {
  late final Future<List<SubjectInfo>> _subjects;
  final Set<String> _selected = {};
  int _questionCount = 20;
  int _timerChoice = 0; // 0 none, 1 short, 2 long, 3 custom
  int _customFocus = 25;
  int _customBreak = 5;

  @override
  void initState() {
    super.initState();
    _subjects = widget.repository.availableSubjects();
  }

  void _start() {
    if (_selected.isEmpty) return;
    PomodoroPreset? preset;
    int? focusSeconds;
    int? breakSeconds;
    switch (_timerChoice) {
      case 1:
        preset = PomodoroPreset.shortFocus;
      case 2:
        preset = PomodoroPreset.longStudy;
      case 3:
        focusSeconds = _customFocus * 60;
        breakSeconds = _customBreak * 60;
    }
    Navigator.of(context).pop(
      CustomPracticeConfig(
        subjectIds: _selected.toList(),
        questionCount: _questionCount,
        pomodoroPreset: preset,
        customFocusSeconds: focusSeconds,
        customBreakSeconds: breakSeconds,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Custom practice')),
      body: FutureBuilder<List<SubjectInfo>>(
        future: _subjects,
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final subjects = snapshot.data!;
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            children: [
              const Text(
                'Subjects',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 4),
              const Text(
                'Select one or more subjects to combine in this session.',
                style: TextStyle(color: AppPalette.mutedInk),
              ),
              const SizedBox(height: 8),
              for (final subject in subjects)
                CheckboxListTile(
                  value: _selected.contains(subject.id),
                  onChanged: (checked) => setState(() {
                    if (checked == true) {
                      _selected.add(subject.id);
                    } else {
                      _selected.remove(subject.id);
                    }
                  }),
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text(
                    subject.name,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text('${subject.questionCount} questions offline'),
                ),
              const SizedBox(height: 18),
              Row(
                children: [
                  const Text(
                    'Questions',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: _questionCount <= 5
                        ? null
                        : () => setState(() => _questionCount -= 5),
                    icon: const Icon(Icons.remove_circle_outline_rounded),
                  ),
                  Text(
                    '$_questionCount',
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 18,
                    ),
                  ),
                  IconButton(
                    onPressed: _questionCount >= 60
                        ? null
                        : () => setState(() => _questionCount += 5),
                    icon: const Icon(Icons.add_circle_outline_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              const Text(
                'Pomodoro timer (optional)',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final option in const [
                    'No timer',
                    '25 / 5',
                    '50 / 10',
                    'Custom',
                  ])
                    ChoiceChip(
                      label: Text(option),
                      selected: _timerChoice == [
                        'No timer',
                        '25 / 5',
                        '50 / 10',
                        'Custom',
                      ].indexOf(option),
                      onSelected: (_) => setState(
                        () => _timerChoice = [
                          'No timer',
                          '25 / 5',
                          '50 / 10',
                          'Custom',
                        ].indexOf(option),
                      ),
                    ),
                ],
              ),
              if (_timerChoice == 3) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _MinuteStepper(
                        label: 'Focus minutes',
                        value: _customFocus,
                        onChanged: (v) => setState(() => _customFocus = v),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _MinuteStepper(
                        label: 'Break minutes',
                        value: _customBreak,
                        onChanged: (v) => setState(() => _customBreak = v),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 28),
              FilledButton(
                onPressed: _selected.isEmpty ? null : _start,
                child: const Text('Start practice'),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _MinuteStepper extends StatelessWidget {
  const _MinuteStepper({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(label, style: const TextStyle(color: AppPalette.mutedInk)),
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            onPressed: value <= 5 ? null : () => onChanged(value - 5),
            icon: const Icon(Icons.remove_circle_outline_rounded),
          ),
          Text(
            '$value',
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
          ),
          IconButton(
            onPressed: value >= 120 ? null : () => onChanged(value + 5),
            icon: const Icon(Icons.add_circle_outline_rounded),
          ),
        ],
      ),
    ],
  );
}
