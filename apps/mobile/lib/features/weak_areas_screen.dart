import 'package:flutter/material.dart';

import '../app_palette.dart';
import '../data/revision_repository.dart';
import '../data/study_repository.dart';
import '../models/study_models.dart';
import 'practice_session_screen.dart';
import 'revision_screen.dart';

/// Data-driven weak-topic view based on actual attempt accuracy.
/// Uses the official classification bands from the master requirements.
class WeakAreasScreen extends StatefulWidget {
  const WeakAreasScreen({
    super.key,
    required this.repository,
    this.canStartSession = true,
  });

  final StudyRepository repository;
  final bool canStartSession;

  @override
  State<WeakAreasScreen> createState() => _WeakAreasScreenState();
}

class _WeakAreasScreenState extends State<WeakAreasScreen> {
  late Future<List<TopicStat>> _stats;
  bool _starting = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _stats = widget.repository.topicPerformance();
  }

  Future<void> _openRevision() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder:
            (_) => RevisionScreen(
              studies: widget.repository,
              revision: RevisionRepository(widget.repository.database),
              canStartSession: widget.canStartSession,
            ),
      ),
    );
    if (mounted) setState(_load);
  }

  Future<void> _practiseTopics(List<TopicStat> topics) async {
    if (topics.isEmpty || !widget.canStartSession) return;
    setState(() => _starting = true);
    try {
      final topicsBySubject = <String, Set<String>>{};
      for (final stat in topics) {
        topicsBySubject
            .putIfAbsent(stat.subjectId, () => <String>{})
            .add(stat.topic);
      }
      final session = await widget.repository.startSession(
        topicsBySubject: topicsBySubject,
      );
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder:
              (_) => PracticeSessionScreen(
                repository: widget.repository,
                sessionId: session.id,
              ),
        ),
      );
      if (mounted) {
        setState(() => _load());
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
    appBar: AppBar(title: const Text('Weak areas')),
    body: SafeArea(
      child: FutureBuilder<List<TopicStat>>(
        future: _stats,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Could not load topic performance.\n${snapshot.error}',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final all = snapshot.data!;
          final priority =
              all.where((s) => s.strength.isPriority).toList()
                ..sort((a, b) => a.accuracy.compareTo(b.accuracy));
          final developing =
              all.where((s) => s.strength == TopicStrength.developing).toList()
                ..sort((a, b) => a.accuracy.compareTo(b.accuracy));
          final strong =
              all
                  .where(
                    (s) =>
                        s.strength == TopicStrength.strong ||
                        s.strength == TopicStrength.excellent,
                  )
                  .toList();
          final insufficient =
              all
                  .where((s) => s.strength == TopicStrength.insufficientData)
                  .toList();

          if (all.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'No attempts yet. Practise a few questions and your '
                  'weak topics will appear here.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () async {
              setState(() => _load());
              try {
                await _stats;
              } catch (_) {}
            },
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
              children: [
                _SmartRevisionCard(onOpen: _openRevision, busy: _starting),
                const SizedBox(height: 18),
                const Text(
                  'Topics are classified from your actual answers using '
                  'the JAMB syllabus hierarchy. Minimum 5 attempts before '
                  'a topic is ranked.',
                  style: TextStyle(color: AppPalette.mutedInk, fontSize: 13),
                ),
                const SizedBox(height: 16),
                if (priority.isNotEmpty) ...[
                  _SectionHeader(
                    title: 'Priority revision',
                    subtitle:
                        '${priority.length} topic${priority.length == 1 ? '' : 's'} '
                        'below 60% accuracy',
                    color: AppPalette.orangeInk,
                  ),
                  const SizedBox(height: 8),
                  if (widget.canStartSession)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: FilledButton.icon(
                        onPressed:
                            _starting ? null : () => _practiseTopics(priority),
                        icon:
                            _starting
                                ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                                : const Icon(Icons.play_arrow_rounded),
                        label: Text(
                          _starting
                              ? 'Starting…'
                              : 'Practise all priority topics',
                        ),
                      ),
                    ),
                  for (final stat in priority)
                    _TopicCard(
                      stat: stat,
                      onPractise:
                          widget.canStartSession && !_starting
                              ? () => _practiseTopics([stat])
                              : null,
                    ),
                  const SizedBox(height: 18),
                ],
                if (developing.isNotEmpty) ...[
                  const _SectionHeader(
                    title: 'Developing',
                    subtitle: '60–74% · keep building consistency',
                    color: AppPalette.asparagus,
                  ),
                  const SizedBox(height: 8),
                  for (final stat in developing)
                    _TopicCard(
                      stat: stat,
                      onPractise:
                          widget.canStartSession && !_starting
                              ? () => _practiseTopics([stat])
                              : null,
                    ),
                  const SizedBox(height: 18),
                ],
                if (strong.isNotEmpty) ...[
                  const _SectionHeader(
                    title: 'Strong & excellent',
                    subtitle: '75% and above',
                    color: AppPalette.oliveInk,
                  ),
                  const SizedBox(height: 8),
                  for (final stat in strong)
                    _TopicCard(stat: stat, onPractise: null),
                  const SizedBox(height: 18),
                ],
                if (insufficient.isNotEmpty) ...[
                  const _SectionHeader(
                    title: 'Not enough data yet',
                    subtitle:
                        'Fewer than ${TopicStat.minimumAttemptsForClassification} attempts',
                    color: AppPalette.mutedInk,
                  ),
                  const SizedBox(height: 8),
                  for (final stat in insufficient)
                    _TopicCard(
                      stat: stat,
                      onPractise:
                          widget.canStartSession && !_starting
                              ? () => _practiseTopics([stat])
                              : null,
                    ),
                ],
              ],
            ),
          );
        },
      ),
    ),
  );
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.subtitle,
    required this.color,
  });

  final String title;
  final String subtitle;
  final Color color;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        title.toUpperCase(),
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          letterSpacing: 1,
          color: color,
        ),
      ),
      const SizedBox(height: 2),
      Text(
        subtitle,
        style: const TextStyle(fontSize: 12, color: AppPalette.mutedInk),
      ),
    ],
  );
}

class _TopicCard extends StatelessWidget {
  const _TopicCard({required this.stat, required this.onPractise});

  final TopicStat stat;
  final VoidCallback? onPractise;

  Color get _badgeColor {
    switch (stat.strength) {
      case TopicStrength.critical:
        return const Color(0xFFB3261E);
      case TopicStrength.weak:
        return AppPalette.orangeInk;
      case TopicStrength.developing:
        return AppPalette.asparagus;
      case TopicStrength.strong:
      case TopicStrength.excellent:
        return AppPalette.oliveInk;
      case TopicStrength.insufficientData:
        return AppPalette.mutedInk;
    }
  }

  @override
  Widget build(BuildContext context) {
    final subject = displaySubjectName(stat.subjectId);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    stat.topic,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: _badgeColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    stat.strength.label,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: _badgeColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              subject,
              style: const TextStyle(fontSize: 12, color: AppPalette.mutedInk),
            ),
            const SizedBox(height: 8),
            Text(
              '${stat.attempted} attempted · ${stat.correct} correct · '
              '${stat.incorrect} incorrect · ${stat.accuracy.round()}%',
              style: const TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 4),
            Text(
              stat.strength.reason,
              style: const TextStyle(fontSize: 12, color: AppPalette.mutedInk),
            ),
            if (onPractise != null) ...[
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: onPractise,
                  icon: const Icon(Icons.play_arrow_rounded, size: 18),
                  label: const Text('Practise this topic'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Entry point into the smart-revision queue: a single, prioritised list of
/// previously attempted questions that still need practice.
class _SmartRevisionCard extends StatelessWidget {
  const _SmartRevisionCard({required this.onOpen, required this.busy});

  final VoidCallback onOpen;
  final bool busy;

  @override
  Widget build(BuildContext context) => Card(
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: busy ? null : onOpen,
      child: const Padding(
        padding: EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Row(
          children: [
            Icon(Icons.auto_awesome_rounded, color: AppPalette.oliveInk),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Smart revision',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppPalette.ink,
                    ),
                  ),
                  SizedBox(height: 3),
                  Text(
                    'A prioritised queue of questions to revisit, built from '
                    'your mastery and revision schedule.',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppPalette.mutedInk,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: AppPalette.mutedInk),
          ],
        ),
      ),
    ),
  );
}
