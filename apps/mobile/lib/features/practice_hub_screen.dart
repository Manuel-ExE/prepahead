import 'package:flutter/material.dart';

import '../data/study_repository.dart';
import '../models/study_models.dart';
import 'mock_exam_screen.dart';
import 'mock_setup_screen.dart';
import 'practice_session_screen.dart';
import 'study_session_setup_screen.dart';
import 'subject_picker_screen.dart';

class PracticeHubScreen extends StatefulWidget {
  const PracticeHubScreen({
    super.key,
    required this.repository,
    required this.onBackToHome,
    this.refreshToken = 0,
  });

  final StudyRepository repository;
  final VoidCallback onBackToHome;
  final int refreshToken;

  @override
  State<PracticeHubScreen> createState() => _PracticeHubScreenState();
}

class _PracticeHubScreenState extends State<PracticeHubScreen> {
  late Future<List<SessionSnapshot>> _activeSessions;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadActiveSessions();
  }

  @override
  void didUpdateWidget(covariant PracticeHubScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) _loadActiveSessions();
  }

  void _loadActiveSessions() {
    _activeSessions = widget.repository.findActiveSessions();
  }

  Future<void> _choosePomodoro() async {
    final preset = await Navigator.of(context).push<PomodoroPreset>(
      MaterialPageRoute<PomodoroPreset>(
        builder: (_) => const StudySessionSetupScreen(),
      ),
    );
    if (preset != null && mounted) await _startPractice(preset: preset);
  }

  Future<void> _chooseSubject() async {
    final subjectId = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        builder: (_) => SubjectPickerScreen(repository: widget.repository),
      ),
    );
    if (subjectId != null && mounted) {
      await _startPractice(subjectId: subjectId);
    }
  }

  Future<void> _startPractice({
    String? subjectId,
    PomodoroPreset? preset,
  }) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final active = await widget.repository.findActiveSessions();
      if (active.isNotEmpty) {
        if (mounted) {
          setState(() {
            _activeSessions = Future.value(active);
          });
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Resume or finish your current session first.'),
            ),
          );
        }
        return;
      }
      final session = await widget.repository.startSession(
        subjectId: subjectId,
        questionLimit: preset?.questionLimit ?? 10,
        pomodoroPreset: preset,
      );
      if (!mounted) return;
      await Navigator.of(context).push<void>(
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
          _loadActiveSessions();
        });
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not start practice: $error')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resume(SessionSnapshot session) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => session.mode == SessionMode.timedMock
            ? MockExamScreen(
                repository: widget.repository,
                sessionId: session.id,
                onBackToHome: widget.onBackToHome,
              )
            : PracticeSessionScreen(
                repository: widget.repository,
                sessionId: session.id,
                onBackToHome: widget.onBackToHome,
              ),
      ),
    );
    if (mounted) {
      setState(() {
        _loadActiveSessions();
      });
    }
  }

  Future<void> _openMockSetup() async {
    final active = await widget.repository.findActiveSessions();
    if (!mounted) return;
    if (active.isNotEmpty) {
      setState(() {
        _activeSessions = Future.value(active);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Resume or finish your current session first.')),
      );
      return;
    }
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => MockSetupScreen(
          repository: widget.repository,
          onBackToHome: widget.onBackToHome,
        ),
      ),
    );
    if (mounted) {
      setState(() {
        _loadActiveSessions();
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Practice')),
        body: SafeArea(
          child: FutureBuilder<List<SessionSnapshot>>(
            future: _activeSessions,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'Could not load your sessions. ${snapshot.error}',
                      textAlign: TextAlign.center,
                    ),
                  ),
                );
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final sessions = snapshot.data!;
              return ListView(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
                children: [
                  Text(
                    sessions.isEmpty
                        ? 'Choose how to study.'
                        : 'Pick up where you left off.',
                    style: Theme.of(context)
                        .textTheme
                        .headlineMedium
                        ?.copyWith(fontSize: 25),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Build a focused study session, practise one subject, or try a timed mock.',
                    style: TextStyle(color: Color(0xFF62717B), height: 1.4),
                  ),
                  const SizedBox(height: 16),
                  if (sessions.isNotEmpty) ...[
                    for (final session in sessions) ...[
                      _PracticeActionCard(
                        icon: session.mode == SessionMode.timedMock
                            ? Icons.timer_rounded
                            : Icons.play_circle_outline_rounded,
                        title: session.mode == SessionMode.timedMock
                            ? 'Continue timed mock'
                            : session.hasPomodoro
                                ? 'Continue ${session.pomodoroFocusSeconds == 3000 ? 'long' : 'short'} study'
                                : 'Continue practice',
                        subtitle:
                            'Question ${session.currentIndex + 1} of ${session.questions.length}',
                        accent: const Color(0xFF0A8F72),
                        onTap: _busy ? null : () => _resume(session),
                      ),
                      const SizedBox(height: 10),
                    ],
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(14),
                        child: Text(
                          'Finish or save your current session before starting another.',
                          style: TextStyle(color: Color(0xFF62717B)),
                        ),
                      ),
                    ),
                  ] else ...[
                    _PracticeActionCard(
                      icon: Icons.timer_outlined,
                      title: 'Pomodoro study',
                      subtitle:
                          'Choose a short or long focus block with breaks.',
                      accent: const Color(0xFF0A8F72),
                      onTap: _busy ? null : _choosePomodoro,
                    ),
                    const SizedBox(height: 10),
                    _PracticeActionCard(
                      icon: Icons.menu_book_rounded,
                      title: 'Choose a subject',
                      subtitle: 'Focus your practice on one JAMB subject.',
                      accent: const Color(0xFFDB5A25),
                      onTap: _busy ? null : _chooseSubject,
                    ),
                    const SizedBox(height: 10),
                    _PracticeActionCard(
                      icon: Icons.assignment_outlined,
                      title: 'Timed mock exam',
                      subtitle:
                          'Practise with a countdown and exam-style review.',
                      accent: const Color(0xFF7652A5),
                      onTap: _busy ? null : _openMockSetup,
                    ),
                  ],
                  if (_busy) ...[
                    const SizedBox(height: 16),
                    const Center(child: CircularProgressIndicator()),
                  ],
                ],
              );
            },
          ),
        ),
      );
}

class _PracticeActionCard extends StatelessWidget {
  const _PracticeActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.accent,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color accent;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Card(
        child: ListTile(
          onTap: onTap,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 15, vertical: 7),
          leading: CircleAvatar(
            backgroundColor: accent.withValues(alpha: 0.12),
            child: Icon(icon, color: accent),
          ),
          title:
              Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Text(subtitle),
          ),
          trailing: const Icon(Icons.chevron_right_rounded),
        ),
      );
}
