import 'package:flutter/material.dart';

import '../app_palette.dart';
import '../models/assessment_analytics.dart';
import '../models/study_models.dart';

class AssessmentAnalyticsPanel extends StatelessWidget {
  const AssessmentAnalyticsPanel({
    super.key,
    required this.questions,
    required this.answers,
  });

  final List<StudyQuestion> questions;
  final Map<String, String?> answers;

  @override
  Widget build(BuildContext context) {
    final analytics = calculateAssessmentAnalytics(questions, answers);
    final strongest = analytics.strongestTopic;
    final focus = analytics.focusTopic;

    return Card(
      color: AppPalette.surface,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Strengths & areas to revisit',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            const Text(
              'A breakdown of this session, not a permanent label.',
              style: TextStyle(fontSize: 12, color: AppPalette.mutedInk),
            ),
            const SizedBox(height: 14),
            if (analytics.score.correct + analytics.score.incorrect == 0)
              const Text(
                'Answer at least one question to see performance insights.',
                style: TextStyle(color: AppPalette.mutedInk),
              )
            else ...[
              if (strongest != null)
                _HeadlineSignal(
                  icon: Icons.trending_up_rounded,
                  title: 'Strength this session',
                  stat: strongest,
                  color: AppPalette.oliveInk,
                  background: AppPalette.oliveTint,
                )
              else
                const _NoSignal(
                  title: 'Strength signal',
                  message:
                      'No topic reached 75% accuracy yet. Keep practising to build a stronger signal.',
                ),
              const SizedBox(height: 8),
              if (focus != null)
                _HeadlineSignal(
                  icon: Icons.lightbulb_outline_rounded,
                  title: 'Focus next',
                  stat: focus,
                  color: AppPalette.orangeInk,
                  background: AppPalette.orangeTint,
                )
              else
                const _NoSignal(
                  title: 'Focus signal',
                  message: 'No topic fell below 50% accuracy in this session.',
                ),
              const SizedBox(height: 16),
              const Text(
                'By topic',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
              ),
              const SizedBox(height: 8),
              for (final stat in analytics.topics) _SkillRow(stat: stat),
              if (analytics.subjects.length > 1) ...[
                const SizedBox(height: 10),
                const Text(
                  'By subject',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                ),
                const SizedBox(height: 6),
                for (final stat in analytics.subjects)
                  _CompactSkillRow(stat: stat),
              ],
            ],
            const SizedBox(height: 10),
            const Text(
              'Accuracy uses answered questions only. Signals based on fewer than 3 answers are early indications; unanswered questions are shown separately.',
              style: TextStyle(
                fontSize: 11,
                height: 1.35,
                color: AppPalette.mutedInk,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeadlineSignal extends StatelessWidget {
  const _HeadlineSignal({
    required this.icon,
    required this.title,
    required this.stat,
    required this.color,
    required this.background,
  });

  final IconData icon;
  final String title;
  final AssessmentSkillStat stat;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    final subjectPrefix =
        stat.subjectName == null ? '' : '${stat.subjectName} · ';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '$subjectPrefix${stat.name} · ${stat.correct}/${stat.attempted} correct',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                if (stat.isEarlySignal)
                  const Text(
                    'Early signal · practise more for confidence',
                    style: TextStyle(fontSize: 10, color: AppPalette.mutedInk),
                  ),
              ],
            ),
          ),
          Text(
            '${stat.accuracyPercent.round()}%',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: color,
              fontSize: 16,
            ),
          ),
        ],
      ),
    );
  }
}

class _NoSignal extends StatelessWidget {
  const _NoSignal({required this.title, required this.message});

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(11),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Text(
      '$title · $message',
      style: const TextStyle(fontSize: 12, color: AppPalette.mutedInk),
    ),
  );
}

class _SkillRow extends StatelessWidget {
  const _SkillRow({required this.stat});

  final AssessmentSkillStat stat;

  @override
  Widget build(BuildContext context) {
    final color = _signalColor(stat.signal);
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (stat.subjectName != null)
            Text(
              stat.subjectName!,
              style: const TextStyle(fontSize: 10, color: AppPalette.mutedInk),
            ),
          Row(
            children: [
              Expanded(
                child: Text(
                  stat.name,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              Text(
                '${stat.accuracyPercent.round()}% · ${stat.signal.label}',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: LinearProgressIndicator(
              value: stat.accuracy,
              minHeight: 6,
              backgroundColor: AppPalette.outline,
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            '${stat.correct} correct · ${stat.incorrect} wrong · ${stat.unanswered} unanswered',
            style: const TextStyle(fontSize: 10, color: AppPalette.mutedInk),
          ),
        ],
      ),
    );
  }
}

class _CompactSkillRow extends StatelessWidget {
  const _CompactSkillRow({required this.stat});

  final AssessmentSkillStat stat;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Expanded(child: Text(stat.name, style: const TextStyle(fontSize: 12))),
        Text(
          '${stat.correct}/${stat.attempted} · ${stat.signal.label}',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: _signalColor(stat.signal),
          ),
        ),
      ],
    ),
  );
}

Color _signalColor(SkillSignal signal) => switch (signal) {
  SkillSignal.strength => AppPalette.oliveInk,
  SkillSignal.needsWork => AppPalette.orangeInk,
  SkillSignal.developing => AppPalette.regentBlue,
  SkillSignal.notMeasured => AppPalette.mutedInk,
};
