import 'package:flutter/material.dart';

import '../services/gamification_service.dart';
import '../services/progress_service.dart';

/// Achievements and milestones, with the XP reward for each.
class AchievementsScreen extends StatefulWidget {
  const AchievementsScreen({super.key});

  @override
  State<AchievementsScreen> createState() => _AchievementsScreenState();
}

class _AchievementsScreenState extends State<AchievementsScreen> {
  late Future<ProgressData> _progress;

  @override
  void initState() {
    super.initState();
    _progress = ProgressService.load();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final all = GamificationService.achievements;

    return Scaffold(
      appBar: AppBar(title: const Text('Achievements')),
      body: FutureBuilder<ProgressData>(
        future: _progress,
        builder: (context, snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final p = snap.data!;
          final unlockedCount =
              all.where((a) => p.achievements.containsKey(a.id)).length;

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Text('$unlockedCount / ${all.length} unlocked',
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      LinearProgressIndicator(
                        value: unlockedCount / all.length,
                        minHeight: 8,
                        borderRadius: BorderRadius.circular(4),
                        backgroundColor: cs.surfaceContainerHighest,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              ...all.map((a) => _tile(a, p)),
              const SizedBox(height: 24),
            ],
          );
        },
      ),
    );
  }

  Widget _tile(Achievement a, ProgressData p) {
    final unlocked = p.achievements.containsKey(a.id);
    final cs = Theme.of(context).colorScheme;
    return Card(
      color: unlocked ? cs.primaryContainer : null,
      child: ListTile(
        leading: unlocked
            ? Icon(a.icon, color: cs.primary, size: 32)
            : Icon(Icons.lock_outline, color: cs.outline, size: 28),
        title: Text(
          a.title,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: unlocked ? null : cs.outline,
          ),
        ),
        subtitle: Text(
          unlocked
              ? '${a.description} • unlocked ${p.achievements[a.id]}'
              : a.description,
          style: TextStyle(color: unlocked ? null : cs.outline),
        ),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: unlocked
                ? cs.primary
                : cs.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            '+${a.rewardXp} XP',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: unlocked ? Colors.white : cs.outline,
            ),
          ),
        ),
      ),
    );
  }
}
