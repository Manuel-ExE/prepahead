import 'package:flutter/material.dart';

import '../app_palette.dart';
import '../data/revision_repository.dart';
import '../data/study_repository.dart';
import '../models/revision.dart';
import '../models/study_models.dart';
import 'practice_session_screen.dart';

/// Smart revision: a unified, explainable queue of previously attempted
/// questions that still need practice, drawn from the mastery engine and each
/// question's spaced-repetition schedule.
///
/// Students can filter by subject and topic and launch a normal practice
/// session built from the queue. Answers are saved through the ordinary
/// practice flow, so the answer log is never rewritten; the revision schedules
/// are updated afterwards in [RevisionRepository.applyRevisionOutcomes].
class RevisionScreen extends StatefulWidget {
  const RevisionScreen({
    super.key,
    required this.studies,
    required this.revision,
    this.canStartSession = true,
  });

  final StudyRepository studies;
  final RevisionRepository revision;
  final bool canStartSession;

  @override
  State<RevisionScreen> createState() => _RevisionScreenState();
}

class _RevisionScreenState extends State<RevisionScreen> {
  static const int _queueLimit = 100;
  static const int _sessionLimit = 20;

  RevisionQueue _queue = RevisionQueue.empty;
  List<String> _subjectIds = const [];
  List<String> _topicIds = const [];
  String? _selectedSubjectId;
  String? _selectedTopicId;
  bool _loaded = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    if (mounted) setState(() => _busy = true);
    try {
      // Rebuilds mastery from the answer log, so recommendations are never
      // driven by a stale cached snapshot.
      final queue = await widget.revision.buildQueue(limit: _queueLimit);
      final subjects =
          {for (final item in queue.items) item.question.subjectId}.toList()
            ..sort();
      final topics =
          {
              for (final item in queue.items)
                if (_selectedSubjectId == null ||
                    item.question.subjectId == _selectedSubjectId)
                  item.question.topic,
            }.toList()
            ..sort();
      if (!mounted) return;
      setState(() {
        _queue = queue;
        _subjectIds = subjects;
        _topicIds = topics;
        _loaded = true;
        _busy = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loaded = true;
        _busy = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not build revision queue: $error')),
      );
    }
  }

  List<RevisionItem> get _visibleItems => [
    for (final item in _queue.items)
      if ((_selectedSubjectId == null ||
              item.question.subjectId == _selectedSubjectId) &&
          (_selectedTopicId == null || item.question.topic == _selectedTopicId))
        item,
  ];

  Future<void> _startSession(List<String> questionIds) async {
    if (questionIds.isEmpty || !widget.canStartSession || _busy) return;
    setState(() => _busy = true);
    try {
      final session = await widget.studies.startSessionForQuestions(
        questionIds: questionIds,
      );
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder:
              (_) => PracticeSessionScreen(
                repository: widget.studies,
                sessionId: session.id,
              ),
        ),
      );
      if (!mounted) return;
      // Fold this session's answers back into the revision schedules.
      await widget.revision.applyRevisionOutcomes(session.id);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not start revision: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (mounted) await _reload();
  }

  void _selectSubject(String? subjectId) {
    setState(() {
      _selectedSubjectId = subjectId == _selectedSubjectId ? null : subjectId;
      _selectedTopicId = null;
    });
  }

  void _selectTopic(String? topicId) {
    setState(() {
      _selectedTopicId = topicId == _selectedTopicId ? null : topicId;
    });
  }

  void _clearFilters() {
    setState(() {
      _selectedSubjectId = null;
      _selectedTopicId = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final visible = _visibleItems;
    final filtersActive =
        _selectedSubjectId != null || _selectedTopicId != null;
    final dueVisible = visible.where((item) => item.isDue).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Smart revision'), centerTitle: false),
      body:
          _busy && !_loaded
              ? const Center(child: CircularProgressIndicator())
              : Column(
                children: [
                  if (_subjectIds.isNotEmpty || _topicIds.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                      child: _FilterBar(
                        subjectIds: _subjectIds,
                        topicIds: _topicIds,
                        selectedSubjectId: _selectedSubjectId,
                        selectedTopicId: _selectedTopicId,
                        busy: _busy,
                        onSubjectChanged: _selectSubject,
                        onTopicChanged: _selectTopic,
                        onClear: _clearFilters,
                      ),
                    ),
                  Expanded(
                    child: _buildBody(visible, dueVisible, filtersActive),
                  ),
                ],
              ),
    );
  }

  Widget _buildBody(
    List<RevisionItem> visible,
    List<RevisionItem> dueVisible,
    bool filtersActive,
  ) {
    if (_queue.isEmpty) {
      return const _MessageState(
        icon: Icons.auto_awesome_rounded,
        title: 'Nothing to revise yet',
        message:
            'Practise a few questions and any that need another look will '
            'appear here, most urgent first.',
      );
    }
    if (visible.isEmpty) {
      return _MessageState(
        icon: Icons.filter_alt_off_rounded,
        title: 'No revision matches this filter',
        message:
            filtersActive
                ? 'No questions in the queue match the selected subject or topic. '
                    'Try another filter or clear it.'
                : 'There are no questions in the queue right now.',
      );
    }
    return RefreshIndicator(
      onRefresh: _reload,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          _SummaryCard(
            total: visible.length,
            dueCount: dueVisible.length,
            canStart: widget.canStartSession && dueVisible.isNotEmpty,
            busy: _busy,
            onStart:
                widget.canStartSession && dueVisible.isNotEmpty
                    ? () => _startSession(
                      RevisionRepository.orderedQuestionIds(
                        RevisionQueue(
                          items: dueVisible,
                          generatedAtMs: _queue.generatedAtMs,
                        ),
                        limit: _sessionLimit,
                      ),
                    )
                    : null,
          ),
          if (dueVisible.isEmpty) ...[
            const SizedBox(height: 10),
            const _CaughtUpBanner(),
          ],
          const SizedBox(height: 14),
          for (final item in visible)
            _RevisionCard(
              item: item,
              onPractise:
                  widget.canStartSession && !_busy
                      ? () => _startSession([item.questionId])
                      : null,
            ),
        ],
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.total,
    required this.dueCount,
    required this.canStart,
    required this.busy,
    required this.onStart,
  });

  final int total;
  final int dueCount;
  final bool canStart;
  final bool busy;
  final VoidCallback? onStart;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$dueCount due now · $total in the queue',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppPalette.ink,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Recommended from your attempts: wrong answers, weak topics and '
              'low measured mastery come first. Questions you answer correctly '
              'are spaced further apart.',
              style: TextStyle(
                fontSize: 12,
                color: AppPalette.mutedInk,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: canStart && !busy ? onStart : null,
              icon:
                  busy
                      ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                      : const Icon(Icons.play_arrow_rounded),
              label: const Text('Start revision session'),
              style: FilledButton.styleFrom(minimumSize: const Size(200, 46)),
            ),
          ],
        ),
      ),
    );
  }
}

class _CaughtUpBanner extends StatelessWidget {
  const _CaughtUpBanner();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AppPalette.oliveTint,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: AppPalette.outline),
    ),
    child: const Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.check_circle_outline_rounded, color: AppPalette.oliveInk),
        SizedBox(width: 10),
        Expanded(
          child: Text(
            'You are caught up — nothing is due right now. The questions below '
            'are scheduled for later and will surface when they come due.',
            style: TextStyle(fontSize: 13, height: 1.4, color: AppPalette.ink),
          ),
        ),
      ],
    ),
  );
}

class _RevisionCard extends StatelessWidget {
  const _RevisionCard({required this.item, required this.onPractise});

  final RevisionItem item;
  final VoidCallback? onPractise;

  Color get _badgeColor => switch (item.mastery.level) {
    TopicStrength.critical => const Color(0xFFB3261E),
    TopicStrength.weak => AppPalette.orangeInk,
    TopicStrength.developing => AppPalette.asparagus,
    TopicStrength.strong || TopicStrength.excellent => AppPalette.oliveInk,
    TopicStrength.insufficientData => AppPalette.mutedInk,
  };

  @override
  Widget build(BuildContext context) {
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
                    '${displaySubjectName(item.question.subjectId)} · '
                    '${item.question.topic}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppPalette.oliveInk,
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
                if (item.isDue)
                  const _Pill(label: 'Due', color: AppPalette.orangeInk)
                else
                  const _Pill(label: 'Scheduled', color: AppPalette.mutedInk),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              item.question.prompt,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                height: 1.35,
                color: AppPalette.ink,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _Pill(label: item.mastery.level.label, color: _badgeColor),
                _Pill(
                  label: '${item.attempts} attempted · ${item.correct} correct',
                  color: AppPalette.mutedInk,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Because: ${item.explanation}',
              style: const TextStyle(
                fontSize: 12,
                color: AppPalette.mutedInk,
                height: 1.4,
              ),
            ),
            if (onPractise != null) ...[
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: onPractise,
                  icon: const Icon(Icons.play_arrow_rounded, size: 18),
                  label: const Text('Practise this question'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(
      label,
      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color),
    ),
  );
}

class _MessageState extends StatelessWidget {
  const _MessageState({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 72, color: AppPalette.mutedInk),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: AppPalette.ink,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 14,
              color: AppPalette.mutedInk,
              height: 1.4,
            ),
          ),
        ],
      ),
    ),
  );
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({
    required this.subjectIds,
    required this.topicIds,
    required this.selectedSubjectId,
    required this.selectedTopicId,
    required this.busy,
    required this.onSubjectChanged,
    required this.onTopicChanged,
    required this.onClear,
  });

  final List<String> subjectIds;
  final List<String> topicIds;
  final String? selectedSubjectId;
  final String? selectedTopicId;
  final bool busy;
  final void Function(String? subjectId) onSubjectChanged;
  final void Function(String? topicId) onTopicChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'FILTER',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: AppPalette.mutedInk,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilterChip(
              selected: selectedSubjectId == null && selectedTopicId == null,
              label: const Text('All'),
              onSelected: busy ? null : (_) => onClear(),
            ),
            ...subjectIds.map(
              (subjectId) => FilterChip(
                selected: selectedSubjectId == subjectId,
                label: Text(displaySubjectName(subjectId)),
                onSelected: busy ? null : (_) => onSubjectChanged(subjectId),
              ),
            ),
            ...topicIds.map(
              (topicId) => FilterChip(
                selected: selectedTopicId == topicId,
                label: Text(topicId),
                onSelected: busy ? null : (_) => onTopicChanged(topicId),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
