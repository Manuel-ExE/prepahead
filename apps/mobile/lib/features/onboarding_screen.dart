
import 'package:flutter/material.dart';

import '../app_palette.dart';
import '../data/jamb_catalog.dart';
import '../models/student_preferences.dart';
import '../widgets/playful_ui.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, this.initial, this.onDone});

  final OnboardingPreferences? initial;
  final ValueChanged<OnboardingPreferences>? onDone;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const int _stepCount = 4;

  int _step = 0;
  String? _departmentId;
  String? _courseId;
  int _examYear = DateTime.now().year + 1;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    if (initial != null) {
      _departmentId = initial.departmentId;
      _courseId = initial.courseId;
      _examYear = initial.examYear;
    }
  }

  List<JambCourse> get _courses => _departmentId == null
      ? const []
      : coursesInDepartment(_departmentId!);

  JambCourse? get _course => _courseId == null ? null : courseById(_courseId!);

  List<String> get _subjects => _course?.jambSubjects ?? const [];

  double get _progress => (_step + 1) / _stepCount;

  bool get _canContinue {
    switch (_step) {
      case 0:
        return _departmentId != null;
      case 1:
        return _courseId != null;
      default:
        return true;
    }
  }

  void _next() {
    if (_step < _stepCount - 1) setState(() => _step += 1);
  }

  void _finish() {
    final course = _course;
    if (_departmentId == null || course == null) return;
    widget.onDone?.call(
      OnboardingPreferences(
        departmentId: _departmentId!,
        courseId: course.id,
        subjects: List.unmodifiable(_subjects),
        examYear: _examYear,
      ),
    );
  }

  String get _title {
    switch (_step) {
      case 0:
        return "Welcome! Let's personalise your learning.";
      case 1:
        return 'Select your intended course';
      case 2:
        return 'Your JAMB subjects';
      default:
        return 'When is your exam?';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: PlayfulBackground(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'STEP ${_step + 1} OF $_stepCount',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.4,
                        color: AppPalette.mutedInk,
                      ),
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: _progress,
                        minHeight: 6,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      _title,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                  ],
                ),
              ),
              Expanded(child: _body),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                child: Row(
                  children: [
                    if (_step > 0) ...[
                      OutlinedButton(
                        onPressed: () => setState(() => _step -= 1),
                        child: const Text('Back'),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: FilledButton(
                        onPressed:
                            _step == _stepCount - 1
                                ? _finish
                                : _canContinue
                                ? _next
                                : null,
                        child: Text(
                          _step == _stepCount - 1
                              ? 'Finish setup'
                              : 'Continue',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget get _body {
    switch (_step) {
      case 0:
        return _optionList(
          items: jambDepartments,
          label: (department) => department.name,
          detail: (department) => department.description,
          selectedId: _departmentId,
          onSelect: (id) => setState(() {
            _departmentId = id;
            _courseId = null;
          }),
        );
      case 1:
        return _optionList(
          items: _courses,
          label: (course) => course.name,
          detail: (_) => 'Four JAMB subjects recommended',
          selectedId: _courseId,
          onSelect: (id) => setState(() => _courseId = id),
        );
      case 2:
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
          children: [
            const Text(
              'Subjects are recommended based on your intended course and '
              'the applicable JAMB requirements.',
              style: TextStyle(color: AppPalette.mutedInk),
            ),
            const SizedBox(height: 14),
            for (final subject in _subjects)
              GlassPanel(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        subject,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    Chip(
                      label: Text(
                        subject == compulsoryJambSubject
                            ? 'Compulsory'
                            : 'Recommended',
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 10),
            Text(
              'Illustrative recommendation for '
              '${_course?.name ?? "this course"}, '
              'not a universal subject combination. You can change this later '
              'in Settings.',
              style: const TextStyle(color: AppPalette.mutedInk, fontSize: 12),
            ),
          ],
        );
      default:
        final nowYear = DateTime.now().year;
        final years = [
          for (var year = nowYear + 1; year <= nowYear + 3; year++) year,
        ];
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
          children: [
            GlassPanel(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _course?.name ?? 'Your course',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _subjects.join(', '),
                    style: const TextStyle(color: AppPalette.mutedInk),
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<int>(
                    initialValue: _examYear,
                    decoration: const InputDecoration(labelText: 'Exam year'),
                    items: [
                      for (final year in years)
                        DropdownMenuItem(value: year, child: Text('$year')),
                    ],
                    onChanged: (value) {
                      if (value != null) setState(() => _examYear = value);
                    },
                  ),
                ],
              ),
            ),
          ],
        );
    }
  }

  Widget _optionList<T>({
    required List<T> items,
    required String Function(T item) label,
    required String Function(T item) detail,
    required String? selectedId,
    required void Function(String id) onSelect,
  }) {
    String idOf(T item) =>
        item is JambDepartment ? item.id : (item as JambCourse).id;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
      children: [
        for (final item in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: BorderSide(
                  color: idOf(item) == selectedId
                      ? AppPalette.spruce
                      : AppPalette.controlBorder,
                  width: idOf(item) == selectedId ? 2 : 1,
                ),
              ),
              tileColor: AppPalette.surface,
              onTap: () => onSelect(idOf(item)),
              leading: Icon(
                idOf(item) == selectedId
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_unchecked_rounded,
                color: idOf(item) == selectedId
                    ? AppPalette.spruce
                    : AppPalette.mutedInk,
              ),
              title: Text(
                label(item),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                detail(item),
                style: const TextStyle(color: AppPalette.mutedInk),
              ),
            ),
          ),
      ],
    );
  }
}
