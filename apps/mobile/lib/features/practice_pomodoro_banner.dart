import 'package:flutter/material.dart';

import '../app_palette.dart';
import '../models/study_models.dart';

class PracticePomodoroBanner extends StatelessWidget {
  const PracticePomodoroBanner({
    super.key,
    required this.phase,
    required this.remainingSeconds,
    required this.completedBlocks,
    required this.busy,
    required this.error,
    required this.onSkipBreak,
  });

  final PomodoroPhase phase;
  final int remainingSeconds;
  final int completedBlocks;
  final bool busy;
  final String? error;
  final VoidCallback? onSkipBreak;

  @override
  Widget build(BuildContext context) {
    final onBreak = phase == PomodoroPhase.breakTime;
    final color = onBreak ? AppPalette.regentBlue : AppPalette.oliveInk;
    final background = onBreak ? AppPalette.blueTint : AppPalette.oliveTint;
    final minutes = remainingSeconds ~/ 60;
    final seconds = remainingSeconds % 60;
    return Card(
      color: background,
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            Icon(
              onBreak
                  ? Icons.coffee_rounded
                  : Icons.center_focus_strong_rounded,
              color: color,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    onBreak
                        ? 'Break time · $completedBlocks focus blocks complete'
                        : 'Focus block ${completedBlocks + 1}',
                    style: TextStyle(
                      color: color,
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                  if (error != null)
                    Text(
                      error!,
                      style: const TextStyle(
                        color: AppPalette.orangeInk,
                        fontSize: 10,
                      ),
                    ),
                  if (onSkipBreak != null)
                    TextButton(
                      onPressed: busy ? null : onSkipBreak,
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                        minimumSize: const Size(48, 48),
                        tapTargetSize: MaterialTapTargetSize.padded,
                      ),
                      child: const Text('Skip break and focus'),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '$minutes:${seconds.toString().padLeft(2, '0')}',
              style: TextStyle(
                color: color,
                fontSize: 21,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
