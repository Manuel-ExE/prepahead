import 'package:flutter/material.dart';

import '../data/firestore_leaderboard_service.dart';
import '../data/study_repository.dart';
import '../models/student_progress.dart';
import 'leaderboard_screen.dart';
import 'student_goals_screen.dart';

class AccountScreen extends StatefulWidget {
  const AccountScreen({
    super.key,
    required this.repository,
    this.leaderboardService,
    this.refreshToken = 0,
  });

  final StudyRepository repository;
  final FirestoreLeaderboardService? leaderboardService;
  final int refreshToken;

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  late Future<StudentGoals> _goals;

  @override
  void initState() {
    super.initState();
    _loadGoals();
  }

  @override
  void didUpdateWidget(covariant AccountScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) _loadGoals();
  }

  void _loadGoals() {
    _goals = widget.repository.loadStudentGoals();
  }

  Future<void> _editGoals() async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => StudentGoalsScreen(repository: widget.repository),
      ),
    );
    if (mounted) {
      setState(() {
        _loadGoals();
      });
    }
  }

  Future<void> _openLeaderboard() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => LeaderboardScreen(
          repository: widget.repository,
          service: widget.leaderboardService,
          refreshToken: widget.refreshToken,
        ),
      ),
    );
  }

  String _examDateLabel(DateTime? date) {
    if (date == null) return 'No exam date set';
    final days = DateUtils.dateOnly(date)
        .difference(DateUtils.dateOnly(DateTime.now()))
        .inDays;
    if (days < 0) return 'Exam date passed';
    if (days == 0) return 'Exam day is today';
    return '$days days to your exam';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Account')),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: const Color(0xFFE2F4EF),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: const Row(
                  children: [
                    CircleAvatar(
                      radius: 26,
                      backgroundColor: Colors.white,
                      child: Icon(
                        Icons.person_rounded,
                        color: Color(0xFF0A8F72),
                        size: 28,
                      ),
                    ),
                    SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Your learning profile',
                            style: TextStyle(
                              color: Color(0xFF172A3A),
                              fontWeight: FontWeight.w800,
                              fontSize: 17,
                            ),
                          ),
                          SizedBox(height: 3),
                          Text(
                            'Personal study settings saved on this device.',
                            style: TextStyle(
                              color: Color(0xFF62717B),
                              fontSize: 12,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 17),
              const Text(
                'YOUR EXAM PLAN',
                style: TextStyle(
                  color: Color(0xFF78685E),
                  fontWeight: FontWeight.w800,
                  fontSize: 11,
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(height: 8),
              FutureBuilder<StudentGoals>(
                future: _goals,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child:
                            Text('Could not load your plan. ${snapshot.error}'),
                      ),
                    );
                  }
                  if (!snapshot.hasData) {
                    return const Card(
                      child: Padding(
                        padding: EdgeInsets.all(20),
                        child: Center(child: CircularProgressIndicator()),
                      ),
                    );
                  }
                  final goals = snapshot.data!;
                  return Card(
                    child: Column(
                      children: [
                        ListTile(
                          leading: const CircleAvatar(
                            backgroundColor: Color(0xFFFFE8D5),
                            child: Icon(
                              Icons.flag_rounded,
                              color: Color(0xFFDB5A25),
                            ),
                          ),
                          title: Text(
                            goals.targetScore == null
                                ? 'Set a JAMB target score'
                                : 'Target score: ${goals.targetScore}',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            goals.schoolChoice ??
                                _examDateLabel(goals.examDate),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: _editGoals,
                        ),
                        if (goals.examDate != null)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                _examDateLabel(goals.examDate),
                                style: const TextStyle(
                                  color: Color(0xFF62717B),
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 17),
              const Text(
                'PRIVACY & PREFERENCES',
                style: TextStyle(
                  color: Color(0xFF78685E),
                  fontWeight: FontWeight.w800,
                  fontSize: 11,
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(height: 8),
              Card(
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFFFFE8D5),
                    child: Icon(Icons.emoji_events_outlined,
                        color: Color(0xFFDB5A25)),
                  ),
                  title: const Text(
                    'Leaderboard privacy',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: const Text(
                    'Optional, pseudonymous, and controlled by you',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: _openLeaderboard,
                ),
              ),
              const SizedBox(height: 12),
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(15),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.lock_outline_rounded,
                          color: Color(0xFF0A8F72), size: 21),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'No account is required to study. Your answers and goals remain on this device; online leaderboard sharing is separate and opt-in.',
                          style: TextStyle(
                            color: Color(0xFF62717B),
                            fontSize: 12,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
}
