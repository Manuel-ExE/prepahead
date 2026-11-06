import 'package:flutter/material.dart';

import '../app_palette.dart';
import '../data/study_repository.dart';
import '../models/study_models.dart';
import 'mock_exam_screen.dart';

class MockSetupScreen extends StatefulWidget {
  const MockSetupScreen({super.key, required this.repository});

  final StudyRepository repository;

  @override
  State<MockSetupScreen> createState() => _MockSetupScreenState();
}

class _MockSetupScreenState extends State<MockSetupScreen> {
  late final Future<List<SubjectInfo>> _subjects;
  final Set<String> _jambSubjectIds = {};
  String? _subjectId;
  int _questionCount = 10;
  int _durationMinutes = 20;
  bool _jambMode = false;
  bool _starting = false;

  static const _jambQuestionDuration = Duration(minutes: 120);
  static const _maxJambSubjects = 4;

  @override
  void initState() {
    super.initState();
    _subjects = widget.repository.availableSubjects().then((subjects) {
      // Use of English is compulsory in the real JAMB exam, so preselect it
      // whenever the downloaded pack contains it.
      for (final subject in subjects) {
        if (subject.id == 'use-of-english') {
          _jambSubjectIds.add(subject.id);
        }
      }
      return subjects;
    });
  }

  int _jambQuota(SubjectInfo subject) {
    final target = subject.id == 'use-of-english' ? 60 : 40;
    return target.clamp(1, subject.questionCount).toInt();
  }

  Future<void> _start() async {
    if (_jambMode && _jambSubjectIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select at least one subject.')),
      );
      return;
    }
    setState(() => _starting = true);
    try {
      final subjects = await _subjects;
      final session =
          _jambMode
              ? await widget.repository.startSession(
                subjectQuotas: {
                  for (final subject in subjects)
                    if (_jambSubjectIds.contains(subject.id))
                      subject.id: _jambQuota(subject),
                },
                mode: SessionMode.timedMock,
                timeLimit: _jambQuestionDuration,
              )
              : await widget.repository.startSession(
                questionLimit: _questionCount,
                subjectId: _subjectId,
                mode: SessionMode.timedMock,
                timeLimit: Duration(minutes: _durationMinutes),
              );
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder:
              (_) => MockExamScreen(
                repository: widget.repository,
                sessionId: session.id,
              ),
        ),
      );
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not start the mock exam: $error')),
      );
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  void _toggleJambSubject(SubjectInfo subject, bool selected) {
    setState(() {
      if (selected) {
        if (_jambSubjectIds.length >= _maxJambSubjects) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('The real JAMB exam has four subjects.'),
            ),
          );
          return;
        }
        _jambSubjectIds.add(subject.id);
      } else {
        _jambSubjectIds.remove(subject.id);
      }
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Timed mock exam')),
    body: SafeArea(
      child: FutureBuilder<List<SubjectInfo>>(
        future: _subjects,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Text('Could not load subjects. ${snapshot.error}'),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final subjects = snapshot.data!;
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
            children: [
              Text(
                'Practise under exam conditions.',
                style: Theme.of(
                  context,
                ).textTheme.headlineMedium?.copyWith(fontSize: 24),
              ),
              const SizedBox(height: 6),
              const Text(
                'A countdown timer, a question navigator, and your score at the end — like the real CBT.',
                style: TextStyle(color: AppPalette.mutedInk, height: 1.4),
              ),
              const SizedBox(height: 22),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('Quick mock')),
                  ButtonSegment(value: true, label: Text('Full JAMB exam')),
                ],
                selected: {_jambMode},
                onSelectionChanged:
                    (selection) => setState(() => _jambMode = selection.first),
              ),
              const SizedBox(height: 18),
              if (_jambMode) ...[
                const _SectionLabel('Subjects (up to four)'),
                const SizedBox(height: 6),
                const Text(
                  'The real JAMB exam is Use of English plus three subjects in one 2-hour sitting. Question counts adapt to your downloaded packs.',
                  style: TextStyle(color: AppPalette.mutedInk, height: 1.4),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final subject in subjects)
                      if (subject.questionCount > 0)
                        FilterChip(
                          label: Text(
                            '${subject.name} (${_jambQuota(subject)})',
                          ),
                          selected: _jambSubjectIds.contains(subject.id),
                          onSelected:
                              _starting
                                  ? null
                                  : (selected) =>
                                      _toggleJambSubject(subject, selected),
                        ),
                  ],
                ),
                const SizedBox(height: 18),
                const _SectionLabel('Time limit'),
                const SizedBox(height: 8),
                const Text(
                  '2 hours, one combined sitting',
                  style: TextStyle(color: AppPalette.ink),
                ),
              ] else ...[
                const _SectionLabel('Subject'),
                const SizedBox(height: 8),
                DropdownButtonFormField<String?>(
                  initialValue: _subjectId,
                  decoration: _fieldDecoration,
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('All subjects'),
                    ),
                    for (final subject in subjects)
                      DropdownMenuItem<String?>(
                        value: subject.id,
                        child: Text(subject.name),
                      ),
                  ],
                  onChanged: (value) => setState(() => _subjectId = value),
                ),
                const SizedBox(height: 18),
                const _SectionLabel('Number of questions'),
                const SizedBox(height: 8),
                SegmentedButton<int>(
                  segments: [
                    for (final count in const [10, 20, 30])
                      ButtonSegment(value: count, label: Text('$count')),
                  ],
                  selected: {_questionCount},
                  onSelectionChanged:
                      (selection) =>
                          setState(() => _questionCount = selection.first),
                ),
                const SizedBox(height: 18),
                const _SectionLabel('Time limit'),
                const SizedBox(height: 8),
                SegmentedButton<int>(
                  segments: [
                    for (final minutes in const [10, 20, 30])
                      ButtonSegment(
                        value: minutes,
                        label: Text('$minutes min'),
                      ),
                  ],
                  selected: {_durationMinutes},
                  onSelectionChanged:
                      (selection) =>
                          setState(() => _durationMinutes = selection.first),
                ),
              ],
              const SizedBox(height: 28),
              FilledButton.icon(
                onPressed: _starting ? null : _start,
                icon: const Icon(Icons.timer_outlined),
                label: Text(_jambMode ? 'Start full JAMB exam' : 'Start exam'),
              ),
            ],
          );
        },
      ),
    ),
  );
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(
      fontWeight: FontWeight.w700,
      fontSize: 13,
      color: AppPalette.ink,
    ),
  );
}

final _fieldDecoration = InputDecoration(
  filled: true,
  fillColor: Colors.white,
  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
  border: OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: const BorderSide(color: AppPalette.controlBorder),
  ),
  enabledBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: const BorderSide(color: AppPalette.controlBorder),
  ),
);
