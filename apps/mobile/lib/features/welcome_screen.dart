import '../app_palette.dart';

import 'package:flutter/material.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key, required this.onContinue});

  final VoidCallback? onContinue;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 16),
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: AppPalette.blueTint,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Icon(
                Icons.menu_book_rounded,
                color: AppPalette.oliveInk,
                size: 31,
              ),
            ),
            const SizedBox(height: 22),
            const Text(
              'PrepAhead',
              style: TextStyle(
                color: AppPalette.ink,
                fontWeight: FontWeight.w800,
                fontSize: 34,
                letterSpacing: -1,
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Prepare today. Be ready tomorrow.',
              style: TextStyle(
                color: AppPalette.oliveInk,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'Build confidence with focused practice. Your answers stay on this device, so you can keep learning offline.',
              style: TextStyle(
                color: AppPalette.mutedInk,
                fontSize: 16,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 28),
            const _WelcomeBenefit(
              icon: Icons.wifi_off_rounded,
              title: 'Ready offline',
              detail: 'Start with the questions bundled on this phone.',
            ),
            const SizedBox(height: 15),
            const _WelcomeBenefit(
              icon: Icons.lightbulb_outline_rounded,
              title: 'Learn from each answer',
              detail: 'See an explanation as you practise.',
            ),
            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: onContinue,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 17),
                ),
                child:
                    onContinue == null
                        ? Semantics(
                          container: true,
                          liveRegion: true,
                          label: 'Starting learning',
                          child: const ExcludeSemantics(
                            child: const SizedBox(
                              width: 20,
                              height: 20,
                              child: const CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        )
                        : const Text('Start learning'),
              ),
            ),
            const SizedBox(height: 12),
            const Center(
              child: Text(
                'No account or internet connection required',
                style: TextStyle(color: AppPalette.mutedInk, fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _WelcomeBenefit extends StatelessWidget {
  const _WelcomeBenefit({
    required this.icon,
    required this.title,
    required this.detail,
  });

  final IconData icon;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, color: AppPalette.oliveInk, size: 22),
      const SizedBox(width: 13),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                color: AppPalette.ink,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              detail,
              style: const TextStyle(color: AppPalette.mutedInk, height: 1.35),
            ),
          ],
        ),
      ),
    ],
  );
}
