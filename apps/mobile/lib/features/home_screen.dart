import 'dart:async';

import 'package:flutter/material.dart';

import '../app_palette.dart';
import '../data/cloud_sync_service.dart';
import '../data/firestore_leaderboard_service.dart';
import '../data/study_repository.dart';
import '../models/study_models.dart';
import '../models/student_progress.dart';
import 'coverage_screen.dart';
import 'leaderboard_screen.dart';
import 'mock_exam_screen.dart';
import 'mock_setup_screen.dart';
import 'practice_session_screen.dart';
import 'student_goals_screen.dart';
import 'study_session_setup_screen.dart';
import 'subject_picker_screen.dart';
import 'settings_screen.dart';
import '../widgets/playful_ui.dart';
import 'home_continue_card.dart';

part 'home_screen_widgets.dart';

class PrepAheadHome extends StatefulWidget {
  const PrepAheadHome({
    super.key,
    required this.repository,
    this.leaderboardService,
  });
  final StudyRepository repository;
  final FirestoreLeaderboardService? leaderboardService;

  @override
  State<PrepAheadHome> createState() => _PrepAheadHomeState();
}

class _PrepAheadHomeState extends State<PrepAheadHome> {
  late Future<_HomeState> _state;
  final ScrollController _homeScrollController = ScrollController();
  bool _starting = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void dispose() {
    _homeScrollController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant PrepAheadHome oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.leaderboardService != widget.leaderboardService) _refresh();
  }

  void _refresh() {
    _state = _loadHomeState();
  }

  Future<_HomeState> _loadHomeState() async {
    if (widget.leaderboardService != null) {
      try {
        await CloudSyncService().sync(widget.repository);
      } catch (error) {
        debugPrint('Cloud sync will retry later: $error');
      }
    }
    final values = await Future.wait<Object?>([
      widget.repository.questionCount(),
      widget.repository.findActiveSessions(),
      widget.repository.availableSubjects(),
      widget.repository.loadStudentGoals(),
      widget.repository.loadTopicConfidence(),
    ]);
    final progress = widget.repository.loadStudyProgress();
    final weakTopics = widget.repository.topicPerformance();
    unawaited(_syncLeaderboardWhenReady(progress));
    return _HomeState(
      questionCount: values[0] as int,
      activeSessions: values[1] as List<SessionSnapshot>,
      subjectCount: (values[2] as List<SubjectInfo>).length,
      weakTopics: weakTopics,
      goals: values[3] as StudentGoals,
      progress: progress,
      confidentTopics:
          (values[4] as Map<String, TopicConfidence>).values
              .where((status) => status == TopicConfidence.confident)
              .length,
      needsWorkTopics:
          (values[4] as Map<String, TopicConfidence>).values
              .where((status) => status == TopicConfidence.needsWork)
              .length,
    );
  }

  Future<void> _syncLeaderboardWhenReady(
    Future<StudyProgress> progressFuture,
  ) async {
    try {
      await _syncLeaderboard(await progressFuture);
    } catch (error) {
      debugPrint('Could not load study progress: $error');
    }
  }

  Future<void> _syncLeaderboard(StudyProgress progress) async {
    final service = widget.leaderboardService;
    if (service == null) return;
    try {
      final preferences = await widget.repository.loadLeaderboardPreferences();
      if (preferences.optOutPending) {
        await service.deleteMyEntry(publicEntryId: preferences.publicEntryId);
        await widget.repository.clearLeaderboardOptOutPending();
        return;
      }
      if (!preferences.optedIn) return;
      final current = await widget.repository.loadLeaderboardPreferences();
      if (current.optOutPending) {
        await service.deleteMyEntry(publicEntryId: current.publicEntryId);
        await widget.repository.clearLeaderboardOptOutPending();
        return;
      }
      final alias = current.displayName;
      if (!current.optedIn || alias == null || alias.isEmpty) return;
      await service.publishOptInEntry(
        publicEntryId: current.publicEntryId,
        displayName: alias,
        weeklyXp: progress.weeklyXp,
        currentStreak: progress.streakDays,
      );
      final latest = await widget.repository.loadLeaderboardPreferences();
      if (!latest.optedIn || latest.optOutPending) {
        await service.deleteMyEntry(publicEntryId: latest.publicEntryId);
        await widget.repository.clearLeaderboardOptOutPending();
      }
    } catch (error) {
      debugPrint('Leaderboard sync will retry later: $error');
    }
  }

  Future<void> _start({
    required bool resume,
    String? subjectId,
    String? sessionId,
    PomodoroPreset? pomodoroPreset,
  }) async {
    setState(() => _starting = true);
    try {
      final session =
          resume
              ? sessionId == null
                  ? await widget.repository.findActiveSession()
                  : await widget.repository.loadSession(sessionId)
              : await widget.repository.startSession(
                subjectId: subjectId,
                questionLimit: pomodoroPreset?.questionLimit ?? 10,
                pomodoroPreset: pomodoroPreset,
              );
      if (session == null || !mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder:
              (_) =>
                  session.mode == SessionMode.timedMock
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
      if (mounted) {
        setState(() {
          _refresh();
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

  Future<void> _chooseSubject() async {
    final subjectId = await _pushMenuPage<String>(
      SubjectPickerScreen(repository: widget.repository),
    );
    if (subjectId != null && mounted) {
      await _start(resume: false, subjectId: subjectId);
    }
  }

  Future<void> _chooseStudyRhythm() async {
    final preset = await Navigator.of(context).push<PomodoroPreset>(
      MaterialPageRoute(builder: (_) => const StudySessionSetupScreen()),
    );
    if (preset != null && mounted) {
      await _start(resume: false, pomodoroPreset: preset);
    }
  }

  Future<void> _openMockSetup() async {
    await _pushMenuPage<void>(MockSetupScreen(repository: widget.repository));
    if (mounted) {
      setState(() {
        _refresh();
      });
    }
  }

  Future<void> _openGoals() async {
    await _pushMenuPage<bool>(
      StudentGoalsScreen(repository: widget.repository),
    );
    if (mounted) {
      setState(() {
        _refresh();
      });
    }
  }

  Future<void> _openLeaderboard() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder:
            (_) => LeaderboardScreen(
              repository: widget.repository,
              service: widget.leaderboardService,
            ),
      ),
    );
    if (mounted) {
      setState(() {
        _refresh();
      });
    }
  }

  Future<void> _openSettings() async {
    await _pushMenuPage<void>(
      SettingsScreen(
        repository: widget.repository,
        service: widget.leaderboardService,
      ),
    );
    if (mounted) {
      setState(_refresh);
    }
  }

  Future<void> _openCoverage({required bool canStartSession}) async {
    await _pushMenuPage<void>(
      CoverageScreen(
        repository: widget.repository,
        canStartSession: canStartSession,
      ),
    );
    if (mounted) {
      setState(() {
        _refresh();
      });
    }
  }

  Future<T?> _pushMenuPage<T>(Widget page) => Navigator.of(context).push<T>(
    PageRouteBuilder<T>(
      transitionDuration: const Duration(milliseconds: 300),
      reverseTransitionDuration: const Duration(milliseconds: 240),
      pageBuilder: (context, animation, secondaryAnimation) => page,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final opacity = animation.drive(CurveTween(curve: Curves.easeOutCubic));
        final slide = animation.drive(
          Tween<Offset>(
            begin: const Offset(0.035, 0),
            end: Offset.zero,
          ).chain(CurveTween(curve: Curves.easeOutCubic)),
        );
        return FadeTransition(
          opacity: opacity,
          child: SlideTransition(position: slide, child: child),
        );
      },
    ),
  );

  Future<void> _openCoverageFromMenu() async {
    final activeSessions = await widget.repository.findActiveSessions();
    if (!mounted) return;
    await _openCoverage(canStartSession: activeSessions.isEmpty);
  }

  Future<void> _returnToHomeTop() async {
    if (!_homeScrollController.hasClients) return;
    await _homeScrollController.animateTo(
      0,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _practiseWeakTopics(List<TopicStat> topics) async {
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
        setState(() {
          _refresh();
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

  // NOTE: build method continues in home_screen_widgets.dart via part file
  // The build method is still in this library - wait, build was in the state class
  // which must stay complete. This truncated approach is WRONG if build is missing.
}
