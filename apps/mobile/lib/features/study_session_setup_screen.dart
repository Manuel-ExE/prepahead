import 'package:flutter/material.dart';

import '../app_palette.dart';
import '../models/study_models.dart';

class StudySessionSetupScreen extends StatelessWidget {
  const StudySessionSetupScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Choose your study rhythm')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          children: [
            Text(
              'Small steps count.',
              style: Theme.of(context)
                  .textTheme
                  .headlineMedium
                  ?.copyWith(fontSize: 26),
            ),
            const SizedBox(height: 7),
            const Text(
              'Pick a focus block. PrepAhead will keep the timer with your saved session and guide you into breaks.',
              style: TextStyle(height: 1.4, color: AppPalette.mutedInk),
            ),
            const SizedBox(height: 20),
            for (final preset in PomodoroPreset.values) ...[
              _PresetCard(
                preset: preset,
                onTap: () => Navigator.of(context).pop(preset),
              ),
              const SizedBox(height: 12),
            ],
            const SizedBox(height: 4),
            const Text(
              'The timer continues while the app is in the background. During a break, your answers stay saved and you can skip ahead to focus early.',
              style: TextStyle(
                  fontSize: 12, height: 1.4, color: AppPalette.mutedInk),
            ),
          ],
        ),
      );
}

class _PresetCard extends StatelessWidget {
  const _PresetCard({required this.preset, required this.onTap});

  final PomodoroPreset preset;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isLong = preset == PomodoroPreset.longStudy;
    final color = isLong ? AppPalette.deepBlue : AppPalette.oliveInk;
    final softColor = isLong ? AppPalette.orangeTint : AppPalette.oliveTint;
    return Card(
      color: color,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      preset.title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 19,
                      ),
                    ),
                  ),
                  const Icon(Icons.arrow_forward_rounded, color: Colors.white),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _PresetPill(
                    icon: Icons.center_focus_strong_rounded,
                    text: '${preset.focusMinutes} min focus',
                    background: softColor,
                    foreground: color,
                  ),
                  _PresetPill(
                    icon: Icons.coffee_rounded,
                    text: '${preset.breakMinutes} min break',
                    background: Colors.white.withValues(alpha: 0.18),
                    foreground: Colors.white,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                '${preset.questionLimit} questions · answers save as you go',
                style: TextStyle(color: softColor, fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PresetPill extends StatelessWidget {
  const _PresetPill({
    required this.icon,
    required this.text,
    required this.background,
    required this.foreground,
  });

  final IconData icon;
  final String text;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(30),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: foreground),
            const SizedBox(width: 5),
            Text(text,
                style: TextStyle(
                    color: foreground,
                    fontSize: 12,
                    fontWeight: FontWeight.w700)),
          ],
        ),
      );
}
