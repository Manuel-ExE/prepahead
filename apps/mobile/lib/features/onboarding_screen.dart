import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_palette.dart';
import '../models/onboarding.dart';
import '../models/study_models.dart';
import '../widgets/institution_picker_sheet.dart';

/// First-launch questions:
/// 1. Department
/// 2. University / Polytechnic
/// 3. Target JAMB score
/// 4. What do you want to study (course)
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.onComplete, this.initial});

  final Future<void> Function(OnboardingPreferences preferences) onComplete;
  final OnboardingPreferences? initial;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const _totalSteps = 4;

  int _step = 0;
  OnboardingDepartment? _department;
  String? _institution;
  final _scoreController = TextEditingController();
  String? _course;
  bool _saving = false;

  List<OnboardingCourse> get _courses => _department?.courses ?? const [];

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _scoreController.text = "280";
    if (initial == null) return;
    _department = departmentByName(initial.department);
    _institution = initial.institution;
    _course = initial.course.isEmpty ? null : initial.course;
    if (initial.targetScore != null) {
      _scoreController.text = '${initial.targetScore}';
    }
  }

  @override
  void dispose() {
    _scoreController.dispose();
    super.dispose();
  }

  int? get _parsedScore {
    final raw = _scoreController.text.trim();
    if (raw.isEmpty) return null;
    return int.tryParse(raw);
  }

  bool get _canContinue {
    switch (_step) {
      case 0:
        return _department != null;
      case 1:
        return _institution != null && _institution!.trim().isNotEmpty;
      case 2:
        final score = _parsedScore;
        return score != null && score >= 0 && score <= 400;
      case 3:
        return _course != null;
      default:
        return false;
    }
  }

  Future<void> _pickInstitution() async {
    final picked = await InstitutionPickerSheet.show(
      context,
      selectedName: _institution,
    );
    if (picked != null) {
      setState(() => _institution = picked.name);
    }
  }

  Future<void> _finish() async {
    if (_department == null || _course == null) return;
    final score = _parsedScore;
    if (score == null) return;
    setState(() => _saving = true);
    try {
      final subjects = recommendedSubjectsForCourse(_course!);
      await widget.onComplete(
        OnboardingPreferences(
          department: _department!.name,
          course: _course!,
          subjectIds: subjects,
          examYear: DateTime.now().year + 1,
          institution: _institution,
          targetScore: score,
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
        return _departmentStep();
      case 1:
        return _institutionStep();
      case 2:
        return _scoreStep();
      default:
        return _courseStep();
    }
  }

  Widget _departmentStep() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'Which department do you belong to',
        style: Theme.of(context).textTheme.headlineMedium,
      ),
      const SizedBox(height: 8),
      const Text(
        'Pick the department that matches your intended course of study.',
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
              onTap:
                  () => setState(() {
                    _department = department;
                    _course = null;
                  }),
            );
          },
        ),
      ),
    ],
  );

  Widget _institutionStep() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'Which university or Polytechnic are you planning on going to',
        style: Theme.of(context).textTheme.headlineMedium,
      ),
      const SizedBox(height: 8),
      const Text(
        'Search Nigerian universities and polytechnics. You can change this later.',
        style: TextStyle(color: AppPalette.mutedInk),
      ),
      const SizedBox(height: 18),
      InkWell(
        onTap: _pickInstitution,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
          child: Row(
            children: [
              const Icon(Icons.school_rounded, color: AppPalette.spruce),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _institution ?? 'Select school of choice',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: _institution == null
                            ? AppPalette.mutedInk
                            : AppPalette.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Tap to search universities and polytechnics',
                      style: TextStyle(
                        color: AppPalette.mutedInk,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.search_rounded),
            ],
          ),
        ),
      ),
    ],
  );

  Widget _scoreStep() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'How many marks do you want to score in JAMB',
        style: Theme.of(context).textTheme.headlineMedium,
      ),
      const SizedBox(height: 8),
      const Text(
        'Set a personal target between 0 and 400. This is a planning goal, not a prediction.',
        style: TextStyle(color: AppPalette.mutedInk),
      ),
      const SizedBox(height: 18),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
        decoration: BoxDecoration(
          color: AppPalette.spruce.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppPalette.spruce.withValues(alpha: 0.2)),
        ),
        child: Column(
          children: [
            Text(
              '${_parsedScore ?? 280}',
              style: const TextStyle(
                fontSize: 44,
                fontWeight: FontWeight.bold,
                color: AppPalette.spruce,
              ),
            ),
            const Text(
              'Target UTME score (0–400)',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppPalette.ink,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      Slider(
        value: ((_parsedScore ?? 280).clamp(100, 400)).toDouble(),
        min: 100,
        max: 400,
        divisions: 60,
        label: '${_parsedScore ?? 280}',
        activeColor: AppPalette.spruce,
        onChanged: (val) {
          setState(() {
            _scoreController.text = val.round().toString();
          });
        },
      ),
      TextField(
        controller: _scoreController,
        keyboardType: TextInputType.number,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(3),
        ],
        decoration: const InputDecoration(
          prefixIcon: Icon(Icons.bolt_rounded),
          labelText: 'Or type custom target score',
          hintText: 'e.g. 280',
          helperText: 'JAMB UTME score range: 0–400',
        ),
        onChanged: (_) => setState(() {}),
      ),
    ],
  );

  Widget _courseStep() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'What do you want to study',
        style: Theme.of(context).textTheme.headlineMedium,
      ),
      const SizedBox(height: 8),
      Text(
        _department == null
            ? 'Choose a department first.'
            : 'Courses in ${_department!.name}. We will recommend JAMB subjects from this choice.',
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
              subtitle:
                  'Subjects: ${course.subjectIds.map(displaySubjectName).join(', ')}',
              selected: _course == course.name,
              onTap: () => setState(() => _course = course.name),
            );
          },
        ),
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
