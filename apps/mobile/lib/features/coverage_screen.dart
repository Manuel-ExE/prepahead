import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../data/study_repository.dart';
import '../data/syllabus.dart';
import '../models/student_progress.dart';
import 'practice_session_screen.dart';

/// Shows how much of the JAMB syllabus the local question pack covers
/// and how much of it the student has practised.
class CoverageScreen extends StatefulWidget {
  const CoverageScreen({
    super.key,
    required this.repository,
    this.canStartSession = true,
    this.refreshToken = 0,
    this.onBackToHome,
  });

  final StudyRepository repository;
  final bool canStartSession;
  final int refreshToken;
  final VoidCallback? onBackToHome;

  @override
  State<CoverageScreen> createState() => _CoverageScreenState();
}

class _CoverageScreenState extends State<CoverageScreen> {
  late Future<_CoveragePageData> _coverage;
  bool _starting = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant CoverageScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken ||
        oldWidget.canStartSession != widget.canStartSession) {
      _load();
    }
  }

  void _load() {
    _coverage =
        rootBundle.loadString('assets/syllabus.json').then((source) async {
      final coverage = await widget.repository.syllabusCoverage(
        parseSyllabus(source).subjects,
      );
      final confidence = await widget.repository.loadTopicConfidence();
      final activeSessions = await widget.repository.findActiveSessions();
      return _CoveragePageData(
        coverage: coverage,
        confidence: confidence,
        canStartSession: widget.canStartSession && activeSessions.isEmpty,
      );
    });
  }

  String _topicKey(TopicCoverage topic) =>
      '${topic.subjectId.toLowerCase()}|${topic.topic.toLowerCase()}';

  Future<void> _setConfidence(
    TopicCoverage topic,
    TopicConfidence? confidence,
  ) async {
    await widget.repository.setTopicConfidence(
      subjectId: topic.subjectId,
      topic: topic.topic,
      confidence: confidence,
    );
    if (mounted) {
      setState(() {
        _load();
      });
    }
  }

  Future<void> _practiseUntouched(List<TopicCoverage> topics) async {
    setState(() => _starting = true);
    try {
      final activeSessions = await widget.repository.findActiveSessions();
      if (activeSessions.isNotEmpty) {
        throw StateError('Resume or finish your current session first.');
      }
      final session = await widget.repository.startSession(
        topics: {for (final entry in topics) entry.topic},
      );
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PracticeSessionScreen(
            repository: widget.repository,
            sessionId: session.id,
            onBackToHome: widget.onBackToHome,
          ),
        ),
      );
      if (mounted) {
        setState(() {
          _load();
        });
      }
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
          child: FutureBuilder<_CoveragePageData>(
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
              final data = snapshot.data!;
              final coverage = data.coverage;
              final confident = [
                for (final topic in coverage)
                  if (data.confidence[_topicKey(topic)] ==
                      TopicConfidence.confident)
                    topic,
              ];
              final needsWork = [
                for (final topic in coverage)
                  if (data.confidence[_topicKey(topic)] ==
                      TopicConfidence.needsWork)
                    topic,
              ];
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
                onRefresh: () async {
                  setState(() {
                    _load();
                  });
                  try {
                    await _coverage;
                  } catch (_) {
                    // FutureBuilder renders the refresh error in the page.
                  }
                },
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                  children: [
                    const Text(
                      'Track what feels solid and what still needs a little '
                      'work. Your checklist stays on this device.',
                      style: TextStyle(color: Color(0xFF62717B), fontSize: 13),
                    ),
                    const SizedBox(height: 14),
                    const Text('YOUR TOPIC CHECKLISTS',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1,
                            color: Color(0xFF78685E))),
                    const SizedBox(height: 8),
                    _TopicChecklistCard(
                      title: 'I understand this',
                      subtitle: 'Topics you feel ready to answer',
                      topics: confident,
                      icon: Icons.check_circle_rounded,
                      color: const Color(0xFF13765D),
                    ),
                    const SizedBox(height: 8),
                    _TopicChecklistCard(
                      title: 'Needs more practice',
                      subtitle: 'Your personal list of topics to revisit',
                      topics: needsWork,
                      icon: Icons.refresh_rounded,
                      color: const Color(0xFFDB5A25),
                    ),
                    const SizedBox(height: 14),
                    const Text('FULL JAMB SYLLABUS',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1,
                            color: Color(0xFF78685E))),
                    const SizedBox(height: 8),
                    if (!data.canStartSession) ...[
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
                        onTap: _starting || !data.canStartSession
                            ? null
                            : () => _practiseUntouched(untouched),
                      ),
                      const SizedBox(height: 12),
                    ],
                    for (final entry in bySubject.entries) ...[
                      _SubjectCard(
                        subjectName: entry.key,
                        topics: entry.value,
                        confidence: data.confidence,
                        onConfidenceChanged: _setConfidence,
                        topicKey: _topicKey,
                      ),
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

class _CoveragePageData {
  const _CoveragePageData({
    required this.coverage,
    required this.confidence,
    required this.canStartSession,
  });

  final List<TopicCoverage> coverage;
  final Map<String, TopicConfidence> confidence;
  final bool canStartSession;
}

class _TopicChecklistCard extends StatelessWidget {
  const _TopicChecklistCard({
    required this.title,
    required this.subtitle,
    required this.topics,
    required this.icon,
    required this.color,
  });

  final String title;
  final String subtitle;
  final List<TopicCoverage> topics;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Card(
        child: ExpansionTile(
          leading: Icon(icon, color: color),
          title:
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text('${topics.length} topics · $subtitle'),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          children: [
            if (topics.isEmpty)
              const Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text('Choose a status in the syllabus below.'),
                ),
              )
            else
              for (final topic in topics)
                Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text('• ${topic.subjectName}  ·  ${topic.topic}'),
                  ),
                ),
          ],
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
  const _SubjectCard({
    required this.subjectName,
    required this.topics,
    required this.confidence,
    required this.onConfidenceChanged,
    required this.topicKey,
  });

  final String subjectName;
  final List<TopicCoverage> topics;
  final Map<String, TopicConfidence> confidence;
  final Future<void> Function(TopicCoverage, TopicConfidence?)
      onConfidenceChanged;
  final String Function(TopicCoverage) topicKey;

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
              _TopicRow(
                topic: topic,
                confidence: confidence[topicKey(topic)],
                onConfidenceChanged: (value) =>
                    onConfidenceChanged(topic, value),
              ),
              if (topic != topics.last) const SizedBox(height: 11),
            ],
          ],
        ),
      ),
    );
  }
}

class _TopicRow extends StatelessWidget {
  const _TopicRow({
    required this.topic,
    required this.confidence,
    required this.onConfidenceChanged,
  });

  final TopicCoverage topic;
  final TopicConfidence? confidence;
  final ValueChanged<TopicConfidence?> onConfidenceChanged;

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
            PopupMenuButton<String>(
              tooltip: 'Update your topic checklist',
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 190),
              onSelected: (value) => onConfidenceChanged(
                value == 'confident'
                    ? TopicConfidence.confident
                    : value == 'needsWork'
                        ? TopicConfidence.needsWork
                        : null,
              ),
              itemBuilder: (context) => const [
                PopupMenuItem(
                    value: 'confident', child: Text('I understand this')),
                PopupMenuItem(
                    value: 'needsWork', child: Text('Needs more practice')),
                PopupMenuItem(value: 'clear', child: Text('Clear my status')),
              ],
              child: Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Icon(
                  confidence == TopicConfidence.confident
                      ? Icons.check_circle_rounded
                      : confidence == TopicConfidence.needsWork
                          ? Icons.refresh_rounded
                          : Icons.radio_button_unchecked_rounded,
                  color: confidence == TopicConfidence.confident
                      ? const Color(0xFF13765D)
                      : confidence == TopicConfidence.needsWork
                          ? const Color(0xFFDB5A25)
                          : const Color(0xFF9A8D84),
                  size: 20,
                ),
              ),
            ),
            Expanded(
              child: Text(
                topic.topic,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(left: 48),
          child: Text(
            status,
            style: const TextStyle(fontSize: 11, color: Color(0xFF71808A)),
          ),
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
