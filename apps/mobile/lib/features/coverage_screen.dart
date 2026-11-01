import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../data/study_repository.dart';
import '../data/syllabus.dart';
import 'practice_session_screen.dart';

/// Shows how much of the JAMB syllabus the local question pack covers
/// and how much of it the student has practised.
class CoverageScreen extends StatefulWidget {
  const CoverageScreen({
    super.key,
    required this.repository,
    this.canStartSession = true,
  });

  final StudyRepository repository;
  final bool canStartSession;

  @override
  State<CoverageScreen> createState() => _CoverageScreenState();
}

class _CoverageScreenState extends State<CoverageScreen> {
  late Future<List<TopicCoverage>> _coverage;
  bool _starting = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _coverage = rootBundle.loadString('assets/syllabus.json').then(
          (source) => widget.repository.syllabusCoverage(
            parseSyllabus(source).subjects,
          ),
        );
  }

  Future<void> _practiseUntouched(List<TopicCoverage> topics) async {
    setState(() => _starting = true);
    try {
      final session = await widget.repository.startSession(
        topics: {for (final entry in topics) entry.topic},
      );
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PracticeSessionScreen(
            repository: widget.repository,
            sessionId: session.id,
          ),
        ),
      );
      if (mounted) setState(_load);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open practice: $error')),
      );
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Syllabus coverage')),
        body: SafeArea(
          child: FutureBuilder<List<TopicCoverage>>(
            future: _coverage,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(
                  child: Text(
                    'Could not load the syllabus. ${snapshot.error}',
                    textAlign: TextAlign.center,
                  ),
                );
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final coverage = snapshot.data!;
              if (coverage.isEmpty) {
                return const Center(
                  child: Text('No syllabus topics are available yet.'),
                );
              }
              final bySubject = <String, List<TopicCoverage>>{};
              for (final entry in coverage) {
                bySubject.putIfAbsent(entry.subjectName, () => []).add(entry);
              }
              final untouched = untouchedTopics(coverage);
              return RefreshIndicator(
                onRefresh: () async => setState(_load),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                  children: [
                    const Text(
                      'Every JAMB topic for your four subjects, and how '
                      'much of it you have practised.',
                      style: TextStyle(color: Color(0xFF62717B), fontSize: 13),
                    ),
                    if (!widget.canStartSession) ...[
                      const SizedBox(height: 8),
                      const Text(
                        'Resume or finish your current session before starting more practice.',
                        style:
                            TextStyle(fontSize: 12, color: Color(0xFF62717B)),
                      ),
                    ],
                    const SizedBox(height: 12),
                    if (untouched.isNotEmpty) ...[
                      _UntouchedCard(
                        topics: untouched,
                        busy: _starting,
                        onTap: _starting || !widget.canStartSession
                            ? null
                            : () => _practiseUntouched(untouched),
                      ),
                      const SizedBox(height: 12),
                    ],
                    for (final entry in bySubject.entries) ...[
                      _SubjectCard(subjectName: entry.key, topics: entry.value),
                      const SizedBox(height: 12),
                    ],
                  ],
                ),
              );
            },
          ),
        ),
      );
}

class _UntouchedCard extends StatelessWidget {
  const _UntouchedCard({
    required this.topics,
    required this.busy,
    required this.onTap,
  });

  final List<TopicCoverage> topics;
  final bool busy;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final questionCount =
        topics.fold<int>(0, (total, entry) => total + entry.available);
    final subjectNames = [
      for (final name in {for (final entry in topics) entry.subjectName}) name,
    ];
    return Card(
      color: const Color(0xFFE2F4EF),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              const CircleAvatar(
                backgroundColor: Colors.white,
                child: Icon(
                  Icons.auto_awesome_outlined,
                  color: Color(0xFF0A8F72),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Never practised',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${topics.length} topics · $questionCount questions '
                      'across ${subjectNames.join(", ")}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF5A7268),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              if (busy)
                const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                const Icon(Icons.chevron_right_rounded),
            ],
          ),
        ),
      ),
    );
  }
}

class _SubjectCard extends StatelessWidget {
  const _SubjectCard({required this.subjectName, required this.topics});

  final String subjectName;
  final List<TopicCoverage> topics;

  @override
  Widget build(BuildContext context) {
    final covered = topics.where((topic) => topic.hasQuestions).length;
    final practised = topics.where((topic) => topic.isAttempted).length;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    subjectName,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                ),
                Text(
                  '$covered of ${topics.length} topics in your pack',
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF62717B),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '$practised practised',
              style: const TextStyle(fontSize: 11, color: Color(0xFF71808A)),
            ),
            const SizedBox(height: 10),
            for (final topic in topics) ...[
              _TopicRow(topic: topic),
              if (topic != topics.last) const SizedBox(height: 11),
            ],
          ],
        ),
      ),
    );
  }
}

class _TopicRow extends StatelessWidget {
  const _TopicRow({required this.topic});

  final TopicCoverage topic;

  @override
  Widget build(BuildContext context) {
    final barColor = !topic.hasQuestions
        ? const Color(0xFFD9E1DE)
        : topic.isAttempted
            ? const Color(0xFF0A8F72)
            : const Color(0xFFE0A93B);
    final status = !topic.hasQuestions
        ? 'No questions yet'
        : topic.isAttempted
            ? '${topic.attempted}/${topic.available} practised · '
                '${topic.correct}/${topic.attempted} correct '
                '(${topic.accuracy.round()}%)'
            : '${topic.available} question${topic.available == 1 ? '' : 's'} '
                'available';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                topic.topic,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ),
            Text(
              status,
              style: const TextStyle(fontSize: 11, color: Color(0xFF71808A)),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value:
                topic.hasQuestions ? topic.practisedRatio.clamp(0.0, 1.0) : 0,
            minHeight: 6,
            backgroundColor: const Color(0xFFE3E9E7),
            valueColor: AlwaysStoppedAnimation<Color>(barColor),
          ),
        ),
      ],
    );
  }
}
