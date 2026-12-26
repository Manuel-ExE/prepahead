import 'dart:async';

import 'package:flutter/material.dart';

import '../app_palette.dart';
import '../data/achievements_repository.dart';
import '../data/cloud_sync_service.dart';
import '../data/firestore_leaderboard_service.dart';
import '../data/offline_policy.dart';
import '../data/pomodoro_repository.dart';
import '../data/revision_repository.dart';
import '../data/study_dashboard_repository.dart';
import '../data/study_repository.dart';
import '../data/study_tools_repository.dart';
import '../models/achievements.dart';
import '../models/pomodoro.dart';
import '../models/study_models.dart';
import '../models/student_progress.dart';
import 'achievements.dart';
import 'coverage_screen.dart';
import 'leaderboard_screen.dart';
import 'mock_exam_screen.dart';
import 'mock_setup_screen.dart';
import 'practice_session_screen.dart';
import 'revision_screen.dart';
import 'session_review_screen.dart';
import 'student_goals_screen.dart';
import 'study_dashboard.dart';
import 'study_session_setup_screen.dart';
import 'subject_picker_screen.dart';
import 'settings_screen.dart';
import 'bookmarks_screen.dart';
import 'flashcard_review_screen.dart';
import '../widgets/playful_ui.dart';

class PrepAheadHome extends StatefulWidget {
  const PrepAheadHome({
    super.key,
    required this.repository,
    this.leaderboardService,
    this.onBookmarks,
    this.onFlashcards,
  });
  final StudyRepository repository;
  final FirestoreLeaderboardService? leaderboardService;
  final Future<void> Function()? onBookmarks;
  final Future<void> Function()? onFlashcards;

  @override
  State<PrepAheadHome> createState() => _PrepAheadHomeState();
}

class _PrepAheadHomeState extends State<PrepAheadHome> {
  late Future<_HomeState> _state;
  final ScrollController _homeScrollController = ScrollController();
  bool _starting = false;

  /// Achievement ids already shown in an unlock notice, so a notice is only
  /// ever raised once per award.
  final Set<String> _announcedAchievements = <String>{};

  /// Reuses the existing repositories to assemble the Study Dashboard summary.
  /// The summary is loaded once per Home refresh, never during a widget build.
  late final StudyDashboardRepository _dashboardRepository;

  /// Evaluates permanent achievements from the same repositories, once per
  /// Home refresh. Never runs during a widget build.
  late final AchievementsRepository _achievementsRepository;

  /// Reads focused study-time totals for the Pomodoro summary card.
  late final PomodoroRepository _pomodoroRepository;

  @override
  void initState() {
    super.initState();
    _dashboardRepository = StudyDashboardRepository(
      widget.repository.database,
      studies: widget.repository,
    );
    _achievementsRepository = AchievementsRepository(
      widget.repository.database,
      studies: widget.repository,
    );
    _pomodoroRepository = PomodoroRepository(widget.repository.database);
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
    unawaited(_announceNewAchievements(_state));
  }

  /// Shows the restrained unlock notice once a refresh resolves. De-duplicated
  /// per set of newly unlocked ids, so repeated frames or refreshes never
  /// re-announce an award.
  Future<void> _announceNewAchievements(Future<_HomeState> state) async {
    final _HomeState home;
    try {
      home = await state;
    } on Object {
      return;
    }
    final AchievementsSummary summary;
    try {
      summary = await home.achievements;
    } on Object {
      return;
    }
    final fresh = summary.newlyUnlocked;
    if (fresh.isEmpty) return;
    final ids = {for (final achievement in fresh) achievement.id};
    if (ids.every(_announcedAchievements.contains)) return;
    _announcedAchievements.addAll(ids);
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) showAchievementUnlockedNotice(context, fresh);
    });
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
      widget.repository.availableQuestionCount(),
      widget.repository.findActiveSessions(),
      widget.repository.availableSubjects(),
      widget.repository.loadStudentGoals(),
      widget.repository.loadTopicConfidence(),
    ]);
    final progress = widget.repository.loadStudyProgress();
    final weakTopics = widget.repository.topicPerformance();
    final dashboard = _dashboardRepository.loadSummary();
    final focusSummary = _pomodoroRepository.summary();
    // Evaluated after the dashboard so the mastery snapshot this reads is the
    // one the dashboard just rebuilt, and reusing the same progress future so
    // study progress is computed only once.
    final achievements = dashboard.then((_) async {
      final resolved = await progress;
      return _achievementsRepository.evaluate(progress: resolved);
    });
    unawaited(_syncLeaderboardWhenReady(progress));
    return _HomeState(
      questionCount: values[0] as int,
      activeSessions: values[1] as List<SessionSnapshot>,
      subjectCount: (values[2] as List<SubjectInfo>).length,
      weakTopics: weakTopics,
      dashboard: dashboard,
      achievements: achievements,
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
      focusSummary: focusSummary,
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
    PomodoroLaunch? pomodoroLaunch,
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
                subjectIds: pomodoroLaunch?.normalizedSubjectIds,
                questionLimit: pomodoroLaunch?.questionLimit ?? 10,
                pomodoroConfig: pomodoroLaunch?.config,
              );
      // Remember the chosen rhythm so the timer can restore it exactly after a
      // restart, including long-break length and the long-break cadence.
      if (!resume && pomodoroLaunch != null && session != null) {
        await PomodoroRepository(
          widget.repository.database,
        ).saveConfig(pomodoroLaunch.config);
      }
      if (session == null || !mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder:
              (_) =>
                  session.requiresReviewBeforeScoredResume
                      ? SessionReviewScreen(
                        repository: widget.repository,
                        sessionId: session.id,
                      )
                      : session.mode == SessionMode.timedMock
                      ? MockExamScreen(
                        repository: widget.repository,
                        sessionId: session.id,
                        durationSeconds:
                            session.deadlineAt == null
                                ? 1200
                                : session.deadlineAt!
                                    .difference(DateTime.now())
                                    .inSeconds
                                    .clamp(1, 86400),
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

  /// Lets the student release a stuck or unwanted active session so it stops
  /// blocking new practice and mock exams. Confirmed first, and answers stay in
  /// History.
  Future<void> _abandonActive() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (dialogContext) => AlertDialog(
            title: const Text('Abandon current session?'),
            content: const Text(
              'Your answers are kept in History, but the session will no '
              'longer block new practice or mock exams.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Keep going'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: const Text('Abandon'),
              ),
            ],
          ),
    );
    if (confirmed != true) return;
    setState(() => _starting = true);
    try {
      final active = await widget.repository.findActiveSessions();
      for (final session in active) {
        await widget.repository.abandonSession(session.id);
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not abandon the session: $error')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _starting = false;
          _refresh();
        });
      }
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
    final launch = await Navigator.of(context).push<PomodoroLaunch>(
      MaterialPageRoute(
        builder: (_) => StudySessionSetupScreen(repository: widget.repository),
      ),
    );
    if (launch != null && mounted) {
      await _start(resume: false, pomodoroLaunch: launch);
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

  Future<void> _openBookmarks() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => BookmarksScreen(repository: widget.repository),
      ),
    );
    if (mounted) {
      setState(_refresh);
    }
  }

  Future<void> _openFlashcards() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder:
            (_) => FlashcardReviewScreen(
              tools: StudyToolsRepository(
                widget.repository.database,
                onCloudDataChanged: widget.repository.markCloudDataChanged,
              ),
            ),
      ),
    );
    if (mounted) {
      setState(_refresh);
    }
  }

  /// Opens the existing smart-revision screen. No separate Revision tab is
  /// introduced — the dashboard's recommended-focus and revision actions are
  /// the only entry points from Home.
  Future<void> _openRevision() async {
    final activeSessions = await widget.repository.findActiveSessions();
    if (!mounted) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder:
            (_) => RevisionScreen(
              studies: widget.repository,
              revision: RevisionRepository(widget.repository.database),
              canStartSession: activeSessions.isEmpty,
            ),
      ),
    );
    if (mounted) {
      setState(_refresh);
    }
  }

  /// Practises a single recommended weak topic, reusing the existing
  /// weak-topic session launcher.
  Future<void> _practiseTopic(String subjectId, String topic) async {
    if (_starting) return;
    await _practiseWeakTopics([
      TopicStat(topic: topic, subjectId: subjectId, attempted: 0, correct: 0),
    ]);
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

  @override
  Widget build(BuildContext context) => Scaffold(
    bottomNavigationBar: _HomeBottomMenu(
      onHome: _returnToHomeTop,
      onBrowse: _chooseSubject,
      onMockExam: _openMockSetup,
      onCoverage: _openCoverageFromMenu,
      onGoals: _openGoals,
      onBookmarks: widget.onBookmarks ?? _openBookmarks,
      onFlashcards: widget.onFlashcards ?? _openFlashcards,
      onSettings: _openSettings,
    ),
    body: PlayfulBackground(
      child: SafeArea(
        child: FutureBuilder<_HomeState>(
          future: _state,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(
                child: Text(
                  'Could not open your study data. ${snapshot.error}',
                ),
              );
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final home = snapshot.data!;
            final activeSessions = home.activeSessions;
            return RefreshIndicator(
              onRefresh: () async {
                setState(() {
                  _refresh();
                });
                try {
                  await _state;
                } catch (_) {
                  // FutureBuilder renders the refresh error in the page.
                }
              },
              child: ListView(
                controller: _homeScrollController,
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
                children: [
                  AnimatedEntrance(
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      runSpacing: 4,
                      children: [
                        const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'PrepAhead',
                                    style: TextStyle(
                                      fontFamily: 'GreatVibes',
                                      fontSize: 31,
                                      height: 1,
                                      color: AppPalette.ink,
                                    ),
                                  ),
                                  SizedBox(height: 5),
                                  Text(
                                    'JAMB UTME PREP · OFFLINE',
                                    style: AppType.overline,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (AppFeatures.online)
                              IconButton(
                                tooltip: 'Weekly leaderboard',
                                onPressed: _openLeaderboard,
                                icon: const Icon(Icons.emoji_events_outlined),
                              ),
                            IconButton(
                              tooltip: 'My JAMB goals',
                              onPressed: _openGoals,
                              icon: const Icon(Icons.person_outline_rounded),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  const AnimatedEntrance(
                    delay: Duration(milliseconds: 80),
                    child: Text(
                      'Ready for your next study session?',
                      style: TextStyle(
                        fontSize: 29,
                        height: 1.12,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -1,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const AnimatedEntrance(
                    delay: Duration(milliseconds: 130),
                    child: Text(
                      'Choose what you want to practise today.',
                      style: TextStyle(
                        fontSize: 15,
                        color: AppPalette.mutedInk,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  for (final active in activeSessions) ...[
                    _ContinueCard(
                      onTap:
                          _starting
                              ? null
                              : () =>
                                  _start(resume: true, sessionId: active.id),
                      title:
                          active.requiresReviewBeforeScoredResume
                              ? 'Review saved answers'
                              : active.mode == SessionMode.timedMock
                              ? 'Continue timed exam'
                              : active.hasPomodoro
                              ? 'Continue ${active.pomodoroFocusSeconds == 3000 ? 'long' : 'short'} study'
                              : 'Continue practice',
                      current: active.currentIndex + 1,
                      total: active.questions.length,
                      busy: _starting,
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (activeSessions.isNotEmpty) ...[
                    Text(
                      activeSessions.any(
                            (session) =>
                                session.requiresReviewBeforeScoredResume,
                          )
                          ? 'Review saved answers or abandon the existing '
                              'session before starting another.'
                          : 'Resume or finish an existing session before '
                              'starting another.',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppPalette.mutedInk,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: _starting ? null : _abandonActive,
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          size: 18,
                        ),
                        label: const Text('Abandon current session'),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  _ExamGoalCard(goals: home.goals, onTap: _openGoals),
                  const SizedBox(height: 11),
                  FutureBuilder<StudyProgress>(
                    future: home.progress,
                    builder: (context, snapshot) {
                      if (snapshot.hasData) {
                        return _StudyMomentumCard(progress: snapshot.data!);
                      }
                      return _StudyProgressLoadingCard(
                        message:
                            snapshot.hasError
                                ? 'Progress is temporarily unavailable.'
                                : 'Loading your study progress…',
                      );
                    },
                  ),
                  const SizedBox(height: 11),
                  FutureBuilder<StudyDashboardSummary>(
                    future: home.dashboard,
                    builder: (context, snapshot) {
                      if (snapshot.hasData) {
                        return StudyDashboard(
                          summary: snapshot.data!,
                          busy: _starting,
                          onOpenRevision: _openRevision,
                          onOpenFlashcards:
                              widget.onFlashcards ?? _openFlashcards,
                          onOpenBookmarks: widget.onBookmarks ?? _openBookmarks,
                          onPractiseTopic: _practiseTopic,
                        );
                      }
                      if (snapshot.hasError) {
                        return const SizedBox.shrink();
                      }
                      return const _DashboardLoadingCard();
                    },
                  ),
                  const SizedBox(height: 11),
                  FutureBuilder<AchievementsSummary>(
                    future: home.achievements,
                    builder: (context, snapshot) {
                      if (snapshot.hasData) {
                        return AchievementsCard(summary: snapshot.data!);
                      }
                      if (snapshot.hasError) {
                        return const SizedBox.shrink();
                      }
                      return const _AchievementsLoadingCard();
                    },
                  ),
                  const SizedBox(height: 11),
                  if (AppFeatures.online) ...[
                    _LeaderboardShortcutCard(
                      onlineReady: widget.leaderboardService != null,
                      onTap: _openLeaderboard,
                    ),
                    const SizedBox(height: 11),
                  ],
                  _TopicChecklistPreviewCard(
                    confident: home.confidentTopics,
                    needsWork: home.needsWorkTopics,
                    onTap:
                        () => _openCoverage(
                          canStartSession: activeSessions.isEmpty,
                        ),
                  ),
                  const SizedBox(height: 20),
                  FutureBuilder<PomodoroFocusSummary>(
                    future: home.focusSummary,
                    builder: (context, snapshot) {
                      if (snapshot.hasError) return const SizedBox.shrink();
                      return _PomodoroSummaryCard(
                        summary: snapshot.data ?? PomodoroFocusSummary.empty,
                      );
                    },
                  ),
                  const SizedBox(height: 11),
                  _MixedPracticeCard(
                    onTap:
                        _starting || activeSessions.isNotEmpty
                            ? null
                            : _chooseStudyRhythm,
                    busy: _starting,
                  ),
                  const SizedBox(height: 11),
                  _MockExamCard(
                    onTap:
                        _starting || activeSessions.isNotEmpty
                            ? null
                            : _openMockSetup,
                    busy: _starting,
                  ),
                  FutureBuilder<List<TopicStat>>(
                    future: home.weakTopics,
                    builder: (context, snapshot) {
                      final weakTopics =
                          snapshot.data
                              ?.where((stat) => stat.isWeak)
                              .take(3)
                              .toList() ??
                          const <TopicStat>[];
                      if (weakTopics.isEmpty) {
                        return const SizedBox.shrink();
                      }
                      return Padding(
                        padding: const EdgeInsets.only(top: 11),
                        child: _WeakTopicsCard(
                          onTap:
                              _starting || activeSessions.isNotEmpty
                                  ? null
                                  : () => _practiseWeakTopics(weakTopics),
                          busy: _starting,
                          topics: [
                            for (final stat in weakTopics)
                              '${displaySubjectName(stat.subjectId)} · ${stat.topic}',
                          ],
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 11),
                  _SubjectBrowseCard(
                    onTap:
                        _starting || activeSessions.isNotEmpty
                            ? null
                            : _chooseSubject,
                    busy: _starting,
                  ),
                  const SizedBox(height: 11),
                  _CoverageCard(
                    onTap:
                        () => _openCoverage(
                          canStartSession: activeSessions.isEmpty,
                        ),
                  ),
                  const SizedBox(height: 22),
                  Text(
                    'Available offline',
                    style: Theme.of(
                      context,
                    ).textTheme.titleLarge?.copyWith(fontSize: 18),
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
    ),
  );
}

class _HomeBottomMenu extends StatefulWidget {
  const _HomeBottomMenu({
    required this.onHome,
    required this.onBrowse,
    required this.onMockExam,
    required this.onCoverage,
    required this.onGoals,
    required this.onBookmarks,
    required this.onFlashcards,
    required this.onSettings,
  });

  final Future<void> Function() onHome;
  final Future<void> Function() onBrowse;
  final Future<void> Function() onMockExam;
  final Future<void> Function() onCoverage;
  final Future<void> Function() onGoals;
  final Future<void> Function() onBookmarks;
  final Future<void> Function() onFlashcards;
  final Future<void> Function() onSettings;

  @override
  State<_HomeBottomMenu> createState() => _HomeBottomMenuState();
}

class _HomeBottomMenuState extends State<_HomeBottomMenu> {
  int _selectedIndex = 0;

  Future<void> _activate(int index, Future<void> Function() action) async {
    setState(() => _selectedIndex = index);
    try {
      await action();
    } finally {
      if (mounted) setState(() => _selectedIndex = 0);
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    minimum: const EdgeInsets.fromLTRB(14, 0, 14, 8),
    child: Container(
      height: 58,
      decoration: BoxDecoration(
        color: AppPalette.ink,
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: AppPalette.ink.withValues(alpha: 0.18),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final menuButtons = <Widget>[
            _MenuIconButton(
              tooltip: 'Home',
              icon: Icons.home_outlined,
              selected: _selectedIndex == 0,
              onPressed: () => unawaited(_activate(0, widget.onHome)),
            ),
            _MenuIconButton(
              tooltip: 'Browse subjects',
              icon: Icons.search_rounded,
              selected: _selectedIndex == 1,
              onPressed: () => unawaited(_activate(1, widget.onBrowse)),
            ),
            _MenuIconButton(
              tooltip: 'Mock exam',
              icon: Icons.event_note_outlined,
              selected: _selectedIndex == 2,
              onPressed: () => unawaited(_activate(2, widget.onMockExam)),
            ),
            _MenuIconButton(
              tooltip: 'Syllabus coverage',
              icon: Icons.checklist_rounded,
              selected: _selectedIndex == 3,
              onPressed: () => unawaited(_activate(3, widget.onCoverage)),
            ),
            _MenuIconButton(
              tooltip: 'My goals',
              icon: Icons.person_outline_rounded,
              selected: _selectedIndex == 4,
              onPressed: () => unawaited(_activate(4, widget.onGoals)),
            ),
            _MenuIconButton(
              tooltip: 'Bookmarks',
              icon: Icons.bookmark_border_rounded,
              selected: _selectedIndex == 5,
              onPressed: () => unawaited(_activate(5, widget.onBookmarks)),
            ),
            _MenuIconButton(
              tooltip: 'Flashcards',
              icon: Icons.style_rounded,
              selected: _selectedIndex == 6,
              onPressed: () => unawaited(_activate(6, widget.onFlashcards)),
            ),
            _MenuIconButton(
              tooltip: 'Settings',
              icon: Icons.settings_outlined,
              selected: _selectedIndex == 7,
              onPressed: () => unawaited(_activate(7, widget.onSettings)),
            ),
          ];
          if (constraints.maxWidth < menuButtons.length * 48) {
            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(mainAxisSize: MainAxisSize.min, children: menuButtons),
            );
          }
          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: menuButtons,
          );
        },
      ),
    ),
  );
}

class _MenuIconButton extends StatelessWidget {
  const _MenuIconButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    required this.selected,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final duration =
        MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 180);
    return SizedBox(
      width: 48,
      height: 48,
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        padding: EdgeInsets.zero,
        icon: AnimatedScale(
          scale: selected ? 1.08 : 1,
          duration: duration,
          curve: Curves.easeOutBack,
          child: AnimatedContainer(
            duration: duration,
            curve: Curves.easeOutCubic,
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: selected ? AppPalette.pinkTint : Colors.transparent,
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(
              icon,
              size: 21,
              color: selected ? AppPalette.pinkInk : Colors.white,
            ),
          ),
        ),
        style: IconButton.styleFrom(
          padding: EdgeInsets.zero,
          shape: const CircleBorder(),
          minimumSize: const Size(48, 48),
          maximumSize: const Size(48, 48),
        ),
      ),
    );
  }
}

class _HomeState {
  const _HomeState({
    required this.questionCount,
    required this.activeSessions,
    required this.subjectCount,
    required this.weakTopics,
    required this.dashboard,
    required this.achievements,
    required this.goals,
    required this.progress,
    required this.confidentTopics,
    required this.needsWorkTopics,
    required this.focusSummary,
  });

  final int questionCount;
  final List<SessionSnapshot> activeSessions;
  final int subjectCount;
  final Future<List<TopicStat>> weakTopics;
  final Future<StudyDashboardSummary> dashboard;
  final Future<AchievementsSummary> achievements;
  final StudentGoals goals;
  final Future<StudyProgress> progress;
  final int confidentTopics;
  final int needsWorkTopics;
  final Future<PomodoroFocusSummary> focusSummary;
}

/// Placeholder shown while the Study Dashboard summary loads. The summary is
/// assembled once by [_PrepAheadHomeState._loadHomeState], not on every frame.
class _DashboardLoadingCard extends StatelessWidget {
  const _DashboardLoadingCard();

  @override
  Widget build(BuildContext context) => const Card(
    child: Padding(
      padding: EdgeInsets.all(16),
      child: Row(
        children: [
          Icon(Icons.insights_rounded, color: AppPalette.oliveInk),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Building your study dashboard…',
              style: TextStyle(fontSize: 13, color: AppPalette.mutedInk),
            ),
          ),
          SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ],
      ),
    ),
  );
}

/// Placeholder shown while achievements are evaluated, mirroring the dashboard
/// loading card. Evaluated once by [_PrepAheadHomeState._loadHomeState].
class _AchievementsLoadingCard extends StatelessWidget {
  const _AchievementsLoadingCard();

  @override
  Widget build(BuildContext context) => const Card(
    child: Padding(
      padding: EdgeInsets.all(16),
      child: Row(
        children: [
          Icon(Icons.emoji_events_rounded, color: AppPalette.oliveInk),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Checking your achievements…',
              style: TextStyle(fontSize: 13, color: AppPalette.mutedInk),
            ),
          ),
          SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ],
      ),
    ),
  );
}

class _ExamGoalCard extends StatelessWidget {
  const _ExamGoalCard({required this.goals, required this.onTap});

  final StudentGoals goals;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final date = goals.examDate;
    final days =
        date == null
            ? null
            : DateUtils.dateOnly(
              date,
            ).difference(DateUtils.dateOnly(DateTime.now())).inDays;
    final headline = switch (days) {
      null => 'Set your JAMB date',
      < 0 => 'Your date has passed',
      0 => 'Your exam is today',
      _ => '$days days to go',
    };
    return Card(
      color: AppPalette.orangeTint,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.all(17),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(
                    Icons.event_available_rounded,
                    color: AppPalette.orangeInk,
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'YOUR JAMB COUNTDOWN',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 11,
                        letterSpacing: 1,
                        color: AppPalette.deepBlueAlt,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.edit_rounded,
                    color: AppPalette.orangeInk,
                    size: 17,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                headline,
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.6,
                  color: AppPalette.ink,
                ),
              ),
              if (goals.targetScore != null || goals.schoolChoice != null) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    if (goals.targetScore != null)
                      _GoalPill(
                        icon: Icons.bolt_rounded,
                        label: 'Target ${goals.targetScore}',
                      ),
                    if (goals.schoolChoice != null &&
                        goals.schoolChoice!.isNotEmpty)
                      _GoalPill(
                        icon: Icons.school_rounded,
                        label: goals.schoolChoice!,
                      ),
                  ],
                ),
              ] else ...[
                const SizedBox(height: 3),
                const Text(
                  'Add your target score and school of choice',
                  style: TextStyle(color: AppPalette.deepBlueAlt, fontSize: 13),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _GoalPill extends StatelessWidget {
  const _GoalPill({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(maxWidth: 270),
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.72),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: AppPalette.orangeInk),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );
}

class _StudyProgressLoadingCard extends StatelessWidget {
  const _StudyProgressLoadingCard({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Card(
    color: AppPalette.deepBlue,
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.local_fire_department_rounded,
                color: AppPalette.fadedOrange,
                size: 25,
              ),
              SizedBox(width: 8),
              Text(
                'Your study momentum',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const LinearProgressIndicator(
            value: 0.15,
            minHeight: 7,
            backgroundColor: AppPalette.deepBlueAlt,
            valueColor: AlwaysStoppedAnimation<Color>(AppPalette.fadedOrange),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            style: const TextStyle(color: AppPalette.fadedOrange, fontSize: 12),
          ),
        ],
      ),
    ),
  );
}

class _StudyMomentumCard extends StatelessWidget {
  const _StudyMomentumCard({required this.progress});
  final StudyProgress progress;

  @override
  Widget build(BuildContext context) {
    final nextLevel = ((progress.xp ~/ 100) + 1) * 100;
    final progressInLevel = (progress.xp % 100) / 100;
    final nextStreakReward = progress.nextStreakReward;
    return Card(
      color: AppPalette.deepBlue,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.local_fire_department_rounded,
                  color: AppPalette.fadedOrange,
                  size: 25,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Your study momentum',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                ),
                Text(
                  '${progress.xp} XP',
                  style: const TextStyle(
                    color: AppPalette.fadedOrange,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 16,
              runSpacing: 8,
              children: [
                _MomentumMetric(
                  icon: Icons.local_fire_department_outlined,
                  label:
                      progress.streakDays == 1
                          ? '1 day streak'
                          : '${progress.streakDays} day streak',
                ),
                _MomentumMetric(
                  icon: Icons.task_alt_rounded,
                  label: '${progress.completedSessions} sets finished',
                ),
              ],
            ),
            const SizedBox(height: 11),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: progressInLevel,
                minHeight: 7,
                backgroundColor: AppPalette.deepBlueAlt,
                valueColor: const AlwaysStoppedAnimation<Color>(
                  AppPalette.fadedOrange,
                ),
              ),
            ),
            const SizedBox(height: 5),
            Text(
              '${nextLevel - progress.xp} XP to your next level',
              style: const TextStyle(color: AppPalette.outline, fontSize: 13),
            ),
            const SizedBox(height: 4),
            const Text(
              'Earn XP with correct answers, finished sets and topics you understand.',
              style: TextStyle(color: AppPalette.outline, fontSize: 13),
            ),
            if (progress.bestStreakDays > 0) ...[
              const SizedBox(height: 5),
              Text(
                'Personal best: ${progress.bestStreakDays} days · '
                '${progress.streakBonusXp} reward XP earned',
                style: const TextStyle(
                  color: AppPalette.fadedOrange,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
            if (nextStreakReward != null) ...[
              const SizedBox(height: 11),
              Row(
                children: [
                  const Icon(
                    Icons.card_giftcard_rounded,
                    size: 16,
                    color: AppPalette.fadedOrange,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Next: ${nextStreakReward.title} · '
                      '+${nextStreakReward.bonusXp} XP at '
                      '${nextStreakReward.daysRequired} days',
                      style: const TextStyle(
                        color: AppPalette.orangeTint,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value:
                      (progress.bestStreakDays / nextStreakReward.daysRequired)
                          .clamp(0.0, 1.0)
                          .toDouble(),
                  minHeight: 5,
                  backgroundColor: AppPalette.deepBlueAlt,
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    AppPalette.fadedOrange,
                  ),
                ),
              ),
            ] else ...[
              const SizedBox(height: 8),
              const Text(
                'You have unlocked every streak reward. Keep your best alive!',
                style: TextStyle(
                  color: AppPalette.fadedOrange,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _LeaderboardShortcutCard extends StatelessWidget {
  const _LeaderboardShortcutCard({
    required this.onlineReady,
    required this.onTap,
  });

  final bool onlineReady;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    color: AppPalette.pinkTint,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            const CircleAvatar(
              backgroundColor: AppPalette.surface,
              child: Icon(
                Icons.emoji_events_rounded,
                color: AppPalette.pinkInk,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Weekly leaderboard',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    onlineReady
                        ? 'See student standings · join only if you choose'
                        : 'Firebase setup needed to compare scores online',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppPalette.mutedInk,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded),
          ],
        ),
      ),
    ),
  );
}

class _MomentumMetric extends StatelessWidget {
  const _MomentumMetric({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, color: AppPalette.outline, size: 15),
      const SizedBox(width: 5),
      Flexible(
        child: Text(
          label,
          style: const TextStyle(color: AppPalette.orangeTint, fontSize: 13),
        ),
      ),
    ],
  );
}

class _TopicChecklistPreviewCard extends StatelessWidget {
  const _TopicChecklistPreviewCard({
    required this.confident,
    required this.needsWork,
    required this.onTap,
  });

  final int confident;
  final int needsWork;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            const CircleAvatar(
              backgroundColor: AppPalette.orangeTint,
              child: Icon(Icons.checklist_rounded, color: AppPalette.orangeInk),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'My topic checklist',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '$confident understood · $needsWork to revisit',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppPalette.mutedInk,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded),
          ],
        ),
      ),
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
              backgroundColor: AppPalette.oliveTint,
              child: Icon(Icons.play_arrow_rounded, color: AppPalette.oliveInk),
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
                      color: AppPalette.mutedInk,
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

/// Daily focused study-time summary. Only completed focus blocks are counted,
/// so break time never inflates the total.
class _PomodoroSummaryCard extends StatelessWidget {
  const _PomodoroSummaryCard({required this.summary});

  final PomodoroFocusSummary summary;

  static String _format(int minutes) {
    if (minutes <= 0) return '0m';
    final hours = minutes ~/ 60;
    final mins = minutes % 60;
    if (hours == 0) return '${mins}m';
    if (mins == 0) return '${hours}h';
    return '${hours}h ${mins}m';
  }

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.timer_rounded, color: AppPalette.oliveInk),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Focused study time',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _FocusStat(label: 'Today', value: _format(summary.todayMinutes)),
              _FocusStat(
                label: 'Last 7 days',
                value: _format(summary.windowMinutes),
              ),
            ],
          ),
          if (!summary.hasHistory) ...[
            const SizedBox(height: 8),
            const Text(
              'Finish a Pomodoro focus block and your focused time shows up here.',
              style: TextStyle(fontSize: 12, color: AppPalette.mutedInk),
            ),
          ],
        ],
      ),
    ),
  );
}

class _FocusStat extends StatelessWidget {
  const _FocusStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            color: AppPalette.oliveInk,
          ),
        ),
        Text(
          label,
          style: const TextStyle(fontSize: 12, color: AppPalette.mutedInk),
        ),
      ],
    ),
  );
}

class _MixedPracticeCard extends StatelessWidget {
  const _MixedPracticeCard({required this.onTap, required this.busy});
  final VoidCallback? onTap;
  final bool busy;

  @override
  Widget build(BuildContext context) => Card(
    color: AppPalette.oliveInk,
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
                    'Pomodoro study',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(height: 5),
                  Text(
                    'Choose a short or long focus block with guided breaks',
                    style: TextStyle(color: AppPalette.oliveTint, fontSize: 13),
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
    color: AppPalette.ink,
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
                    style: TextStyle(color: AppPalette.softSlate, fontSize: 13),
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
    color: AppPalette.orangeTint,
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
                color: AppPalette.oliveInk,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Practise your weak topics',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    topics.join(' · '),
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppPalette.oliveInk,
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
              const Icon(
                Icons.chevron_right_rounded,
                color: AppPalette.oliveInk,
              ),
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
              backgroundColor: AppPalette.blueTint,
              child: Icon(Icons.search_rounded, color: AppPalette.oliveInk),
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
                    style: TextStyle(fontSize: 12, color: AppPalette.mutedInk),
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
              backgroundColor: AppPalette.blueTint,
              child: Icon(
                Icons.fact_check_outlined,
                color: AppPalette.oliveInk,
              ),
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
                    style: TextStyle(fontSize: 12, color: AppPalette.mutedInk),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.download_done_rounded,
                color: AppPalette.oliveInk,
                size: 22,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  '$questionCount demo questions across $subjectCount subjects',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.only(left: 34, top: 6),
            child: Text(
              'Available offline',
              style: TextStyle(fontSize: 13, color: AppPalette.mutedInk),
            ),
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
      color: AppPalette.orangeTint,
      borderRadius: BorderRadius.circular(15),
    ),
    child: const Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.info_outline_rounded, color: AppPalette.oliveInk, size: 19),
        SizedBox(width: 9),
        Expanded(
          child: Text(
            'Original demonstration questions only — not official JAMB past questions.',
            style: TextStyle(
              color: AppPalette.oliveInk,
              height: 1.35,
              fontSize: 12,
            ),
          ),
        ),
      ],
    ),
  );
}
