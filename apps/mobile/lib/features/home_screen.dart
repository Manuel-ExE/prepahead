import 'package:flutter/material.dart';

import '../data/study_repository.dart';
import '../models/study_models.dart';
import 'coverage_screen.dart';
import 'mock_exam_screen.dart';
import 'mock_setup_screen.dart';
import 'practice_session_screen.dart';
import 'subject_picker_screen.dart';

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
      widget.repository.findActiveSessions(),
      widget.repository.availableSubjects(),
      widget.repository.topicPerformance(),
    ]).then(
      (values) => _HomeState(
        questionCount: values[0] as int,
        activeSessions: values[1] as List<SessionSnapshot>,
        subjectCount: (values[2] as List<SubjectInfo>).length,
        weakTopics: (values[3] as List<TopicStat>)
            .where((stat) => stat.isWeak)
            .take(3)
            .toList(),
      ),
    );
  }

  Future<void> _start({
    required bool resume,
    String? subjectId,
    String? sessionId,
  }) async {
    setState(() => _starting = true);
    try {
      final session = resume
          ? sessionId == null
              ? await widget.repository.findActiveSession()
              : await widget.repository.loadSession(sessionId)
          : await widget.repository.startSession(subjectId: subjectId);
      if (session == null || !mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => session.mode == SessionMode.timedMock
              ? MockExamScreen(
                  repository: widget.repository,
                  sessionId: session.id,
                )
              : PracticeSessionScreen(
                  repository: widget.repository,
                  sessionId: session.id,
                ),
        ),
      );
      if (mounted) setState(_refresh);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open practice: $error')),
      );
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  Future<void> _chooseSubject() async {
    final subjectId = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => SubjectPickerScreen(repository: widget.repository),
      ),
    );
    if (subjectId != null && mounted) {
      await _start(resume: false, subjectId: subjectId);
    }
  }

  Future<void> _openMockSetup() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MockSetupScreen(repository: widget.repository),
      ),
    );
    if (mounted) setState(_refresh);
  }

  Future<void> _openCoverage({required bool canStartSession}) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CoverageScreen(
          repository: widget.repository,
          canStartSession: canStartSession,
        ),
      ),
    );
    if (mounted) setState(_refresh);
  }

  Future<void> _practiseWeakTopics(List<String> topics) async {
    setState(() => _starting = true);
    try {
      final session = await widget.repository.startSession(
        topics: topics.toSet(),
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
      if (mounted) setState(_refresh);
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
        body: SafeArea(
          child: FutureBuilder<_HomeState>(
            future: _state,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(
                  child:
                      Text('Could not open your study data. ${snapshot.error}'),
                );
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final home = snapshot.data!;
              final activeSessions = home.activeSessions;
              final weakTopics = home.weakTopics;
              return RefreshIndicator(
                onRefresh: () async => setState(_refresh),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: const Color(0xFFE2F4EF),
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: const Icon(
                            Icons.menu_book_rounded,
                            color: Color(0xFF0A8F72),
                          ),
                        ),
                        const SizedBox(width: 11),
                        const Text(
                          'PrepAhead',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 20,
                            letterSpacing: -0.5,
                          ),
                        ),
                        const Spacer(),
                        const _OfflineBadge(),
                      ],
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'Ready for a short study session?',
                      style: Theme.of(context)
                          .textTheme
                          .headlineMedium
                          ?.copyWith(fontSize: 27, height: 1.12),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Choose what you want to practise today.',
                      style: TextStyle(fontSize: 15, color: Color(0xFF62717B)),
                    ),
                    const SizedBox(height: 20),
                    for (final active in activeSessions) ...[
                      _ContinueCard(
                        onTap: _starting
                            ? null
                            : () => _start(
                                  resume: true,
                                  sessionId: active.id,
                                ),
                        title: active.mode == SessionMode.timedMock
                            ? 'Continue timed exam'
                            : 'Continue practice',
                        current: active.currentIndex + 1,
                        total: active.questions.length,
                        busy: _starting,
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (activeSessions.isNotEmpty) ...[
                      const Text(
                        'Resume or finish an existing session before starting another.',
                        style:
                            TextStyle(fontSize: 12, color: Color(0xFF62717B)),
                      ),
                      const SizedBox(height: 12),
                    ],
                    _MixedPracticeCard(
                      onTap: _starting || activeSessions.isNotEmpty
                          ? null
                          : () => _start(resume: false),
                      busy: _starting,
                    ),
                    const SizedBox(height: 11),
                    _MockExamCard(
                      onTap: _starting || activeSessions.isNotEmpty
                          ? null
                          : _openMockSetup,
                      busy: _starting,
                    ),
                    if (weakTopics.isNotEmpty) ...[
                      const SizedBox(height: 11),
                      _WeakTopicsCard(
                        onTap: _starting || activeSessions.isNotEmpty
                            ? null
                            : () => _practiseWeakTopics([
                                  for (final stat in weakTopics) stat.topic,
                                ]),
                        busy: _starting,
                        topics: [for (final stat in weakTopics) stat.topic],
                      ),
                    ],
                    const SizedBox(height: 11),
                    _SubjectBrowseCard(
                      onTap: _starting || activeSessions.isNotEmpty
                          ? null
                          : _chooseSubject,
                      busy: _starting,
                    ),
                    const SizedBox(height: 11),
                    _CoverageCard(
                      onTap: () => _openCoverage(
                        canStartSession: activeSessions.isEmpty,
                      ),
                    ),
                    const SizedBox(height: 22),
                    Text(
                      'Available offline',
                      style: Theme.of(context)
                          .textTheme
                          .titleLarge
                          ?.copyWith(fontSize: 18),
                    ),
                    const SizedBox(height: 10),
                    _QuestionPackSummary(
                      questionCount: home.questionCount,
                      subjectCount: home.subjectCount,
                    ),
                    const SizedBox(height: 16),
                    const _DemoNotice(),
                  ],
                ),
              );
            },
          ),
        ),
      );
}

class _HomeState {
  const _HomeState({
    required this.questionCount,
    required this.activeSessions,
    required this.subjectCount,
    required this.weakTopics,
  });

  final int questionCount;
  final List<SessionSnapshot> activeSessions;
  final int subjectCount;
  final List<TopicStat> weakTopics;
}

class _OfflineBadge extends StatelessWidget {
  const _OfflineBadge();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: const Color(0xFFE9F6F1),
          borderRadius: BorderRadius.circular(30),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_rounded, size: 15, color: Color(0xFF08745D)),
            SizedBox(width: 5),
            Text(
              'On this device',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 12,
                color: Color(0xFF08745D),
              ),
            ),
          ],
        ),
      );
}

class _ContinueCard extends StatelessWidget {
  const _ContinueCard({
    required this.onTap,
    required this.title,
    required this.current,
    required this.total,
    required this.busy,
  });

  final VoidCallback? onTap;
  final String title;
  final int current;
  final int total;
  final bool busy;

  @override
  Widget build(BuildContext context) => Card(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.all(15),
            child: Row(
              children: [
                const CircleAvatar(
                  backgroundColor: Color(0xFFEAF5F1),
                  child:
                      Icon(Icons.play_arrow_rounded, color: Color(0xFF0A8F72)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Question $current of $total · saved on this device',
                        style: const TextStyle(
                          color: Color(0xFF62717B),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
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

class _MixedPracticeCard extends StatelessWidget {
  const _MixedPracticeCard({required this.onTap, required this.busy});
  final VoidCallback? onTap;
  final bool busy;

  @override
  Widget build(BuildContext context) => Card(
        color: const Color(0xFF0A8F72),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 17),
            child: Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Mixed practice',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: 5),
                      Text(
                        'A short set from the local question pack',
                        style:
                            TextStyle(color: Color(0xFFD7F1E9), fontSize: 13),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                if (busy)
                  const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2,
                    ),
                  )
                else
                  const Icon(Icons.arrow_forward_rounded, color: Colors.white),
              ],
            ),
          ),
        ),
      );
}

class _MockExamCard extends StatelessWidget {
  const _MockExamCard({required this.onTap, required this.busy});
  final VoidCallback? onTap;
  final bool busy;

  @override
  Widget build(BuildContext context) => Card(
        color: const Color(0xFF172A3A),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 17),
            child: Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Timed mock exam',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: 5),
                      Text(
                        'Exam conditions: countdown, navigator, scored result',
                        style:
                            TextStyle(color: Color(0xFFB9C6CF), fontSize: 13),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                if (busy)
                  const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2,
                    ),
                  )
                else
                  const Icon(Icons.timer_outlined, color: Colors.white),
              ],
            ),
          ),
        ),
      );
}

class _WeakTopicsCard extends StatelessWidget {
  const _WeakTopicsCard({
    required this.onTap,
    required this.busy,
    required this.topics,
  });

  final VoidCallback? onTap;
  final bool busy;
  final List<String> topics;

  @override
  Widget build(BuildContext context) => Card(
        color: const Color(0xFFFFF5E5),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 17),
            child: Row(
              children: [
                const CircleAvatar(
                  backgroundColor: Colors.white,
                  child: Icon(
                    Icons.trending_down_rounded,
                    color: Color(0xFF9A6500),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Practise your weak topics',
                        style: TextStyle(
                            fontSize: 17, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        topics.join(' · '),
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF6F531B),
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
                  const Icon(Icons.chevron_right_rounded,
                      color: Color(0xFF9A6500)),
              ],
            ),
          ),
        ),
      );
}

class _SubjectBrowseCard extends StatelessWidget {
  const _SubjectBrowseCard({required this.onTap, required this.busy});
  final VoidCallback? onTap;
  final bool busy;

  @override
  Widget build(BuildContext context) => Card(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                const CircleAvatar(
                  backgroundColor: Color(0xFFF0F3F2),
                  child: Icon(Icons.search_rounded, color: Color(0xFF0A8F72)),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Practise by subject',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      SizedBox(height: 3),
                      Text(
                        'Search the available subjects',
                        style:
                            TextStyle(fontSize: 12, color: Color(0xFF71808A)),
                      ),
                    ],
                  ),
                ),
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

class _CoverageCard extends StatelessWidget {
  const _CoverageCard({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: Color(0xFFE2F4EF),
                  child:
                      Icon(Icons.fact_check_outlined, color: Color(0xFF0A8F72)),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Syllabus coverage',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      SizedBox(height: 3),
                      Text(
                        'See every topic and what you have practised',
                        style:
                            TextStyle(fontSize: 12, color: Color(0xFF71808A)),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded),
              ],
            ),
          ),
        ),
      );
}

class _QuestionPackSummary extends StatelessWidget {
  const _QuestionPackSummary({
    required this.questionCount,
    required this.subjectCount,
  });

  final int questionCount;
  final int subjectCount;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Row(
            children: [
              const Icon(
                Icons.download_done_rounded,
                color: Color(0xFF0A8F72),
                size: 22,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  '$questionCount demo questions across $subjectCount subjects',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              const Text(
                'Available offline',
                style: TextStyle(fontSize: 11, color: Color(0xFF71808A)),
              ),
            ],
          ),
        ),
      );
}

class _DemoNotice extends StatelessWidget {
  const _DemoNotice();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF5E5),
          borderRadius: BorderRadius.circular(15),
        ),
        child: const Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.info_outline_rounded,
                color: Color(0xFF9A6500), size: 19),
            SizedBox(width: 9),
            Expanded(
              child: Text(
                'Original demonstration questions only — not official JAMB past questions.',
                style: TextStyle(
                  color: Color(0xFF6F531B),
                  height: 1.35,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
      );
}
