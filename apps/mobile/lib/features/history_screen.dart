import 'package:drift/drift.dart' as drift;
import 'package:flutter/material.dart';

import '../app_palette.dart';
import '../data/study_repository.dart';

/// History page: every completed study session and pomodoro session, stored
/// locally and available offline. Attempts are never overwritten.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key, required this.repository});

  final StudyRepository repository;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  late Future<List<_HistoryEntry>> _history;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  void _refresh() {
    _history = _load();
  }

  Future<List<_HistoryEntry>> _load() async {
    final db = widget.repository.database;
    final sessions =
        await (db.select(db.studySessions)
              ..where((t) => t.status.equals('completed'))
              ..orderBy([(t) => drift.OrderingTerm.desc(t.startedAtMs)]))
            .get();
    final pomodoros =
        await (db.select(db.pomodoroSessions)
              ..where((t) => t.status.equals('completed'))
              ..orderBy([(t) => drift.OrderingTerm.desc(t.startedAtMs)]))
            .get();
    final questions = await db.select(db.questions).get();
    final byId = {for (final q in questions) q.id: q};
    final entries = <_HistoryEntry>[];
    for (final s in sessions) {
      final answers = await (db.select(db.sessionAnswers)..where(
            (t) => t.sessionId.equals(s.id),
          )).get();
      var correct = 0;
      for (final a in answers) {
        final q = byId[a.questionId];
        if (q != null && a.selectedOptionId == q.correctOptionId) correct++;
      }
      entries.add(
        _HistoryEntry(
          when: DateTime.fromMillisecondsSinceEpoch(s.startedAtMs),
          kind: s.mode == 'exam' ? 'Mock exam' : 'Practice',
          title: s.mode == 'exam' ? 'Mock exam' : 'Practice session',
          detail:
              '${answers.length} questions · $correct correct · '
              '${answers.isEmpty ? 0 : (correct / answers.length * 100).round()}%',
        ),
      );
    }
    for (final p in pomodoros) {
      entries.add(
        _HistoryEntry(
          when: DateTime.fromMillisecondsSinceEpoch(p.startedAtMs),
          kind: 'Pomodoro',
          title: 'Pomodoro session',
          detail:
              '${p.cyclesCompleted} cycles · ${p.focusSeconds ~/ 60} min focus each',
        ),
      );
    }
    entries.sort((a, b) => b.when.compareTo(a.when));
    return entries;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('History'),
        actions: [
          IconButton(
            onPressed: () => setState(_refresh),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async => setState(_refresh),
        child: FutureBuilder<List<_HistoryEntry>>(
          future: _history,
          builder: (context, snapshot) {
            final entries = snapshot.data ?? const [];
            if (entries.isEmpty) {
              return ListView(
                children: const [
                  SizedBox(height: 80),
                  Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'No activity yet. Complete a practice session, mock exam or Pomodoro and it will show up here, even offline.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppPalette.mutedInk),
                      ),
                    ),
                  ),
                ],
              );
            }
            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
              itemCount: entries.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final e = entries[index];
                final hh = e.when.hour.toString().padLeft(2, '0');
                final mm = e.when.minute.toString().padLeft(2, '0');
                return Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: AppPalette.blueTint,
                      child: Icon(
                        e.kind == 'Pomodoro'
                            ? Icons.timer_rounded
                            : e.kind == 'Mock exam'
                            ? Icons.assignment_rounded
                            : Icons.quiz_rounded,
                        color: AppPalette.spruce,
                      ),
                    ),
                    title: Text(
                      e.title,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    subtitle: Text(
                      '${e.detail}
${e.when.day}/${e.when.month}/${e.when.year} $hh:$mm',
                      style: const TextStyle(height: 1.4),
                    ),
                    isThreeLine: true,
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _HistoryEntry {
  const _HistoryEntry({
    required this.when,
    required this.kind,
    required this.title,
    required this.detail,
  });

  final DateTime when;
  final String kind;
  final String title;
  final String detail;
}
