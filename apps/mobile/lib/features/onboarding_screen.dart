import 'package:flutter/material.dart';

import '../app_palette.dart';
import '../models/onboarding.dart';
import '../models/study_models.dart';

/// Mandatory first-run flow: pick a department, an intended course, confirm
/// the recommended JAMB subjects, then save the preferences.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({
    super.key,
    required this.onComplete,
    this.initial,
  });

  final Future<void> Function(OnboardingPreferences preferences) onComplete;

  /// When non-null, the form is prefilled (used from Settings to edit).
  final OnboardingPreferences? initial;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const _totalSteps = 4;

  int _step = 0;
  OnboardingDepartment? _department;
  String? _course;
  Set<String> _subjects = {'use-of-english'};
  int _examYear = DateTime.now().year + 1;
  bool _saving = false;

  List<OnboardingCourse> get _courses => _department?.courses ?? const [];

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    if (initial == null) return;
    _department = departmentByName(initial.department);
    _course = initial.course.isEmpty ? null : initial.course;
    _subjects = {
      'use-of-english',
      ...initial.subjectIds,
    };
    if (initial.examYear > 0) _examYear = initial.examYear;
  }

  void _selectDepartment(OnboardingDepartment department) {
    setState(() {
      _department = department;
      _course = null;
      _subjects = {'use-of-english'};
      _step = 1;
    });
  }

  void _selectCourse(OnboardingCourse course) {
    setState(() {
      _course = course.name;
      _subjects = {...course.subjectIds};
      _step = 2;
    });
  }

  void _toggleSubject(String subjectId) {
    if (subjectId == compulsoryJambSubjectId) return;
    setState(() {
      if (_subjects.contains(subjectId)) {
        // Keep at least English + one other subject.
        if (_subjects.length <= 2) return;
        _subjects.remove(subjectId);
      } else {
        _subjects.add(subjectId);
      }
    });
  }

  bool get _canContinue {
    switch (_step) {
      case 0:
        return _department != null;
      case 1:
        return _course != null;
      case 2:
        return _subjects.length >= 2 &&
            _subjects.contains(compulsoryJambSubjectId);
      default:
        return true;
    }
  }

  Future<void> _finish() async {
    if (_department == null || _course == null) return;
    setState(() => _saving = true);
    try {
      final sorted = _subjects.toList()..sort();
      await widget.onComplete(
        OnboardingPreferences(
          department: _department!.name,
          course: _course!,
          subjectIds: sorted,
          examYear: _examYear,
        ),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save your choices: $error')),
        );
      }
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'STEP ${_step + 1} OF $_totalSteps',
              style: const TextStyle(
                color: AppPalette.mutedInk,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 6),
            LinearProgressIndicator(
              value: (_step + 1) / _totalSteps,
              minHeight: 5,
              backgroundColor: AppPalette.blueTint,
            ),
            const SizedBox(height: 22),
            Expanded(child: _buildStep(context)),
            const SizedBox(height: 16),
            Row(
              children: [
                if (_step > 0)
                  Expanded(
                    child: OutlinedButton(
                      onPressed:
                          _saving ? null : () => setState(() => _step -= 1),
                      child: const Text('Back'),
                    ),
                  ),
                if (_step > 0) const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed:
                        !_canContinue || _saving
                            ? null
                            : _step == _totalSteps - 1
                            ? _finish
                            : () => setState(() => _step += 1),
                    child: Text(
                      _saving
                          ? 'Saving…'
                          : _step == _totalSteps - 1
                          ? 'Start learning'
                          : 'Continue',
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );

  Widget _buildStep(BuildContext context) {
    switch (_step) {
      case 0:
        return _buildDepartmentStep();
      case 1:
        return _buildCourseStep();
      case 2:
        return _buildSubjectStep();
      default:
        return _buildSummaryStep();
    }
  }

  Widget _buildDepartmentStep() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        "Welcome! Let's personalise your learning.",
        style: Theme.of(context).textTheme.headlineMedium,
      ),
      const SizedBox(height: 8),
      const Text(
        'First, select the department that matches your intended course of '
        'study.',
        style: TextStyle(color: AppPalette.mutedInk),
      ),
      const SizedBox(height: 18),
      Expanded(
        child: ListView.separated(
          itemCount: onboardingDepartments.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final department = onboardingDepartments[index];
            final selected = _department?.id == department.id;
            return _OptionTile(
              title: department.name,
              subtitle: department.description,
              selected: selected,
              onTap: () => _selectDepartment(department),
            );
          },
        ),
      ),
    ],
  );

  Widget _buildCourseStep() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'Choose your intended course',
        style: Theme.of(context).textTheme.headlineMedium,
      ),
      const SizedBox(height: 8),
      Text(
        _department?.name ?? '',
        style: const TextStyle(color: AppPalette.mutedInk),
      ),
      const SizedBox(height: 18),
      Expanded(
        child: ListView.separated(
          itemCount: _courses.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final course = _courses[index];
            return _OptionTile(
              title: course.name,
              selected: _course == course.name,
              onTap: () => _selectCourse(course),
            );
          },
        ),
      ),
    ],
  );

  Widget _buildSubjectStep() {
    final recommended = recommendedSubjectsForCourse(_course ?? '');
    final ordered = <String>[
      compulsoryJambSubjectId,
      ...recommended.where((id) => id != compulsoryJambSubjectId),
      ..._subjects.where(
        (id) => id != compulsoryJambSubjectId && !recommended.contains(id),
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Your JAMB subjects',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 8),
        const Text(
          'Recommended for your intended course. Use of English is compulsory. '
          'You can adjust the optional subjects.',
          style: TextStyle(color: AppPalette.mutedInk),
        ),
        const SizedBox(height: 18),
        Expanded(
          child: ListView(
            children: [
              for (final subjectId in ordered)
                CheckboxListTile(
                  value: _subjects.contains(subjectId),
                  onChanged:
                      subjectId == compulsoryJambSubjectId
                          ? null
                          : (_) => _toggleSubject(subjectId),
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text(displaySubjectName(subjectId)),
                  subtitle: Text(
                    subjectId == compulsoryJambSubjectId
                        ? 'Compulsory for all UTME candidates'
                        : recommended.contains(subjectId)
                        ? 'Recommended for ${_course ?? 'this course'}'
                        : 'Selected',
                  ),
                ),
              const SizedBox(height: 12),
              const Text(
                'Illustrative recommendation based on your intended course, not '
                'a universal subject combination. Practice content is currently '
                'bundled for Use of English, Mathematics, Physics and Chemistry; '
                'other subjects unlock as packs are added.',
                style: TextStyle(color: AppPalette.mutedInk, fontSize: 12),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSummaryStep() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'Review your setup',
        style: Theme.of(context).textTheme.headlineMedium,
      ),
      const SizedBox(height: 18),
      _SummaryRow(label: 'Department', value: _department?.name ?? ''),
      _SummaryRow(label: 'Intended course', value: _course ?? ''),
      _SummaryRow(
        label: 'JAMB subjects',
        value: (_subjects.map(displaySubjectName).toList()..sort()),
      ),
      const SizedBox(height: 14),
      const Text(
        'Exam year',
        style: TextStyle(color: AppPalette.mutedInk, fontSize: 13),
      ),
      const SizedBox(height: 6),
      Wrap(
        spacing: 10,
        children: [
          for (final year in [DateTime.now().year + 1, DateTime.now().year + 2])
            ChoiceChip(
              label: Text('$year'),
              selected: _examYear == year,
              onSelected: (_) => setState(() => _examYear = year),
            ),
        ],
      ),
    ],
  );
}

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    required this.title,
    this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String? subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(18),
    child: Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: selected ? AppPalette.blueTint : AppPalette.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: selected ? AppPalette.spruce : AppPalette.controlBorder,
          width: selected ? 1.6 : 1,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppPalette.ink,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    subtitle!,
                    style: const TextStyle(
                      color: AppPalette.mutedInk,
                      fontSize: 12,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Icon(
            selected ? Icons.check_circle : Icons.chevron_right_rounded,
            color: selected ? AppPalette.spruce : AppPalette.mutedInk,
          ),
        ],
      ),
    ),
  );
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.label, required this.value});

  final String label;
  final dynamic value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: AppPalette.mutedInk, fontSize: 13),
        ),
        const SizedBox(height: 3),
        Text(
          value is List ? (value as List).join(', ') : '$value',
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            color: AppPalette.ink,
          ),
        ),
      ],
    ),
  );
}
