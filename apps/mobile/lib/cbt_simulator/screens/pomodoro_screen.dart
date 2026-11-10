import 'dart:async';

import 'package:flutter/material.dart';

import '../models/question.dart';
import '../services/progress_service.dart';
import '../services/quiz_loader.dart';
import 'practice_screen.dart';

/// Flexible pomodoro study timer: choose your own focus and break
/// lengths and the subject(s) you are studying. Completing a focus
/// session counts towards the study streak, and a quick practice set
/// can be launched during breaks.
class PomodoroScreen extends StatefulWidget {
  const PomodoroScreen({super.key});

  @override
  State<PomodoroScreen> createState() => _PomodoroScreenState();
}

class _PomodoroScreenState extends State<PomodoroScreen> {
  static const List<int> _focusOptions = [10, 15, 20, 25, 30, 45, 50, 60];
  static const List<int> _shortOptions = [3, 5, 10, 15];
  static const List<int> _longOptions = [10, 15, 20, 30];

  int _focusMin = 25;
  int _shortBreakMin = 5;
  int _longBreakMin = 15;

  bool _isBreak = false;
  bool _running = false;
  int _completedSessions = 0;
  int _secondsLeft = 25 * 60;
  Timer? _timer;

  /// Subjects picked for this study session (empty = all subjects).
  final Set<String> _studySubjects = {};
  List<Question> _bank = [];

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _loadSettings() async {
    final p = await ProgressService.load();
    final bank = await QuizLoader.loadBank();
    if (!mounted) return;
    setState(() {
      _focusMin = p.pomodoroFocusMin;
      _shortBreakMin = p.pomodoroShortMin;
      _longBreakMin = p.pomodoroLongMin;
      _secondsLeft = _focusMin * 60;
      _bank = bank;
    });
  }

  List<String> get _subjects {
    final set = _bank.map((q) => q.subject).toSet().toList()..sort();
    return set;
  }

  int get _phaseTotal =>
      (_isBreak
          ? (_completedSessions % 4 == 0 ? _longBreakMin : _shortBreakMin)
          : _focusMin) *
      60;

  void _toggleRun() {
    if (_running) {
      _timer?.cancel();
      setState(() => _running = false);
      return;
    }
    setState(() => _running = true);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_secondsLeft > 0) {
        setState(() => _secondsLeft--);
      } else {
        _phaseDone();
      }
    });
  }

  Future<void> _phaseDone() async {
    _timer?.cancel();
    setState(() => _running = false);

    final justFinishedFocus = !_isBreak;
    if (justFinishedFocus) {
      _completedSessions++;
      await ProgressService.registerPomodoro();
    }
    if (!mounted) return;

    setState(() {
      _isBreak = !_isBreak;
      _secondsLeft = _phaseTotal;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          justFinishedFocus
              ? (_completedSessions % 4 == 0
                  ? 'Focus session complete! Take a long break.'
                  : 'Focus session complete! Take a short break.')
              : 'Break over. Back to focus!',
        ),
      ),
    );
  }

  void _reset() {
    _timer?.cancel();
    setState(() {
      _running = false;
      _isBreak = false;
      _secondsLeft = _focusMin * 60;
    });
  }

  /// Quick practice set from the selected subjects during a break.
  Future<void> _quickPractice() async {
    final pool =
        _bank
            .where(
              (q) =>
                  _studySubjects.isEmpty || _studySubjects.contains(q.subject),
            )
            .toList()
          ..shuffle();
    final questions = pool.take(5).toList();
    if (questions.isEmpty) return;
    _timer?.cancel();
    setState(() => _running = false);
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder:
            (_) => PracticeScreen(
              questions: questions,
              config: QuizConfig(
                subject:
                    _studySubjects.isEmpty
                        ? 'All subjects'
                        : 'Study session mix',
                count: questions.length,
                durationMinutes: 0,
              ),
            ),
      ),
    );
  }

  Future<void> _saveSettings() async {
    await ProgressService.savePomodoroSettings(
      _focusMin,
      _shortBreakMin,
      _longBreakMin,
    );
  }

  String get _timeLabel {
    final m = (_secondsLeft ~/ 60).toString().padLeft(2, '0');
    final s = (_secondsLeft % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Pomodoro')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Center(
            child: Column(
              children: [
                Text(
                  _isBreak ? 'Break time' : 'Focus',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: _isBreak ? Colors.teal : cs.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      height: 200,
                      width: 200,
                      child: CircularProgressIndicator(
                        value:
                            _secondsLeft / (_phaseTotal == 0 ? 1 : _phaseTotal),
                        strokeWidth: 10,
                        color: _isBreak ? Colors.teal : cs.primary,
                        backgroundColor: cs.surfaceContainerHighest,
                      ),
                    ),
                    Text(
                      _timeLabel,
                      style: Theme.of(context).textTheme.displayMedium
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(4, (i) {
                    final done =
                        i < _completedSessions % 4 ||
                        (_completedSessions > 0 && _completedSessions % 4 == 0);
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Icon(
                        done ? Icons.circle : Icons.circle_outlined,
                        size: 12,
                        color: done ? cs.primary : cs.outlineVariant,
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    FilledButton.icon(
                      onPressed: _toggleRun,
                      icon: Icon(_running ? Icons.pause : Icons.play_arrow),
                      label: Text(_running ? 'Pause' : 'Start'),
                    ),
                    const SizedBox(width: 12),
                    OutlinedButton(
                      onPressed: _phaseDone,
                      child: const Text('Skip'),
                    ),
                    const SizedBox(width: 12),
                    TextButton(onPressed: _reset, child: const Text('Reset')),
                  ],
                ),
                const SizedBox(height: 12),
                if (_isBreak)
                  FilledButton.tonalIcon(
                    onPressed: _quickPractice,
                    icon: const Icon(Icons.edit_note),
                    label: const Text('Quick practice (5 questions)'),
                  ),
                const SizedBox(height: 8),
                Text(
                  'Focus sessions completed: $_completedSessions',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Session settings',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          value:
                              _focusOptions.contains(_focusMin)
                                  ? _focusMin
                                  : 25,
                          decoration: const InputDecoration(
                            labelText: 'Focus (min)',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          items:
                              _focusOptions
                                  .map(
                                    (v) => DropdownMenuItem(
                                      value: v,
                                      child: Text('$v'),
                                    ),
                                  )
                                  .toList(),
                          onChanged: (v) {
                            if (v == null || _running) return;
                            setState(() {
                              _focusMin = v;
                              if (!_isBreak) {
                                _secondsLeft = _focusMin * 60;
                              }
                            });
                            _saveSettings();
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          value:
                              _shortOptions.contains(_shortBreakMin)
                                  ? _shortBreakMin
                                  : 5,
                          decoration: const InputDecoration(
                            labelText: 'Short break',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          items:
                              _shortOptions
                                  .map(
                                    (v) => DropdownMenuItem(
                                      value: v,
                                      child: Text('$v'),
                                    ),
                                  )
                                  .toList(),
                          onChanged: (v) {
                            if (v == null || _running) return;
                            setState(() {
                              _shortBreakMin = v;
                              if (_isBreak && _completedSessions % 4 != 0) {
                                _secondsLeft = _shortBreakMin * 60;
                              }
                            });
                            _saveSettings();
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          value:
                              _longOptions.contains(_longBreakMin)
                                  ? _longBreakMin
                                  : 15,
                          decoration: const InputDecoration(
                            labelText: 'Long break',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          items:
                              _longOptions
                                  .map(
                                    (v) => DropdownMenuItem(
                                      value: v,
                                      child: Text('$v'),
                                    ),
                                  )
                                  .toList(),
                          onChanged: (v) {
                            if (v == null || _running) return;
                            setState(() => _longBreakMin = v);
                            _saveSettings();
                          },
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 24),
                  Text(
                    'Study subjects',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Optional: pick what this session is for. Quick '
                    'practice during breaks draws from them.',
                    style: TextStyle(fontSize: 12),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children:
                        _subjects
                            .map(
                              (s) => FilterChip(
                                label: Text(s),
                                selected: _studySubjects.contains(s),
                                onSelected:
                                    (v) => setState(() {
                                      v
                                          ? _studySubjects.add(s)
                                          : _studySubjects.remove(s);
                                    }),
                              ),
                            )
                            .toList(),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
