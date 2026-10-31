import 'package:flutter/material.dart';

import '../data/study_repository.dart';
import '../models/study_models.dart';
import 'practice_session_screen.dart';

class PrepAheadHome extends StatefulWidget {
  const PrepAheadHome({super.key, required this.repository});
  final StudyRepository repository;

  @override
  State<PrepAheadHome> createState() => _PrepAheadHomeState();
}

class _PrepAheadHomeState extends State<PrepAheadHome> {
  late Future<_HomeState> _state;
  bool _starting = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  void _refresh() {
    _state = Future.wait<Object?>([
      widget.repository.questionCount(),
      widget.repository.findActiveSession(),
    ]).then((values) =>
        _HomeState(values[0] as int, values[1] as SessionSnapshot?));
  }

  Future<void> _start({required bool resume}) async {
    setState(() => _starting = true);
    try {
      final session = resume
          ? await widget.repository.findActiveSession()
          : await widget.repository.startSession();
      if (session == null) return;
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => PracticeSessionScreen(
            repository: widget.repository, sessionId: session.id),
      ));
      if (mounted) {
        setState(_refresh);
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not open practice: $error')));
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: FutureBuilder<_HomeState>(
          future: _state,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(
                  child: Text(
                      'Could not open your study data. ${snapshot.error}'));
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final home = snapshot.data!;
            final active = home.activeSession;
            return RefreshIndicator(
              onRefresh: () async => setState(_refresh),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(22, 18, 22, 32),
                children: [
                  Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                            color: const Color(0xFFE2F4EF),
                            borderRadius: BorderRadius.circular(14)),
                        child: const Icon(Icons.menu_book_rounded,
                            color: Color(0xFF0A8F72)),
                      ),
                      const SizedBox(width: 12),
                      const Text('PrepAhead',
                          style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 20,
                              letterSpacing: -0.5)),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 11, vertical: 7),
                        decoration: BoxDecoration(
                            color: const Color(0xFFE9F6F1),
                            borderRadius: BorderRadius.circular(30)),
                        child: const Row(children: [
                          Icon(Icons.cloud_off_rounded,
                              size: 15, color: Color(0xFF08745D)),
                          SizedBox(width: 5),
                          Text('Offline ready',
                              style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12,
                                  color: Color(0xFF08745D)))
                        ]),
                      ),
                    ],
                  ),
                  const SizedBox(height: 34),
                  Text('Make today\ncount.',
                      style: Theme.of(context)
                          .textTheme
                          .headlineMedium
                          ?.copyWith(fontSize: 34, height: 1.05)),
                  const SizedBox(height: 10),
                  const Text('A little practice at a time adds up.',
                      style: TextStyle(fontSize: 16, color: Color(0xFF62717B))),
                  const SizedBox(height: 26),
                  if (active != null)
                    _ContinueCard(
                      onTap: _starting ? null : () => _start(resume: true),
                      current: active.currentIndex + 1,
                      total: active.questions.length,
                      busy: _starting,
                    ),
                  if (active != null) const SizedBox(height: 14),
                  _PracticeCard(
                      onTap: _starting ? null : () => _start(resume: false),
                      busy: _starting),
                  const SizedBox(height: 24),
                  Text('Your question packs',
                      style: Theme.of(context)
                          .textTheme
                          .titleLarge
                          ?.copyWith(fontSize: 19)),
                  const SizedBox(height: 12),
                  _PackCard(count: home.questionCount),
                  const SizedBox(height: 24),
                  const _DemoNotice(),
                  const SizedBox(height: 18),
                  const Center(
                      child: Text('Prepare today. Be ready tomorrow.',
                          style: TextStyle(
                              color: Color(0xFF71808A), fontSize: 13))),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _HomeState {
  const _HomeState(this.questionCount, this.activeSession);
  final int questionCount;
  final SessionSnapshot? activeSession;
}

class _ContinueCard extends StatelessWidget {
  const _ContinueCard(
      {required this.onTap,
      required this.current,
      required this.total,
      required this.busy});
  final VoidCallback? onTap;
  final int current;
  final int total;
  final bool busy;

  @override
  Widget build(BuildContext context) => Card(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(children: [
              const CircleAvatar(
                  backgroundColor: Color(0xFFEAF5F1),
                  child:
                      Icon(Icons.play_arrow_rounded, color: Color(0xFF0A8F72))),
              const SizedBox(width: 13),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    const Text('Pick up where you left off',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text('Question $current of $total saved on this device',
                        style: const TextStyle(
                            color: Color(0xFF62717B), fontSize: 13))
                  ])),
              if (busy)
                const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2))
              else
                const Icon(Icons.chevron_right_rounded),
            ]),
          ),
        ),
      );
}

class _PracticeCard extends StatelessWidget {
  const _PracticeCard({required this.onTap, required this.busy});
  final VoidCallback? onTap;
  final bool busy;

  @override
  Widget build(BuildContext context) => Card(
        color: const Color(0xFF0A8F72),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(children: [
              const Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text('Practice questions',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w700)),
                    SizedBox(height: 7),
                    Text('Build confidence, one question at a time.',
                        style:
                            TextStyle(color: Color(0xFFD7F1E9), fontSize: 14))
                  ])),
              const SizedBox(width: 12),
              if (busy)
                const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                        color: Colors.white, strokeWidth: 2))
              else
                const Icon(Icons.arrow_forward_rounded, color: Colors.white),
            ]),
          ),
        ),
      );
}

class _PackCard extends StatelessWidget {
  const _PackCard({required this.count});
  final int count;

  @override
  Widget build(BuildContext context) {
    const subjects = [
      ('Use of English', Icons.menu_book_outlined),
      ('Mathematics', Icons.calculate_outlined),
      ('Physics', Icons.bolt_outlined),
      ('Chemistry', Icons.science_outlined),
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          for (var index = 0; index < subjects.length; index++) ...[
            if (index > 0) const Divider(height: 20),
            Row(children: [
              Icon(subjects[index].$2,
                  size: 20, color: const Color(0xFF0A8F72)),
              const SizedBox(width: 11),
              Expanded(
                  child: Text(subjects[index].$1,
                      style: const TextStyle(fontWeight: FontWeight.w600))),
              Text('${count ~/ 4} demo questions',
                  style:
                      const TextStyle(fontSize: 12, color: Color(0xFF71808A)))
            ]),
          ],
        ]),
      ),
    );
  }
}

class _DemoNotice extends StatelessWidget {
  const _DemoNotice();
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: const Color(0xFFFFF5E5),
            borderRadius: BorderRadius.circular(16)),
        child:
            const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.info_outline_rounded, color: Color(0xFF9A6500)),
          SizedBox(width: 10),
          Expanded(
              child: Text(
                  'These are original demonstration questions, not official JAMB past questions.',
                  style: TextStyle(
                      color: Color(0xFF6F531B), height: 1.35, fontSize: 13)))
        ]),
      );
}
