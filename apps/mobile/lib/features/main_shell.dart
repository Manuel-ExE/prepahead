import 'package:flutter/material.dart';

import '../app_palette.dart';
import '../data/analytics_service.dart';
import '../data/gamification_service.dart';
import '../data/study_repository.dart';
import '../models/motivation.dart';
import '../models/student_progress.dart';
import 'analytics_screen.dart';
import 'history_screen.dart';
import 'home_screen.dart';
import 'settings_screen.dart';
import 'weak_areas_screen.dart';

/// Main navigation shell: Home, Analytics, Weak Areas, History, Profile.
/// Practice and Pomodoro stay reachable from Home, which keeps the existing
/// flows untouched.
class MainShell extends StatefulWidget {
  const MainShell({
    super.key,
    required this.repository,
    this.leaderboardService,
  });

  final StudyRepository repository;
  final dynamic leaderboardService;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final pages = [
      _HomeTab(
        repository: widget.repository,
        leaderboardService: widget.leaderboardService,
      ),
      AnalyticsScreen(repository: widget.repository),
      WeakAreasScreen(repository: widget.repository),
      HistoryScreen(repository: widget.repository),
      SettingsScreen(
        repository: widget.repository,
        service: widget.leaderboardService,
      ),
    ];
    return Scaffold(
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_rounded), label: 'Home'),
          NavigationDestination(
            icon: Icon(Icons.bar_chart_rounded),
            label: 'Analytics',
          ),
          NavigationDestination(
            icon: Icon(Icons.track_changes_rounded),
            label: 'Weak areas',
          ),
          NavigationDestination(
            icon: Icon(Icons.history_rounded),
            label: 'History',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_rounded),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

class _HomeTab extends StatelessWidget {
  const _HomeTab({required this.repository, this.leaderboardService});

  final StudyRepository repository;
  final dynamic leaderboardService;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<StudentProfile>(
      future: repository.loadStudentProfile(),
      builder: (context, snapshot) {
        final name = (snapshot.data?.name ?? '').trim();
        final greeting =
            name.isEmpty
                ? MotivationalFeedback.greeting('scholar', DateTime.now())
                : MotivationalFeedback.greeting(name, DateTime.now());
        return Column(
          children: [
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        greeting,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                          color: AppPalette.ink,
                        ),
                      ),
                    ),
                    const Icon(
                      Icons.waving_hand_rounded,
                      color: AppPalette.spruce,
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: PrepAheadHome(
                repository: repository,
                leaderboardService: leaderboardService,
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Exposed for tests and the analytics tab header.
class ShellAnalytics {
  ShellAnalytics(this.repository);
  final StudyRepository repository;
  AnalyticsService get analytics => AnalyticsService(repository.database);
  GamificationService get gamification =>
      GamificationService(repository.database);
}
