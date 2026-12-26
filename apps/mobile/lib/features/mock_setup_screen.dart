import 'package:flutter/material.dart';

import '../data/study_repository.dart';
import '../models/study_models.dart';
import 'full_utme_setup_screen.dart';
import 'mock_exam_screen.dart';

class MockSetupScreen extends StatefulWidget {
  const MockSetupScreen({super.key, required this.repository});

  final StudyRepository repository;

  @override
  State<MockSetupScreen> createState() => _MockSetupScreenState();
}

class _MockSetupScreenState extends State<MockSetupScreen> {
  late final Future<List<SubjectInfo>> _subjects;
  String? _subjectId;
  int _questionCount = 10;
  int _durationMinutes = 20;
  bool _starting = false;

  @override
  void initState() {
    super.initState();
    _subjects = widget.repository.availableSubjects();
  }

  Future<void> _start() async {
    setState(() => _starting = true);
    try {
      final latestSubjects = await widget.repository.availableSubjects();
      final available = _eligibleCount(latestSubjects, _subjectId);
      if (available < _questionCount) {
        throw StateError(
          'This selection needs $_questionCount eligible questions, but only '
          '$available are available after content-safety and academic review.',
        );
      }
      final session = await widget.repository.startSession(
        questionLimit: _questionCount,
        subjectId: _subjectId,
        // A timed mock must be persisted as one: the mode and its deadline are
        // written with the session so the countdown survives an app restart and
        // answers are rejected once the deadline passes.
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
                durationSeconds: _durationMinutes * 60,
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

  Future<void> _openFullUtme() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => FullUtmeSetupScreen(repository: widget.repository),
      ),
    );
    if (mounted) Navigator.of(context).pop();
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
          final available = _eligibleCount(subjects, _subjectId);
          final enoughQuestions = available >= _questionCount;
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
            children: [
              _FullUtmeCard(onTap: _starting ? null : _openFullUtme),
              const SizedBox(height: 22),
              Text(
                'Practise under exam conditions.',
                style: Theme.of(
                  context,
                ).textTheme.headlineMedium?.copyWith(fontSize: 24),
              ),
              const SizedBox(height: 6),
              const Text(
                'A countdown timer, a question navigator, and your score at the end — like the real CBT.',
                style: TextStyle(color: Color(0xFF62717B), height: 1.4),
              ),
              const SizedBox(height: 22),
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
                onChanged:
                    _starting
                        ? null
                        : (value) => setState(() => _subjectId = value),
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
                    _starting
                        ? null
                        : (selection) =>
                            setState(() => _questionCount = selection.first),
              ),
              const SizedBox(height: 8),
              Text(
                '$available eligible questions are available for this '
                'selection; $_questionCount are required.',
                style: TextStyle(
                  color:
                      enoughQuestions
                          ? const Color(0xFF62717B)
                          : const Color(0xFFA65A1A),
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 18),
              const _SectionLabel('Time limit'),
              const SizedBox(height: 8),
              SegmentedButton<int>(
                segments: [
                  for (final minutes in const [10, 20, 30])
                    ButtonSegment(value: minutes, label: Text('$minutes min')),
                ],
                selected: {_durationMinutes},
                onSelectionChanged:
                    (selection) =>
                        setState(() => _durationMinutes = selection.first),
              ),
              const SizedBox(height: 28),
              FilledButton.icon(
                onPressed: _starting || !enoughQuestions ? null : _start,
                icon: const Icon(Icons.timer_outlined),
                label: const Text('Start exam'),
              ),
            ],
          );
        },
      ),
    ),
  );
}

int _eligibleCount(List<SubjectInfo> subjects, String? subjectId) => subjects
    .where((subject) => subjectId == null || subject.id == subjectId)
    .fold(0, (total, subject) => total + subject.questionCount);

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(
      fontWeight: FontWeight.w700,
      fontSize: 13,
      color: Color(0xFF172A3A),
    ),
  );
}

class _FullUtmeCard extends StatelessWidget {
  const _FullUtmeCard({required this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Card(
    color: const Color(0xFF0A8F72),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: const Padding(
        padding: EdgeInsets.symmetric(horizontal: 18, vertical: 17),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Full JAMB UTME simulator',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  SizedBox(height: 5),
                  Text(
                    '180 questions: Use of English + 3 subjects · 120 minutes',
                    style: TextStyle(color: Colors.white, fontSize: 13),
                  ),
                ],
              ),
            ),
            SizedBox(width: 12),
            Icon(Icons.arrow_forward_rounded, color: Colors.white),
          ],
        ),
      ),
    ),
  );
}

final _fieldDecoration = InputDecoration(
  filled: true,
  fillColor: Colors.white,
  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
  border: OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: const BorderSide(color: Color(0xFFE3E9E7)),
  ),
  enabledBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: const BorderSide(color: Color(0xFFE3E9E7)),
  ),
);
