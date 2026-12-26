import 'dart:async';

import 'package:flutter/material.dart';

import '../app_palette.dart';
import '../data/study_dashboard_repository.dart';
import '../models/study_models.dart';

/// A compact Study Dashboard panel for the Home/Progress experience.
///
/// It renders a pre-assembled [StudyDashboardSummary] and forwards navigation
/// to the caller; it performs no database work itself, so it is cheap to
/// rebuild and never recomputes analytics during a frame. All figures come
/// from the existing mastery, revision, flashcard, bookmark and progress
/// repositories — the dashboard adds no analytics of its own.
class StudyDashboard extends StatelessWidget {
  const StudyDashboard({
    super.key,
    required this.summary,
    this.busy = false,
    this.onOpenRevision,
    this.onOpenFlashcards,
    this.onOpenBookmarks,
    this.onPractiseTopic,
  });

  final StudyDashboardSummary summary;

  /// Disables the action buttons while a session is starting.
  final bool busy;

  final Future<void> Function()? onOpenRevision;
  final Future<void> Function()? onOpenFlashcards;
  final Future<void> Function()? onOpenBookmarks;

  /// Launches practice for a recommended weak topic.
  final Future<void> Function(String subjectId, String topic)? onPractiseTopic;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.insights_rounded, color: AppPalette.oliveInk),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Study dashboard',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                      color: AppPalette.ink,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ..._body(),
          ],
        ),
      ),
    );
  }

  List<Widget> _body() {
    if (!summary.hasHistory) {
      return const [
        Text(
          'Your dashboard fills in as you study. Finish a practice session and '
          'your measured mastery, revision queue, flashcard reviews and streak '
          'will appear here.',
          style: TextStyle(
            fontSize: 13,
            color: AppPalette.mutedInk,
            height: 1.45,
          ),
        ),
      ];
    }
    return [
      _masterySection(),
      if (summary.weakTopics.isNotEmpty) ...[
        const SizedBox(height: 14),
        _weakTopicsSection(),
      ],
      const Divider(height: 28),
      _actionRow(
        icon: Icons.auto_awesome_rounded,
        title: 'Smart revision',
        subtitle:
            summary.revision.hasQueue
                ? '${summary.revision.candidates} in the queue · '
                    '${summary.revision.dueCount} due now'
                : 'Nothing to revise yet — questions you answer will appear '
                    'here.',
        buttonLabel: 'Start revision',
        onPressed: onOpenRevision,
      ),
      const SizedBox(height: 6),
      _actionRow(
        icon: Icons.style_rounded,
        title: 'Flashcards',
        subtitle: _flashcardSubtitle(),
        buttonLabel: 'Review',
        onPressed: onOpenFlashcards,
      ),
      const SizedBox(height: 6),
      _actionRow(
        icon: Icons.bookmark_border_rounded,
        title: 'Bookmarks',
        subtitle:
            summary.bookmarks == 0
                ? 'No questions bookmarked yet.'
                : '${summary.bookmarks} saved '
                    'question${summary.bookmarks == 1 ? '' : 's'}.',
        buttonLabel: 'Open',
        onPressed: onOpenBookmarks,
      ),
      const Divider(height: 28),
      _activitySection(),
    ];
  }

  Widget _masterySection() {
    final mastery = summary.mastery;
    if (mastery.hasSufficientEvidence) {
      final accuracy = mastery.averageAccuracy!;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionLabel('Measured mastery'),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                '${accuracy.round()}%',
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.6,
                  color: AppPalette.ink,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'average recency-weighted accuracy across '
                  '${mastery.classifiedTopics} classified '
                  'topic${mastery.classifiedTopics == 1 ? '' : 's'}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppPalette.mutedInk,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 14,
            runSpacing: 8,
            children: [
              _metric(
                Icons.trending_down_rounded,
                '${mastery.weakTopics} need work',
              ),
              _metric(
                Icons.trending_up_rounded,
                '${mastery.strongTopics} strong',
              ),
            ],
          ),
          if (mastery.insufficientTopics > 0) ...[
            const SizedBox(height: 8),
            Text(
              '${mastery.insufficientTopics} topic'
              '${mastery.insufficientTopics == 1 ? '' : 's'} still need more '
              'attempts before they are classified.',
              style: const TextStyle(
                fontSize: 12,
                color: AppPalette.mutedInk,
                height: 1.35,
              ),
            ),
          ],
        ],
      );
    }
    // Evidence exists but nothing can be classified yet — say so honestly
    // rather than showing a fabricated percentage.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionLabel('Measured mastery'),
        const SizedBox(height: 6),
        const Text(
          'Not enough attempts to measure mastery yet. Topics are only '
          'classified after at least '
          '${TopicStat.minimumAttemptsForClassification} attempts across '
          'multiple questions.',
          style: TextStyle(
            fontSize: 12,
            color: AppPalette.mutedInk,
            height: 1.4,
          ),
        ),
      ],
    );
  }

  Widget _weakTopicsSection() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _sectionLabel('Recommended revision focus'),
      const SizedBox(height: 4),
      for (final topic in summary.weakTopics) _weakTopicRow(topic),
    ],
  );

  Widget _weakTopicRow(StudyDashboardWeakTopic topic) {
    final actionable = onPractiseTopic != null;
    return InkWell(
      onTap:
          busy || !actionable
              ? null
              : () => unawaited(onPractiseTopic!(topic.subjectId, topic.topic)),
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Row(
          children: [
            Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(
                color: _levelColor(topic.level),
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${displaySubjectName(topic.subjectId)} · ${topic.topic}',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppPalette.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${topic.accuracy.round()}% · ${topic.level.label} · '
                    '${topic.attempts} attempt${topic.attempts == 1 ? '' : 's'} · '
                    '${topic.trend.label}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppPalette.mutedInk,
                    ),
                  ),
                ],
              ),
            ),
            if (actionable)
              const Icon(
                Icons.play_circle_outline_rounded,
                size: 20,
                color: AppPalette.oliveInk,
              ),
          ],
        ),
      ),
    );
  }

  Widget _activitySection() {
    final progress = summary.progress;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionLabel('Study activity'),
        const SizedBox(height: 6),
        Wrap(
          spacing: 14,
          runSpacing: 8,
          children: [
            _metric(
              Icons.local_fire_department_outlined,
              progress.streakDays == 1
                  ? '1 day streak'
                  : '${progress.streakDays} day streak',
            ),
            _metric(
              Icons.task_alt_rounded,
              '${progress.completedSessions} '
              'set${progress.completedSessions == 1 ? '' : 's'} finished',
            ),
            _metric(Icons.bolt_rounded, '${progress.xp} XP'),
          ],
        ),
        if (progress.bestStreakDays > 0) ...[
          const SizedBox(height: 6),
          Text(
            'Personal best: ${progress.bestStreakDays} days · '
            '${progress.correctAnswers} correct answers',
            style: const TextStyle(fontSize: 12, color: AppPalette.mutedInk),
          ),
        ],
      ],
    );
  }

  String _flashcardSubtitle() {
    final cards = summary.flashcards;
    if (cards.total == 0) return 'No flashcards saved yet.';
    if (cards.due > 0) return '${cards.due} due of ${cards.total} saved.';
    return 'Caught up — ${cards.total} saved, none due now.';
  }

  Widget _actionRow({
    required IconData icon,
    required String title,
    required String subtitle,
    required String buttonLabel,
    required Future<void> Function()? onPressed,
  }) {
    return Row(
      children: [
        Icon(icon, color: AppPalette.oliveInk, size: 22),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppPalette.ink,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppPalette.mutedInk,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        TextButton(
          onPressed:
              busy || onPressed == null ? null : () => unawaited(onPressed()),
          child: Text(buttonLabel),
        ),
      ],
    );
  }

  Widget _sectionLabel(String text) => Text(
    text.toUpperCase(),
    style: const TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w800,
      letterSpacing: 1.1,
      color: AppPalette.mutedInk,
    ),
  );

  Widget _metric(IconData icon, String label) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 15, color: AppPalette.oliveInk),
      const SizedBox(width: 5),
      Flexible(
        child: Text(
          label,
          style: const TextStyle(fontSize: 13, color: AppPalette.ink),
        ),
      ),
    ],
  );

  Color _levelColor(TopicStrength level) => switch (level) {
    TopicStrength.critical => const Color(0xFFB3261E),
    TopicStrength.weak => AppPalette.orangeInk,
    TopicStrength.developing => AppPalette.asparagus,
    TopicStrength.strong || TopicStrength.excellent => AppPalette.oliveInk,
    TopicStrength.insufficientData => AppPalette.mutedInk,
  };
}
