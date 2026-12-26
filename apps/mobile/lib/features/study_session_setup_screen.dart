import 'package:flutter/material.dart';

import '../app_palette.dart';
import '../data/study_repository.dart';
import '../models/pomodoro.dart';
import '../models/study_models.dart';

/// Chooses a study rhythm (a built-in preset or a custom one) and an optional
/// subject scope, then returns a [PomodoroLaunch] to the caller. The screen
/// only replaces the old preset picker — the timer itself still lives in the
/// practice session, so nothing here competes with it.
class StudySessionSetupScreen extends StatefulWidget {
  const StudySessionSetupScreen({super.key, required this.repository});

  final StudyRepository repository;

  @override
  State<StudySessionSetupScreen> createState() =>
      _StudySessionSetupScreenState();
}

class _StudySessionSetupScreenState extends State<StudySessionSetupScreen> {
  List<SubjectInfo> _subjects = const [];
  final Set<String> _selectedSubjects = <String>{};
  bool _showCustom = false;

  int _focusMinutes = PomodoroConfig.shortStudy.focusMinutes;
  int _shortBreakMinutes = PomodoroConfig.shortStudy.shortBreakMinutes;
  int _longBreakMinutes = PomodoroConfig.shortStudy.longBreakMinutes;
  int _cyclesBeforeLongBreak = PomodoroConfig.shortStudy.cyclesBeforeLongBreak;

  @override
  void initState() {
    super.initState();
    _loadSubjects();
  }

  Future<void> _loadSubjects() async {
    try {
      final subjects = await widget.repository.availableSubjects();
      if (!mounted) return;
      setState(() => _subjects = subjects);
    } catch (_) {
      // A missing subject list must never block choosing a rhythm.
    }
  }

  PomodoroConfig get _customConfig =>
      PomodoroConfig(
        focusMinutes: _focusMinutes,
        shortBreakMinutes: _shortBreakMinutes,
        longBreakMinutes: _longBreakMinutes,
        cyclesBeforeLongBreak: _cyclesBeforeLongBreak,
      ).normalized();

  void _launch(PomodoroConfig config, {required int questionLimit}) {
    Navigator.of(context).pop(
      PomodoroLaunch(
        config: config.normalized(),
        questionLimit: questionLimit,
        subjectIds:
            _selectedSubjects.isEmpty ? null : _selectedSubjects.toList(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Choose your study rhythm')),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      children: [
        Text(
          'Small steps count.',
          style: Theme.of(
            context,
          ).textTheme.headlineMedium?.copyWith(fontSize: 26),
        ),
        const SizedBox(height: 7),
        const Text(
          'Pick a focus block. PrepAhead will keep the timer with your saved session and guide you into breaks.',
          style: TextStyle(height: 1.4, color: AppPalette.mutedInk),
        ),
        const SizedBox(height: 20),
        for (final preset in PomodoroPreset.values) ...[
          _PresetCard(
            preset: preset,
            onTap:
                () => _launch(
                  preset == PomodoroPreset.longStudy
                      ? PomodoroConfig.longStudy
                      : PomodoroConfig.shortStudy,
                  questionLimit: preset.questionLimit,
                ),
          ),
          const SizedBox(height: 12),
        ],
        _CustomRhythmCard(
          expanded: _showCustom,
          focusMinutes: _focusMinutes,
          shortBreakMinutes: _shortBreakMinutes,
          longBreakMinutes: _longBreakMinutes,
          cyclesBeforeLongBreak: _cyclesBeforeLongBreak,
          onToggle: () => setState(() => _showCustom = !_showCustom),
          onFocusChanged: (value) => setState(() => _focusMinutes = value),
          onShortBreakChanged:
              (value) => setState(() => _shortBreakMinutes = value),
          onLongBreakChanged:
              (value) => setState(() => _longBreakMinutes = value),
          onCyclesChanged:
              (value) => setState(() => _cyclesBeforeLongBreak = value),
          onStart: () => _launch(_customConfig, questionLimit: 10),
        ),
        const SizedBox(height: 18),
        _SubjectSelector(
          subjects: _subjects,
          selected: _selectedSubjects,
          onChanged: (id, isSelected) {
            setState(() {
              if (isSelected) {
                _selectedSubjects.add(id);
              } else {
                _selectedSubjects.remove(id);
              }
            });
          },
        ),
        const SizedBox(height: 14),
        const Text(
          'The timer continues while the app is in the background. During a break, your answers stay saved and you can skip ahead to focus early.',
          style: TextStyle(
            fontSize: 12,
            height: 1.4,
            color: AppPalette.mutedInk,
          ),
        ),
      ],
    ),
  );
}

class _PresetCard extends StatelessWidget {
  const _PresetCard({required this.preset, required this.onTap});

  final PomodoroPreset preset;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isLong = preset == PomodoroPreset.longStudy;
    final color = isLong ? AppPalette.deepBlue : AppPalette.oliveInk;
    final softColor = isLong ? AppPalette.orangeTint : AppPalette.oliveTint;
    return Card(
      color: color,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      preset.title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 19,
                      ),
                    ),
                  ),
                  const Icon(Icons.arrow_forward_rounded, color: Colors.white),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _PresetPill(
                    icon: Icons.center_focus_strong_rounded,
                    text: '${preset.focusMinutes} min focus',
                    background: softColor,
                    foreground: color,
                  ),
                  _PresetPill(
                    icon: Icons.coffee_rounded,
                    text: '${preset.breakMinutes} min break',
                    background: Colors.white.withValues(alpha: 0.18),
                    foreground: Colors.white,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                '${preset.questionLimit} questions · answers save as you go',
                style: TextStyle(color: softColor, fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CustomRhythmCard extends StatelessWidget {
  const _CustomRhythmCard({
    required this.expanded,
    required this.focusMinutes,
    required this.shortBreakMinutes,
    required this.longBreakMinutes,
    required this.cyclesBeforeLongBreak,
    required this.onToggle,
    required this.onFocusChanged,
    required this.onShortBreakChanged,
    required this.onLongBreakChanged,
    required this.onCyclesChanged,
    required this.onStart,
  });

  final bool expanded;
  final int focusMinutes;
  final int shortBreakMinutes;
  final int longBreakMinutes;
  final int cyclesBeforeLongBreak;
  final VoidCallback onToggle;
  final ValueChanged<int> onFocusChanged;
  final ValueChanged<int> onShortBreakChanged;
  final ValueChanged<int> onLongBreakChanged;
  final ValueChanged<int> onCyclesChanged;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: onToggle,
            child: Row(
              children: [
                const Icon(Icons.tune_rounded, color: AppPalette.oliveInk),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Custom rhythm',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                  ),
                ),
                Icon(
                  expanded
                      ? Icons.expand_less_rounded
                      : Icons.expand_more_rounded,
                  color: AppPalette.mutedInk,
                ),
              ],
            ),
          ),
          if (expanded) ...[
            const SizedBox(height: 6),
            _StepperRow(
              label: 'Focus length',
              valueLabel: '$focusMinutes min',
              onDecrease:
                  focusMinutes <= PomodoroConfig.minFocusMinutes
                      ? null
                      : () => onFocusChanged(focusMinutes - 5),
              onIncrease:
                  focusMinutes >= PomodoroConfig.maxFocusMinutes
                      ? null
                      : () => onFocusChanged(focusMinutes + 5),
            ),
            _StepperRow(
              label: 'Short break',
              valueLabel: '$shortBreakMinutes min',
              onDecrease:
                  shortBreakMinutes <= PomodoroConfig.minBreakMinutes
                      ? null
                      : () => onShortBreakChanged(shortBreakMinutes - 1),
              onIncrease:
                  shortBreakMinutes >= PomodoroConfig.maxBreakMinutes
                      ? null
                      : () => onShortBreakChanged(shortBreakMinutes + 1),
            ),
            _StepperRow(
              label: 'Long break',
              valueLabel: '$longBreakMinutes min',
              onDecrease:
                  longBreakMinutes <= PomodoroConfig.minBreakMinutes
                      ? null
                      : () => onLongBreakChanged(longBreakMinutes - 1),
              onIncrease:
                  longBreakMinutes >= PomodoroConfig.maxBreakMinutes
                      ? null
                      : () => onLongBreakChanged(longBreakMinutes + 1),
            ),
            _StepperRow(
              label: 'Focus blocks before a long break',
              valueLabel: '$cyclesBeforeLongBreak',
              onDecrease:
                  cyclesBeforeLongBreak <=
                          PomodoroConfig.minCyclesBeforeLongBreak
                      ? null
                      : () => onCyclesChanged(cyclesBeforeLongBreak - 1),
              onIncrease:
                  cyclesBeforeLongBreak >=
                          PomodoroConfig.maxCyclesBeforeLongBreak
                      ? null
                      : () => onCyclesChanged(cyclesBeforeLongBreak + 1),
            ),
            const SizedBox(height: 6),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: onStart,
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('Start with this rhythm'),
              ),
            ),
          ],
        ],
      ),
    ),
  );
}

class _StepperRow extends StatelessWidget {
  const _StepperRow({
    required this.label,
    required this.valueLabel,
    required this.onDecrease,
    required this.onIncrease,
  });

  final String label;
  final String valueLabel;
  final VoidCallback? onDecrease;
  final VoidCallback? onIncrease;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontSize: 14, color: AppPalette.ink),
          ),
        ),
        IconButton(
          onPressed: onDecrease,
          icon: const Icon(Icons.remove_circle_outline_rounded),
          tooltip: 'Decrease',
        ),
        SizedBox(
          width: 62,
          child: Text(
            valueLabel,
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        IconButton(
          onPressed: onIncrease,
          icon: const Icon(Icons.add_circle_outline_rounded),
          tooltip: 'Increase',
        ),
      ],
    ),
  );
}

class _SubjectSelector extends StatelessWidget {
  const _SubjectSelector({
    required this.subjects,
    required this.selected,
    required this.onChanged,
  });

  final List<SubjectInfo> subjects;
  final Set<String> selected;
  final void Function(String id, bool isSelected) onChanged;

  @override
  Widget build(BuildContext context) {
    if (subjects.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Subjects',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
        ),
        const SizedBox(height: 4),
        const Text(
          'Pick one or more subjects, or leave blank to mix them all.',
          style: TextStyle(fontSize: 12, color: AppPalette.mutedInk),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final subject in subjects)
              FilterChip(
                label: Text(subject.name),
                selected: selected.contains(subject.id),
                onSelected: (value) => onChanged(subject.id, value),
              ),
          ],
        ),
      ],
    );
  }
}

class _PresetPill extends StatelessWidget {
  const _PresetPill({
    required this.icon,
    required this.text,
    required this.background,
    required this.foreground,
  });

  final IconData icon;
  final String text;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(30),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: foreground),
        const SizedBox(width: 5),
        Text(
          text,
          style: TextStyle(
            color: foreground,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}
