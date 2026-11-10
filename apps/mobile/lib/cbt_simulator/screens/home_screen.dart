import 'dart:math';

import 'package:flutter/material.dart';

import '../models/attempt.dart';
import '../models/question.dart';
import '../services/analytics_service.dart';
import '../services/gamification_service.dart';
import '../services/progress_service.dart';
import '../services/profile_service.dart';
import '../services/quiz_loader.dart';
import '../services/storage_service.dart';
import 'achievements_screen.dart';
import 'analytics_screen.dart';
import 'backup_screen.dart';
import 'bank_browser_screen.dart';
import 'custom_mock_screen.dart';
import 'directory_screen.dart';
import 'flashcard_screen.dart';
import 'history_screen.dart';
import 'jamb_setup_screen.dart';
import 'pomodoro_screen.dart';
import 'practice_screen.dart';
import 'practice_setup_screen.dart';
import 'profile_screen.dart';
import 'progress_screen.dart';
import 'quiz_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<Question> _bank = [];
  List<SavedAttempt> _attempts = [];
  ProgressData? _progress;
  bool _loading = true;
  bool _reminderDismissed = false;

  String _subject = 'All subjects';
  String _count = '20';
  String _duration = '15';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final bank = await QuizLoader.loadBank();
    final attempts = await StorageService.loadAttempts();
    final progress = await ProgressService.load();
    if (!mounted) return;
    setState(() {
      _bank = bank;
      _attempts = attempts;
      _progress = progress;
      _loading = false;
      final subjects = _subjectList(bank);
      if (!subjects.contains(_subject)) _subject = subjects.first;
    });
  }

  List<String> _subjectList(List<Question> bank) {
    final set = bank.map((q) => q.subject).toSet().toList()..sort();
    return ['All subjects', ...set];
  }

  QuizConfig get _currentConfig => QuizConfig(
    subject: _subject,
    count: _count == 'All' ? _bank.length : int.parse(_count),
    durationMinutes: int.parse(_duration),
  );

  Future<void> _startTimedTest() async {
    final questions = QuizLoader.buildTest(
      _bank,
      subject: _subject,
      count: _currentConfig.count,
    );
    if (questions.isEmpty) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder:
            (_) => QuizScreen(questions: questions, config: _currentConfig),
      ),
    );
    _load();
  }

  Future<void> _startMock() async {
    final questions = QuizLoader.buildTest(
      _bank,
      subject: 'All subjects',
      count: _bank.length,
    );
    if (questions.isEmpty) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder:
            (_) => QuizScreen(
              questions: questions,
              config: QuizConfig(
                subject: 'All subjects',
                count: _bank.length,
                durationMinutes: 60,
              ),
            ),
      ),
    );
    _load();
  }

  /// In-app study reminder: fires when the reminder time has passed
  /// today and no study has been recorded today yet.
  bool get _reminderDue {
    final p = _progress;
    if (p == null || !p.reminderEnabled || _reminderDismissed) return false;
    final now = DateTime.now();
    final nowMin = now.hour * 60 + now.minute;
    final reminderMin = p.reminderHour * 60 + p.reminderMinute;
    if (nowMin < reminderMin) return false;
    return p.lastStudyDate != ProgressService.today();
  }

  String get _reminderLabel {
    final p = _progress!;
    final h = p.reminderHour.toString().padLeft(2, '0');
    final m = p.reminderMinute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  // ---- Profile switching -------------------------------------------------

  Future<void> _switchProfile() async {
    final profiles = await ProfileService.listProfiles();
    final activeId = await ProfileService.activeProfileId();
    if (!mounted) return;
    await showModalBottomSheet<Object?>(
      context: context,
      builder:
          (context) => SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'Who is studying?',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                ...profiles.map(
                  (p) => ListTile(
                    leading: Text(
                      p.avatar,
                      style: const TextStyle(fontSize: 24),
                    ),
                    title: Text(p.name.isEmpty ? 'Student' : p.name),
                    trailing:
                        p.id == activeId
                            ? const Icon(Icons.check_circle)
                            : null,
                    onTap: () => Navigator.pop(context, p.id),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.person_add_alt),
                  title: const Text('Manage profiles'),
                  onTap: () => Navigator.pop(context, 'manage'),
                ),
              ],
            ),
          ),
    ).then((choice) async {
      if (choice == null) return;
      if (choice == 'manage') {
        if (!mounted) return;
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const ProfileScreen()),
        );
      } else {
        await ProfileService.switchProfile(choice as String);
      }
      _load();
    });
  }

  // ---- Daily challenge ---------------------------------------------------

  bool get _dailyAvailable =>
      _bank.isNotEmpty &&
      _progress != null &&
      _progress!.dailyDate != ProgressService.today();

  /// A deterministic set of 10 questions that changes each day, so every
  /// profile on the device sees the same challenge on the same date.
  List<Question> _dailyQuestions() {
    final now = DateTime.now();
    final rng = Random(now.year * 10000 + now.month * 100 + now.day);
    final pool = List<Question>.from(_bank)..shuffle(rng);
    return pool.take(10).toList();
  }

  Future<void> _startDailyChallenge() async {
    final questions = _dailyQuestions();
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder:
            (_) => PracticeScreen(
              questions: questions,
              config: QuizConfig(
                subject: 'Daily challenge',
                count: questions.length,
                durationMinutes: 10,
              ),
            ),
      ),
    );
    await ProgressService.markDailyDone();
    await ProgressService.addXp(50); // daily bonus
    _load();
  }

  Widget _buildDailyCard(ColorScheme cs) {
    return Card(
      color: cs.tertiaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.bolt, size: 28),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    "Today's challenge",
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Text(
                  '+50 XP',
                  style: TextStyle(
                    color: cs.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            const Text('10 fresh questions, changes every day.'),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: _startDailyChallenge,
              icon: const Icon(Icons.play_arrow),
              label: const Text('Start challenge'),
            ),
          ],
        ),
      ),
    );
  }

  // ---- Exam countdown ----------------------------------------------------

  Widget _buildCountdownCard(ColorScheme cs) {
    final exam = DateTime.tryParse(_progress!.examDate!);
    if (exam == null) return const SizedBox.shrink();
    final today = DateTime.now();
    final examDay = DateTime(exam.year, exam.month, exam.day);
    final nowDay = DateTime(today.year, today.month, today.day);
    final days = examDay.difference(nowDay).inDays;
    final label =
        days < 0
            ? 'Exam date has passed — new date?'
            : days == 0
            ? 'Exam is TODAY. Good luck!'
            : days == 1
            ? '1 day to go'
            : '$days days to go';
    final d = '${exam.day}/${exam.month}/${exam.year}';
    return Card(
      color: cs.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            const Icon(Icons.event, size: 28),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    'JAMB exam on $d',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed:
                  () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const ProfileScreen()),
                  ).then((_) => _load()),
              child: const Text('Change'),
            ),
          ],
        ),
      ),
    );
  }

  // ---- Weak-topic drill --------------------------------------------------

  Future<void> _startWeakDrill() async {
    final p = _progress;
    if (p == null || _bank.isEmpty) return;
    final gaps = AnalyticsService.topicGaps(_bank, p);
    final urgent = gaps.take(3).map((g) => '${g.subject}|${g.topic}').toSet();
    final pool =
        _bank
            .where((q) => urgent.contains(ProgressService.topicKey(q)))
            .toList()
          ..shuffle();
    if (pool.isEmpty) return;
    final questions = pool.take(15).toList();
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder:
            (_) => PracticeScreen(
              questions: questions,
              config: QuizConfig(
                subject: 'Weak topics',
                count: questions.length,
                durationMinutes: 0,
              ),
            ),
      ),
    );
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final subjects = _subjectList(_bank);

    return Scaffold(
      appBar: AppBar(
        title: const Text('CBT Simulator'),
        centerTitle: false,
        actions: [
          if ((_progress?.streakCurrent ?? 0) > 0)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Row(
                children: [
                  const Icon(Icons.local_fire_department, color: Colors.orange),
                  const SizedBox(width: 4),
                  Text(
                    '${_progress!.streakCurrent}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
          IconButton(
            tooltip: 'Switch profile',
            icon: Text(
              _progress?.avatar ?? '🎓',
              style: const TextStyle(fontSize: 20),
            ),
            onPressed: _switchProfile,
          ),
        ],
      ),
      body:
          _loading
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (_reminderDue) ...[
                    _buildReminderCard(cs),
                    const SizedBox(height: 12),
                  ],
                  if (_progress?.examDate != null) ...[
                    _buildCountdownCard(cs),
                    const SizedBox(height: 12),
                  ],
                  if (_dailyAvailable) ...[
                    _buildDailyCard(cs),
                    const SizedBox(height: 12),
                  ],
                  _buildProfileCard(cs),
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Test settings',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String>(
                            value: _subject,
                            decoration: const InputDecoration(
                              labelText: 'Subject',
                              border: OutlineInputBorder(),
                            ),
                            items:
                                subjects
                                    .map(
                                      (s) => DropdownMenuItem(
                                        value: s,
                                        child: Text(s),
                                      ),
                                    )
                                    .toList(),
                            onChanged:
                                (v) => setState(() => _subject = v ?? _subject),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: DropdownButtonFormField<String>(
                                  value: _count,
                                  decoration: const InputDecoration(
                                    labelText: 'Questions',
                                    border: OutlineInputBorder(),
                                  ),
                                  items:
                                      const ['10', '15', '20', '30', 'All']
                                          .map(
                                            (c) => DropdownMenuItem(
                                              value: c,
                                              child: Text(c),
                                            ),
                                          )
                                          .toList(),
                                  onChanged:
                                      (v) =>
                                          setState(() => _count = v ?? _count),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: DropdownButtonFormField<String>(
                                  value: _duration,
                                  decoration: const InputDecoration(
                                    labelText: 'Minutes',
                                    border: OutlineInputBorder(),
                                  ),
                                  items:
                                      const ['10', '15', '30', '45', '60']
                                          .map(
                                            (m) => DropdownMenuItem(
                                              value: m,
                                              child: Text(m),
                                            ),
                                          )
                                          .toList(),
                                  onChanged:
                                      (v) => setState(
                                        () => _duration = v ?? _duration,
                                      ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          FilledButton.icon(
                            onPressed: _startTimedTest,
                            icon: const Icon(Icons.timer),
                            label: const Text('Start timed test'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _buildModesCard(cs),
                  const SizedBox(height: 12),
                  _buildStatsCard(cs),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Recent attempts',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      TextButton(
                        onPressed:
                            _attempts.isEmpty
                                ? null
                                : () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const HistoryScreen(),
                                  ),
                                ),
                        child: const Text('View all'),
                      ),
                    ],
                  ),
                  if (_attempts.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: Text(
                        'No attempts yet. Take your first test to see your analysis here.',
                      ),
                    )
                  else
                    ..._attempts.take(3).map(_attemptTile),
                ],
              ),
    );
  }

  /// Personal dashboard: avatar, name, level and XP progress. Tapping
  /// opens the profile screen for personalization and reminders.
  Widget _buildProfileCard(ColorScheme cs) {
    final p = _progress!;
    final level = GamificationService.levelForXp(p.xp);
    final into = GamificationService.xpIntoLevel(p.xp);
    final needed = GamificationService.xpForNextLevel(p.xp);
    final title = GamificationService.titleForLevel(level);

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const ProfileScreen()),
          );
          _load();
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(p.avatar, style: const TextStyle(fontSize: 32)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          p.name.isEmpty ? 'Welcome, student' : p.name,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          'Level $level • $title',
                          style: Theme.of(
                            context,
                          ).textTheme.bodySmall?.copyWith(color: cs.primary),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: LinearProgressIndicator(
                      value: needed == 0 ? 1 : into / needed,
                      minHeight: 8,
                      borderRadius: BorderRadius.circular(4),
                      backgroundColor: cs.surfaceContainerHighest,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    '$into / $needed XP',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
              TextButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const AchievementsScreen(),
                    ),
                  );
                },
                icon: const Icon(Icons.emoji_events, size: 18),
                label: Text(
                  '${p.achievements.length} of ${GamificationService.achievements.length} achievements',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildReminderCard(ColorScheme cs) {
    return Card(
      color: cs.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
        child: Row(
          children: [
            const Icon(Icons.alarm, size: 28),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                "Reminder: it's past $_reminderLabel and you haven't "
                'studied today. A quick practice keeps your streak alive!',
              ),
            ),
            IconButton(
              tooltip: 'Dismiss',
              icon: const Icon(Icons.close, size: 18),
              onPressed: () => setState(() => _reminderDismissed = true),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildModesCard(ColorScheme cs) {
    Widget tile(
      IconData icon,
      String title,
      String subtitle,
      VoidCallback onTap,
    ) {
      return ListTile(
        leading: Icon(icon, color: cs.primary),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      );
    }

    Future<void> push(Widget screen) async {
      await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
      _load();
    }

    return Card(
      child: Column(
        children: [
          tile(
            Icons.bolt,
            'Weak-topic drill',
            'One tap: practice built from your worst topics',
            _startWeakDrill,
          ),
          const Divider(height: 1),
          tile(
            Icons.school_outlined,
            'JAMB exam',
            'English + 3 subjects, 2 hours, aggregate over 400',
            () => push(const JambSetupScreen()),
          ),
          const Divider(height: 1),
          tile(
            Icons.quiz_outlined,
            'Mock exam',
            'All subjects, full bank, 60 minutes',
            _startMock,
          ),
          const Divider(height: 1),
          tile(
            Icons.tune,
            'Custom mock',
            'Pick subjects, question count and your own time limit',
            () => push(const CustomMockScreen()),
          ),
          const Divider(height: 1),
          tile(
            Icons.edit_note,
            'Practice mode',
            'Pick one or many subjects, instant answers',
            () => push(const PracticeSetupScreen()),
          ),
          const Divider(height: 1),
          tile(
            Icons.style_outlined,
            'Flashcards',
            'Spaced repetition of your bookmarks',
            () => push(const FlashcardScreen()),
          ),
          const Divider(height: 1),
          tile(
            Icons.av_timer,
            'Pomodoro',
            'Flexible focus sessions with study subjects',
            () => push(const PomodoroScreen()),
          ),
          const Divider(height: 1),
          tile(
            Icons.insights,
            'My progress',
            'Streaks, topic mastery and syllabus coverage',
            () => push(const ProgressScreen()),
          ),
          const Divider(height: 1),
          tile(
            Icons.query_stats,
            'Performance analysis',
            'Trends, subject and topic analytics, recommendations',
            () => push(const AnalyticsScreen()),
          ),
          const Divider(height: 1),
          tile(
            Icons.emoji_events_outlined,
            'Achievements',
            'Milestones, badges and XP rewards',
            () => push(const AchievementsScreen()),
          ),
          const Divider(height: 1),
          tile(
            Icons.account_balance_outlined,
            'Institutions',
            'Nigerian universities and polytechnics directory',
            () => push(const DirectoryScreen()),
          ),
          const Divider(height: 1),
          tile(
            Icons.bookmarks,
            'Bookmarks',
            'Questions you saved for later',
            () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const BankBrowserScreen(bookmarksOnly: true),
                ),
              );
            },
          ),
          const Divider(height: 1),
          tile(
            Icons.menu_book,
            'Browse questions',
            'Study the bank with answers and explanations',
            () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const BankBrowserScreen()),
              );
            },
          ),
          const Divider(height: 1),
          tile(
            Icons.backup_outlined,
            'Backup & restore',
            'Export or import all your progress as text',
            () => push(const BackupScreen()),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsCard(ColorScheme cs) {
    String best = '-';
    String average = '-';
    if (_attempts.isNotEmpty) {
      final scores = _attempts.map((a) => a.scorePct).toList();
      best = '${scores.reduce((a, b) => a > b ? a : b).round()}%';
      average = '${(scores.reduce((a, b) => a + b) / scores.length).round()}%';
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _stat('${_attempts.length}', 'Tests', cs),
            _stat(best, 'Best score', cs),
            _stat(average, 'Average', cs),
          ],
        ),
      ),
    );
  }

  Widget _stat(String value, String label, ColorScheme cs) {
    return Column(
      children: [
        Text(
          value,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            color: cs.primary,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }

  Widget _attemptTile(SavedAttempt a) {
    final color = a.scorePct >= 50 ? Colors.green : Colors.red;
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: color.withOpacity(0.15),
          child: Text(
            '${a.scorePct.round()}',
            style: TextStyle(color: color, fontWeight: FontWeight.bold),
          ),
        ),
        title: Text(
          '${a.correct}/${a.total} correct',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          a.weakTopics.isEmpty
              ? '${_formatDate(a.date)} • No weak topics'
              : '${_formatDate(a.date)} • Weak: ${a.weakTopics.take(2).join(', ')}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }

  String _formatDate(DateTime d) =>
      '${d.day}/${d.month}/${d.year} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}
