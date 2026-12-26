import 'package:flutter/material.dart';

import '../app_palette.dart';
import '../data/analytics_repository.dart';
import '../data/study_repository.dart';
import '../models/history_models.dart';
import '../models/study_models.dart';
import 'mock_results_screen.dart';
import 'session_review_screen.dart';

/// Dedicated History page: every completed practice, mock and Pomodoro session.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key, required this.repository});

  final StudyRepository repository;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  late final AnalyticsRepository _analytics;
  late Future<List<HistorySessionSummary>> _future;
  String _filter = 'all'; // all | practice | mock | pomodoro

  @override
  void initState() {
    super.initState();
    _analytics = AnalyticsRepository(
      widget.repository.database,
      widget.repository,
    );
    _load();
  }

  void _load() {
    SessionMode? mode;
    if (_filter == 'practice') mode = SessionMode.practice;
    if (_filter == 'mock') mode = SessionMode.timedMock;
    _future = _analytics.listHistorySessions(modeFilter: mode).then((list) {
      if (_filter == 'pomodoro') {
        return list.where((s) => s.hasPomodoro).toList();
      }
      if (_filter == 'practice') {
        return list.where((s) => !s.hasPomodoro).toList();
      }
      return list;
    });
  }

  Future<void> _openSession(HistorySessionSummary summary) async {
    final duration = summary.durationSeconds > 0 ? summary.durationSeconds : 1;
    if (summary.mode == SessionMode.timedMock) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder:
              (_) => MockResultsScreen(
                repository: widget.repository,
                sessionId: summary.id,
                timeUsedSeconds: duration,
              ),
        ),
      );
    } else {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder:
              (_) => SessionReviewScreen(
                repository: widget.repository,
                sessionId: summary.id,
              ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('History')),
    body: SafeArea(
      child: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Row(
              children: [
                for (final entry in [
                  ('all', 'All'),
                  ('practice', 'Practice'),
                  ('mock', 'Mock'),
                  ('pomodoro', 'Pomodoro'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: Text(entry.$2),
                      selected: _filter == entry.$1,
                      onSelected: (_) {
                        setState(() {
                          _filter = entry.$1;
                          _load();
                        });
                      },
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: FutureBuilder<List<HistorySessionSummary>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'Could not load history.\n${snapshot.error}',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final sessions = snapshot.data!;
                if (sessions.isEmpty) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'No sessions yet. Complete a practice, mock exam or '
                        'Pomodoro and it will appear here permanently.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }
                return RefreshIndicator(
                  onRefresh: () async {
                    setState(_load);
                    await _future;
                  },
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                    itemCount: sessions.length,
                    itemBuilder: (context, index) {
                      final s = sessions[index];
                      return _HistoryCard(
                        summary: s,
                        onTap: () => _openSession(s),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    ),
  );
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({required this.summary, required this.onTap});

  final HistorySessionSummary summary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final date = summary.updatedAt;
    final dateLabel =
        '${date.year}-${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')} '
        '${date.hour.toString().padLeft(2, '0')}:'
        '${date.minute.toString().padLeft(2, '0')}';
    final mins = summary.durationSeconds ~/ 60;
    final secs = summary.durationSeconds % 60;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppPalette.blueTint,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      summary.activityLabel,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppPalette.oliveInk,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    dateLabel,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppPalette.mutedInk,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                summary.subjectsLabel,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
              if (summary.topics.isNotEmpty) ...[
                const SizedBox(height: 3),
                Text(
                  summary.topics.take(4).join(' · ') +
                      (summary.topics.length > 4 ? '…' : ''),
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppPalette.mutedInk,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
              const SizedBox(height: 8),
              Text(
                '${summary.questionCount} questions · '
                '${mins}m ${secs.toString().padLeft(2, '0')}s',
                style: const TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 4),
              _HistoryScoreLine(summary: summary),
              if (summary.hasQuarantinedQuestions) ...[
                const SizedBox(height: 4),
                Text(
                  '${summary.quarantinedQuestionCount} question'
                  '${summary.quarantinedQuestionCount == 1 ? '' : 's'} excluded '
                  '— answer key pending academic review',
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppPalette.mutedInk,
                  ),
                ),
              ],
              const SizedBox(height: 4),
              const Align(
                alignment: Alignment.centerRight,
                child: Text(
                  'Review answers',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppPalette.oliveInk,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shows the two validated metrics side by side so their different
/// denominators are obvious:
///
///  * score = eligible correct / every eligible question (timed-mock style)
///  * accuracy = eligible correct / eligible answered (answer accuracy)
///
/// Both exclude questions whose key is pending academic review. When nothing
/// eligible remains the score is withheld rather than shown from disputed keys.
class _HistoryScoreLine extends StatelessWidget {
  const _HistoryScoreLine({required this.summary});

  final HistorySessionSummary summary;

  @override
  Widget build(BuildContext context) {
    if (!summary.hasEligibleQuestions) {
      return const Text(
        'Score unavailable — academic review pending.',
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: AppPalette.mutedInk,
        ),
      );
    }
    final scoreLabel =
        summary.mode == SessionMode.timedMock ? 'Mock score' : 'Score';
    final score = summary.eligibleScorePercent!.round();
    final accuracy = summary.eligibleAccuracyPercent;
    final accuracyLabel = accuracy == null ? '—' : '${accuracy.round()}%';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$scoreLabel: $score% '
          '(${summary.eligibleCorrect}/${summary.eligibleQuestionCount} '
          'eligible)',
          style: const TextStyle(fontSize: 12),
        ),
        const SizedBox(height: 2),
        Text(
          'Answer accuracy: $accuracyLabel '
          '(${summary.eligibleCorrect}/${summary.eligibleAnswered} answered)',
          style: const TextStyle(fontSize: 12, color: AppPalette.mutedInk),
        ),
      ],
    );
  }
}
