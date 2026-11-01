import 'package:flutter/material.dart';

import '../data/firestore_leaderboard_service.dart';
import '../data/study_repository.dart';
import 'account_screen.dart';
import 'analytics_screen.dart';
import 'coverage_screen.dart';
import 'home_screen.dart';
import 'leaderboard_screen.dart';
import 'practice_hub_screen.dart';

class StudentShell extends StatefulWidget {
  const StudentShell({
    super.key,
    required this.repository,
    this.leaderboardService,
  });

  final StudyRepository repository;
  final FirestoreLeaderboardService? leaderboardService;

  @override
  State<StudentShell> createState() => _StudentShellState();
}

class _StudentShellState extends State<StudentShell> {
  static const _destinations = [
    _NavigationDestination('Home', Icons.home_rounded),
    _NavigationDestination('Practice', Icons.edit_note_rounded),
    _NavigationDestination('Analytics', Icons.insights_rounded),
    _NavigationDestination('Syllabus', Icons.menu_book_rounded),
    _NavigationDestination('Leaderboard', Icons.emoji_events_rounded),
    _NavigationDestination('Account', Icons.person_rounded),
  ];

  int _selectedIndex = 0;
  late final List<int> _refreshTokens =
      List<int>.filled(_destinations.length, 0);
  late final List<bool> _visited = List<bool>.generate(
    _destinations.length,
    (index) => index == 0,
  );

  void _select(int index) {
    if (index < 0 || index >= _destinations.length) return;
    setState(() {
      _selectedIndex = index;
      _visited[index] = true;
      _refreshTokens[index]++;
    });
  }

  Widget _tabAt(int index) {
    final repository = widget.repository;
    final service = widget.leaderboardService;
    return switch (index) {
      0 => PrepAheadHome(
          repository: repository,
          leaderboardService: service,
          refreshToken: _refreshTokens[0],
        ),
      1 => PracticeHubScreen(
          repository: repository,
          refreshToken: _refreshTokens[1],
          onBackToHome: () => _select(0),
        ),
      2 => AnalyticsScreen(
          repository: repository,
          refreshToken: _refreshTokens[2],
        ),
      3 => CoverageScreen(
          repository: repository,
          canStartSession: true,
          refreshToken: _refreshTokens[3],
          onBackToHome: () => _select(0),
        ),
      4 => LeaderboardScreen(
          repository: repository,
          service: service,
          refreshToken: _refreshTokens[4],
        ),
      5 => AccountScreen(
          repository: repository,
          leaderboardService: service,
          refreshToken: _refreshTokens[5],
        ),
      _ => const SizedBox.shrink(),
    };
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: IndexedStack(
          index: _selectedIndex,
          children: [
            for (var index = 0; index < _destinations.length; index++)
              _visited[index] ? _tabAt(index) : const SizedBox.shrink(),
          ],
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: _PillNavigationBar(
            destinations: _destinations,
            selectedIndex: _selectedIndex,
            onSelected: _select,
          ),
        ),
      );
}

class _NavigationDestination {
  const _NavigationDestination(this.label, this.icon);

  final String label;
  final IconData icon;
}

class _PillNavigationBar extends StatelessWidget {
  const _PillNavigationBar({
    required this.destinations,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<_NavigationDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(9, 5, 9, 8),
        child: Container(
          height: 66,
          padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0xFFFFFEFC),
            borderRadius: BorderRadius.circular(40),
            border: Border.all(color: const Color(0xFF172A3A), width: 1.5),
            boxShadow: const [
              BoxShadow(
                color: Color(0x1A172A3A),
                blurRadius: 8,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              for (var index = 0; index < destinations.length; index++)
                Expanded(
                  child: _PillNavigationButton(
                    destination: destinations[index],
                    selected: index == selectedIndex,
                    onTap: () => onSelected(index),
                  ),
                ),
            ],
          ),
        ),
      );
}

class _PillNavigationButton extends StatelessWidget {
  const _PillNavigationButton({
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  final _NavigationDestination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: destination.label,
        child: Semantics(
          label: destination.label,
          button: true,
          selected: selected,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(30),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              curve: Curves.easeOut,
              height: 56,
              margin: const EdgeInsets.symmetric(horizontal: 1),
              decoration: BoxDecoration(
                color: selected ? const Color(0xFFFFE8D5) : Colors.transparent,
                borderRadius: BorderRadius.circular(28),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    destination.icon,
                    size: 20,
                    color: selected
                        ? const Color(0xFFDB5A25)
                        : const Color(0xFF53616A),
                  ),
                  const SizedBox(height: 3),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        destination.label,
                        maxLines: 1,
                        style: TextStyle(
                          color: selected
                              ? const Color(0xFF9B421D)
                              : const Color(0xFF53616A),
                          fontSize: 8,
                          height: 1,
                          fontWeight:
                              selected ? FontWeight.w800 : FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}
