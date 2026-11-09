import 'package:flutter/material.dart';

import '../app_palette.dart';
import '../data/study_repository.dart';
import '../models/history_models.dart';
import '../models/study_models.dart';

class SessionReviewScreen extends StatelessWidget {
  const SessionReviewScreen({
    super.key,
    required this.repository,
    required this.result,
  });

  final StudyRepository repository;
  final SessionResult result;

  @override
  Widget build(BuildContext context) {
    final pct = (result.score * 100).round();
    return Scaffold(
      appBar: AppBar(title: const Text('Review answers')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            Card(
              color: AppPalette.blueTint,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            result.title,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${result.correctCount} of ${result.totalQuestions} correct · $pct%',
                            style: const TextStyle(
                              color: AppPalette.mutedInk,
                              fontSize: 13,
                            ),
                          ),
                          if (result.durationSeconds != null) ...[
                            const SizedBox(height: 2),
                            Text(
                              'Time: ${result.durationSeconds! ~/ 60} min ${result.durationSeconds! % 60} sec',
                              style: const TextStyle(
                                color: AppPalette.mutedInk,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    CircleAvatar(
                      radius: 30,
                      backgroundColor:
                          pct >= 60
                              ? AppPalette.oliveInk
                              : AppPalette.orangeInk,
                      child: Text(
                        '$pct%',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            for (var i = 0; i < result.items.length; i++)
              _AnswerCard(
                repository: repository,
                item: result.items[i],
                position: i + 1,
              ),
          ],
        ),
      ),
    );
  }
}

class _AnswerCard extends StatefulWidget {
  const _AnswerCard({
    required this.repository,
    required this.item,
    required this.position,
  });

  final StudyRepository repository;
  final ReviewItem item;
  final int position;

  @override
  State<_AnswerCard> createState() => _AnswerCardState();
}

class _AnswerCardState extends State<_AnswerCard> {
  late bool _bookmarked;
  late bool _flagged;

  @override
  void initState() {
    super.initState();
    _bookmarked = widget.repository.isBookmarked(widget.item.questionId);
    _flagged = widget.repository.explanationFlagged(widget.item.questionId);
  }

  Future<void> _toggleBookmark() async {
    final now = await widget.repository.toggleBookmark(widget.item.questionId);
    if (mounted) setState(() => _bookmarked = now);
  }

  Future<void> _toggleFlag() async {
    final id = widget.item.questionId;
    if (_flagged) {
      await widget.repository.unflagExplanation(id);
    } else {
      await widget.repository.flagMissingExplanation(id);
    }
    if (mounted) setState(() => _flagged = !_flagged);
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final question = item.question;
    final verdictColor =
        item.correct ? AppPalette.oliveInk : AppPalette.orangeInk;
    final verdictText =
        item.skipped
            ? 'SKIPPED'
            : item.correct
            ? 'CORRECT'
            : 'INCORRECT';
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Q${widget.position} · ${displaySubjectName(question.subjectId)} · ${question.topic}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppPalette.mutedInk,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: verdictColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    verdictText,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: verdictColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              question.prompt,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 10),
            for (var i = 0; i < question.options.length; i++)
              _OptionVerdictRow(
                label: question.options[i],
                index: i,
                isCorrect: i == question.correctIndex,
                isSelected: item.selectedIndex == i,
              ),
            const SizedBox(height: 10),
            if (question.explanation != null &&
                question.explanation!.isNotEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppPalette.sand,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Explanation',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: AppPalette.mutedInk,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      question.explanation!,
                      style: const TextStyle(fontSize: 13, height: 1.4),
                    ),
                  ],
                ),
              )
            else
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppPalette.orangeTint,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text(
                  'No explanation available for this question yet.',
                  style: TextStyle(fontSize: 13, color: AppPalette.orangeInk),
                ),
              ),
            const SizedBox(height: 10),
            Row(
              children: [
                TextButton.icon(
                  onPressed: _toggleBookmark,
                  icon: Icon(
                    _bookmarked
                        ? Icons.bookmark_rounded
                        : Icons.bookmark_border_rounded,
                    size: 18,
                  ),
                  label: Text(_bookmarked ? 'Bookmarked' : 'Bookmark'),
                ),
                const SizedBox(width: 8),
                TextButton.icon(
                  onPressed: _toggleFlag,
                  icon: Icon(
                    _flagged ? Icons.flag_rounded : Icons.flag_outlined,
                    size: 18,
                  ),
                  label: Text(
                    _flagged ? 'Explanation flagged' : 'Flag explanation',
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _OptionVerdictRow extends StatelessWidget {
  const _OptionVerdictRow({
    required this.label,
    required this.index,
    required this.isCorrect,
    required this.isSelected,
  });

  final String label;
  final int index;
  final bool isCorrect;
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    final letter = String.fromCharCode(65 + index);
    Color border;
    Color bg;
    IconData? icon;
    Color iconColor;
    if (isCorrect) {
      border = AppPalette.oliveInk;
      bg = AppPalette.oliveInk.withValues(alpha: 0.10);
      icon = Icons.check_circle_rounded;
      iconColor = AppPalette.oliveInk;
    } else if (isSelected) {
      border = AppPalette.orangeInk;
      bg = AppPalette.orangeInk.withValues(alpha: 0.10);
      icon = Icons.cancel_rounded;
      iconColor = AppPalette.orangeInk;
    } else {
      border = const Color(0xFFD8D2C4);
      bg = Colors.white;
      icon = null;
      iconColor = AppPalette.mutedInk;
    }
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: bg,
        border: Border.all(
          color: border,
          width: isCorrect || isSelected ? 2 : 1,
        ),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 12,
            backgroundColor: isCorrect || isSelected ? border : AppPalette.sand,
            child: Text(
              letter,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: isCorrect || isSelected ? Colors.white : AppPalette.ink,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontSize: 14, height: 1.3),
            ),
          ),
          if (icon != null)
            Row(
              children: [
                const SizedBox(width: 8),
                Icon(icon, size: 18, color: iconColor),
                const SizedBox(width: 4),
                Text(
                  isCorrect ? 'Correct answer' : 'Your answer',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: iconColor,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
