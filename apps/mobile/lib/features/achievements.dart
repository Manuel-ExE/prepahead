import 'package:flutter/material.dart';

import '../app_palette.dart';
import '../models/achievements.dart';

/// A compact, read-only achievements panel for the Home/Progress experience.
///
/// It renders a pre-evaluated [AchievementsSummary] and performs no database
/// work of its own, so it is cheap to rebuild and never recomputes anything
/// during a frame. Earned achievements read as permanent badges; locked ones
/// state their requirement and how close the student is. Every figure comes
/// from `AchievementsRepository` — nothing is invented here.
class AchievementsCard extends StatelessWidget {
  const AchievementsCard({super.key, required this.summary});

  final AchievementsSummary summary;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.emoji_events_rounded,
                  color: AppPalette.oliveInk,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Achievements',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                      color: AppPalette.ink,
                    ),
                  ),
                ),
                if (summary.hasHistory)
                  Text(
                    '${summary.earnedCount} / ${summary.total}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: AppPalette.mutedInk,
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
          'No achievements yet. Finish a practice set and your first badges '
          'will start appearing here — once earned, they stay with you for good.',
          style: TextStyle(
            fontSize: 13,
            color: AppPalette.mutedInk,
            height: 1.45,
          ),
        ),
      ];
    }
    final earned = summary.earned;
    final locked = summary.locked;
    final nextUp = summary.nextUp;
    return [
      Wrap(
        spacing: 14,
        runSpacing: 8,
        children: [
          _metric(Icons.emoji_events_rounded, '${summary.earnedCount} earned'),
          _metric(Icons.lock_outline_rounded, '${locked.length} to unlock'),
        ],
      ),
      if (nextUp != null) ...[const SizedBox(height: 10), _nextUp(nextUp)],
      if (earned.isNotEmpty) ...[
        const Divider(height: 28),
        _sectionLabel('Earned'),
        const SizedBox(height: 6),
        for (final achievement in earned) _row(achievement),
      ],
      if (locked.isNotEmpty) ...[
        const Divider(height: 28),
        _sectionLabel('In progress'),
        const SizedBox(height: 6),
        for (final achievement in locked) _row(achievement),
      ],
    ];
  }

  Widget _nextUp(AchievementProgress achievement) {
    return Container(
      decoration: BoxDecoration(
        color: AppPalette.oliveTint,
        borderRadius: BorderRadius.circular(14),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          const Icon(
            Icons.emoji_events_outlined,
            size: 18,
            color: AppPalette.oliveInk,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Next up: ${achievement.definition.title}',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppPalette.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  achievement.progressLabel,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppPalette.mutedInk,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(AchievementProgress achievement) {
    final earned = achievement.earned;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            earned ? Icons.emoji_events_rounded : Icons.emoji_events_outlined,
            size: 20,
            color: earned ? AppPalette.gold : AppPalette.mutedInk,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        achievement.definition.title,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppPalette.ink,
                        ),
                      ),
                    ),
                    if (earned)
                      const Text(
                        'Unlocked',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.6,
                          color: AppPalette.gold,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  achievement.definition.requirement,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppPalette.mutedInk,
                    height: 1.35,
                  ),
                ),
                if (!earned) ...[
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: achievement.progress,
                      minHeight: 5,
                      backgroundColor: AppPalette.outline,
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        AppPalette.oliveInk,
                      ),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    achievement.progressLabel,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppPalette.mutedInk,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _metric(IconData icon, String label) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 15, color: AppPalette.oliveInk),
      const SizedBox(width: 5),
      Text(label, style: const TextStyle(fontSize: 13, color: AppPalette.ink)),
    ],
  );

  Widget _sectionLabel(String text) => Text(
    text.toUpperCase(),
    style: const TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w800,
      letterSpacing: 1.1,
      color: AppPalette.mutedInk,
    ),
  );
}

/// A restrained one-off notice for achievements unlocked by the latest
/// evaluation. Does nothing when nothing new was earned, so reopening the app
/// or pulling to refresh never repeats an award.
void showAchievementUnlockedNotice(
  BuildContext context,
  List<AchievementProgress> unlocked,
) {
  if (unlocked.isEmpty) return;
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  final message =
      unlocked.length == 1
          ? 'Achievement unlocked · ${unlocked.first.definition.title}'
          : '${unlocked.length} achievements unlocked';
  messenger.showSnackBar(
    SnackBar(
      behavior: SnackBarBehavior.floating,
      duration: const Duration(seconds: 4),
      content: Row(
        children: [
          const Icon(
            Icons.emoji_events_rounded,
            color: AppPalette.gold,
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(message)),
        ],
      ),
    ),
  );
}
