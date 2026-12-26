import 'package:flutter/material.dart';

import '../data/study_repository.dart';
import '../models/study_models.dart';
import 'mock_exam_screen.dart';

/// Configures a full JAMB UTME sitting: the compulsory Use of English paper
/// (60 questions) plus exactly three optional subjects (40 questions each),
/// for 180 questions in 120 minutes.
class FullUtmeSetupScreen extends StatefulWidget {
  const FullUtmeSetupScreen({super.key, required this.repository});

  final StudyRepository repository;

  @override
  State<FullUtmeSetupScreen> createState() => _FullUtmeSetupScreenState();
}

class _FullUtmeSetupScreenState extends State<FullUtmeSetupScreen> {
  late final Future<List<SubjectInfo>> _subjects;
  final Set<String> _selected = <String>{};
  bool _starting = false;

  @override
  void initState() {
    super.initState();
    _subjects = widget.repository.availableSubjects();
  }

  void _toggle(String subjectId) {
    setState(() {
      if (_selected.contains(subjectId)) {
        _selected.remove(subjectId);
      } else if (_selected.length < jambUtmeOptionalSubjectCount) {
        _selected.add(subjectId);
      }
    });
  }

  /// Returns the optional subjects in a stable order so the exam sections are
  /// grouped predictably: Use of English first, then alphabetical subjects.
  List<String> get _orderedSelection => _selected.toList()..sort();

  Future<void> _start() async {
    setState(() => _starting = true);
    try {
      final latestSubjects = await widget.repository.availableSubjects();
      final byId = {for (final subject in latestSubjects) subject.id: subject};
      final englishCount = byId[jambUtmeEnglishSubjectId]?.questionCount ?? 0;
      if (englishCount < jambUtmeEnglishQuestions) {
        throw StateError(
          'Use of English needs at least $jambUtmeEnglishQuestions questions '
          'but only $englishCount are available.',
        );
      }
      for (final subjectId in _orderedSelection) {
        final count = byId[subjectId]?.questionCount ?? 0;
        if (count < jambUtmeOptionalSubjectQuestions) {
          throw StateError(
            '${displaySubjectName(subjectId)} needs at least '
            '$jambUtmeOptionalSubjectQuestions questions but only $count are '
            'available.',
          );
        }
      }
      final session = await widget.repository.startSession(
        subjectQuotas: jambUtmeQuotas(_orderedSelection),
        mode: SessionMode.timedMock,
        timeLimit: jambUtmeDuration,
      );
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder:
              (_) => MockExamScreen(
                repository: widget.repository,
                sessionId: session.id,
                durationSeconds: jambUtmeDuration.inSeconds,
              ),
        ),
      );
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not start the UTME: $error')),
      );
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Full UTME simulator')),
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
          final availableSubjects = snapshot.data!;
          final byId = {
            for (final subject in availableSubjects) subject.id: subject,
          };
          final englishCount =
              byId[jambUtmeEnglishSubjectId]?.questionCount ?? 0;
          final optionalSubjects =
              availableSubjects
                  .where((subject) => subject.id != jambUtmeEnglishSubjectId)
                  .toList()
                ..sort(
                  (a, b) =>
                      a.name.toLowerCase().compareTo(b.name.toLowerCase()),
                );
          final ready =
              !_starting &&
              englishCount >= jambUtmeEnglishQuestions &&
              _selected.length == jambUtmeOptionalSubjectCount &&
              _selected.every(
                (subjectId) =>
                    (byId[subjectId]?.questionCount ?? 0) >=
                    jambUtmeOptionalSubjectQuestions,
              );
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
            children: [
              Text(
                'Sit a full JAMB UTME.',
                style: Theme.of(
                  context,
                ).textTheme.headlineMedium?.copyWith(fontSize: 24),
              ),
              const SizedBox(height: 6),
              const Text(
                '180 questions in 120 minutes. Use of English (60) is '
                'compulsory; choose three more subjects (40 each).',
                style: TextStyle(color: Color(0xFF62717B), height: 1.4),
              ),
              const SizedBox(height: 20),
              _StructureRow(
                label: 'Use of English',
                detail:
                    '$englishCount/$jambUtmeEnglishQuestions eligible · '
                    'compulsory',
              ),
              if (englishCount < jambUtmeEnglishQuestions) ...[
                const SizedBox(height: 8),
                Text(
                  'Use of English has $englishCount eligible questions; at '
                  'least $jambUtmeEnglishQuestions are required. The exam '
                  'cannot start until enough questions are available.',
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFFA65A1A),
                  ),
                ),
              ],
              const SizedBox(height: 20),
              Row(
                children: [
                  const Text(
                    'Choose 3 subjects',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: Color(0xFF172A3A),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${_selected.length} of $jambUtmeOptionalSubjectCount',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                      color: Color(0xFF0A8F72),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final subject in optionalSubjects)
                    FilterChip(
                      label: Text(
                        '${subject.name} '
                        '(${subject.questionCount}/'
                        '$jambUtmeOptionalSubjectQuestions eligible)',
                      ),
                      selected: _selected.contains(subject.id),
                      onSelected:
                          _starting ||
                                  subject.questionCount <
                                      jambUtmeOptionalSubjectQuestions
                              ? null
                              : (_) => _toggle(subject.id),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                'Subjects below 40 eligible questions are unavailable for '
                'selection. At least three optional subjects and 60 eligible '
                'Use of English questions are required; quarantined questions '
                'are excluded.',
                style: TextStyle(fontSize: 12, color: Color(0xFF62717B)),
              ),
              const SizedBox(height: 28),
              FilledButton.icon(
                onPressed: ready ? _start : null,
                icon: const Icon(Icons.timer_outlined),
                label: const Text('Start full UTME'),
              ),
              if (!ready && !_starting) ...[
                const SizedBox(height: 10),
                const Text(
                  'A full UTME requires 60 eligible English questions and 40 '
                  'eligible questions in each of three selected subjects.',
                  style: TextStyle(fontSize: 12, color: Color(0xFF62717B)),
                ),
              ],
            ],
          );
        },
      ),
    ),
  );
}

class _StructureRow extends StatelessWidget {
  const _StructureRow({required this.label, required this.detail});

  final String label;
  final String detail;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    decoration: BoxDecoration(
      color: const Color(0xFFE2F4EF),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      children: [
        const Icon(Icons.menu_book_outlined, color: Color(0xFF08745D)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF172A3A),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                detail,
                style: const TextStyle(fontSize: 12, color: Color(0xFF62717B)),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
