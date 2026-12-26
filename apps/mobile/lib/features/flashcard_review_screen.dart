import 'package:flutter/material.dart';

import '../app_palette.dart';
import '../data/content_safety.dart';
import '../data/study_tools_repository.dart';
import '../models/spaced_repetition.dart';
import '../models/study_models.dart';
import '../widgets/academic_review_notice.dart';
import '../widgets/question_renderer.dart';

/// Standalone flashcard review screen reachable from Home.
///
/// Shows due cards, supports subject and topic filtering, and lets the
/// student rate recall as Again / Hard / Good / Easy. Each rating reschedules
/// the next review using an SM-2-inspired schedule persisted locally.
class FlashcardReviewScreen extends StatefulWidget {
  const FlashcardReviewScreen({super.key, required this.tools});

  final StudyToolsRepository tools;

  @override
  State<FlashcardReviewScreen> createState() => _FlashcardReviewScreenState();
}

class _FlashcardReviewScreenState extends State<FlashcardReviewScreen> {
  List<ScheduledStudyCard> _cards = const [];
  int _currentIndex = 0;
  bool _answerRevealed = false;
  bool _loaded = false;
  String? _selectedSubjectId;
  String? _selectedTopicId;
  bool _busy = false;
  List<String> _subjectIds = const [];
  List<String> _topicIds = const [];

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    if (mounted) setState(() => _busy = true);
    try {
      final cards = await widget.tools.loadDueFlashcards(
        subjectId: _selectedSubjectId,
        topic: _selectedTopicId,
      );
      final subjects = await widget.tools.flashcardSubjectIds();
      final topics = await widget.tools.flashcardTopicIds(
        subjectId: _selectedSubjectId,
      );
      if (!mounted) return;
      setState(() {
        _cards = cards;
        _currentIndex = 0;
        _answerRevealed = false;
        _loaded = true;
        _subjectIds = subjects;
        _topicIds = topics;
        _busy = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loaded = true;
        _busy = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not load flashcards: $error')),
      );
    }
  }

  ScheduledStudyCard? _currentCard() {
    if (_cards.isEmpty || _currentIndex < 0 || _currentIndex >= _cards.length) {
      return null;
    }
    return _cards[_currentIndex];
  }

  Future<void> _generateFromAvailable() async {
    if (_busy) return;
    setState(() => _busy = true);
    var shouldReload = false;
    try {
      // Create cards from all questions matching the current filter that are
      // not already scheduled.
      final all = await widget.tools.loadAllFlashcards(
        subjectId: _selectedSubjectId,
        topic: _selectedTopicId,
      );
      final scheduledIds = all.map((c) => c.question.id).toSet();

      final query = widget.tools.database.select(
        widget.tools.database.questions,
      );
      if (_selectedSubjectId != null) {
        query.where((table) => table.subjectId.equals(_selectedSubjectId!));
      }
      if (_selectedTopicId != null) {
        query.where((table) => table.topic.equals(_selectedTopicId!));
      }
      final rows = await query.get();

      var generated = 0;
      for (final row in rows) {
        if (scheduledIds.contains(row.id) ||
            isQuestionBlockedFromSessions(row.id)) {
          continue;
        }
        await widget.tools.addFlashcard(row.id);
        generated++;
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Generated $generated new flashcard${generated == 1 ? '' : 's'}.',
          ),
        ),
      );
      shouldReload = true;
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not generate flashcards: $error')),
      );
    } finally {
      if (mounted && !shouldReload) setState(() => _busy = false);
    }
    if (shouldReload && mounted) {
      await _reload();
    }
  }

  Future<void> _rate(RecallRating rating) async {
    final card = _currentCard();
    if (card == null || _busy) return;
    setState(() => _busy = true);
    var shouldReload = false;
    try {
      await widget.tools.rateFlashcard(card.question.id, rating);
      if (!mounted) return;
      final nextIndex = _currentIndex + 1;
      if (nextIndex >= _cards.length) {
        shouldReload = true;
      } else {
        setState(() {
          _currentIndex = nextIndex;
          _answerRevealed = false;
        });
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not save rating: $error')));
    } finally {
      if (mounted && !shouldReload) setState(() => _busy = false);
    }
    if (shouldReload && mounted) {
      await _reload();
    }
  }

  Future<void> _removeCard() async {
    final card = _currentCard();
    if (card == null || _busy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Remove flashcard?'),
            content: const Text(
              'This clears the review schedule for this question. It will no '
              'longer appear in due reviews until you generate it again.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Remove'),
              ),
            ],
          ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    var shouldReload = false;
    try {
      await widget.tools.removeFlashcard(card.question.id);
      if (!mounted) return;
      shouldReload = true;
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not remove flashcard: $error')),
      );
    } finally {
      if (mounted && !shouldReload) setState(() => _busy = false);
    }
    if (shouldReload && mounted) {
      await _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    final card = _currentCard();
    final progress = _cards.isEmpty ? 0.0 : (_currentIndex + 1) / _cards.length;
    return Scaffold(
      appBar: AppBar(title: const Text('Flashcards'), centerTitle: false),
      body:
          _busy || !_loaded
              ? const Center(child: CircularProgressIndicator())
              : card == null
              ? Column(
                children: [
                  if (_subjectIds.isNotEmpty || _topicIds.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                      child: _FilterBar(
                        subjectIds: _subjectIds,
                        topicIds: _topicIds,
                        selectedSubjectId: _selectedSubjectId,
                        selectedTopicId: _selectedTopicId,
                        busy: _busy,
                        onSubjectChanged: _selectSubject,
                        onTopicChanged: _selectTopic,
                        onClear: _clearFilters,
                      ),
                    ),
                  Expanded(
                    child: _EmptyState(
                      filtersActive:
                          _selectedSubjectId != null ||
                          _selectedTopicId != null,
                      hasFlashcards:
                          _subjectIds.isNotEmpty || _topicIds.isNotEmpty,
                      onGenerate: _busy ? null : _generateFromAvailable,
                      onClear: _busy ? null : _clearFilters,
                      busy: _busy,
                    ),
                  ),
                ],
              )
              : Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${_cards.length} due',
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  color: AppPalette.ink,
                                ),
                              ),
                            ),
                            if (_selectedSubjectId == null &&
                                _selectedTopicId == null)
                              TextButton.icon(
                                onPressed:
                                    _busy ? null : _generateFromAvailable,
                                icon: const Icon(
                                  Icons.add_circle_outline_rounded,
                                  size: 18,
                                ),
                                label: const Text('Generate more'),
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        _FilterBar(
                          subjectIds: _subjectIds,
                          topicIds: _topicIds,
                          selectedSubjectId: _selectedSubjectId,
                          selectedTopicId: _selectedTopicId,
                          busy: _busy,
                          onSubjectChanged: _selectSubject,
                          onTopicChanged: _selectTopic,
                          onClear: _clearFilters,
                        ),
                        const SizedBox(height: 14),
                        LinearProgressIndicator(
                          value: progress,
                          minHeight: 6,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${_currentIndex + 1} of ${_cards.length}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppPalette.mutedInk,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 640),
                          child: Card(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  QuestionText(
                                    text: card.question.prompt,
                                    style: const TextStyle(
                                      fontSize: 21,
                                      fontWeight: FontWeight.w700,
                                      height: 1.35,
                                      color: AppPalette.ink,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                  const SizedBox(height: 20),
                                  Text(
                                    '${displaySubjectName(card.question.subjectId)} · ${card.question.topic}',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: AppPalette.oliveInk,
                                      letterSpacing: 0.6,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                  const SizedBox(height: 16),
                                  if (!_answerRevealed)
                                    FilledButton.icon(
                                      onPressed:
                                          _busy
                                              ? null
                                              : () => setState(
                                                () => _answerRevealed = true,
                                              ),
                                      icon: const Icon(
                                        Icons.visibility_rounded,
                                      ),
                                      label: Text(
                                        card.question.hasPendingAcademicReview
                                            ? 'Show review status'
                                            : 'Show answer',
                                      ),
                                    )
                                  else ...[
                                    _AnswerRevealPanel(question: card.question),
                                    const SizedBox(height: 16),
                                    const Text(
                                      'How well do you remember this?',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: AppPalette.mutedInk,
                                      ),
                                      textAlign: TextAlign.center,
                                    ),
                                    const SizedBox(height: 10),
                                    _RatingRow(
                                      busy: _busy,
                                      onAgain: () => _rate(RecallRating.again),
                                      onHard: () => _rate(RecallRating.hard),
                                      onGood: () => _rate(RecallRating.good),
                                      onEasy: () => _rate(RecallRating.easy),
                                    ),
                                    const SizedBox(height: 10),
                                    OutlinedButton.icon(
                                      onPressed: _busy ? null : _removeCard,
                                      icon: const Icon(
                                        Icons.delete_outline_rounded,
                                        size: 18,
                                      ),
                                      label: const Text(
                                        'Remove from flashcards',
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
    );
  }

  Future<void> _selectSubject(String? subjectId) async {
    setState(() {
      _selectedSubjectId = subjectId == _selectedSubjectId ? null : subjectId;
      _selectedTopicId = null;
      _currentIndex = 0;
      _answerRevealed = false;
    });
    await _reload();
  }

  Future<void> _selectTopic(String? topicId) async {
    setState(() {
      _selectedTopicId = topicId == _selectedTopicId ? null : topicId;
      _currentIndex = 0;
      _answerRevealed = false;
    });
    await _reload();
  }

  Future<void> _clearFilters() async {
    setState(() {
      _selectedSubjectId = null;
      _selectedTopicId = null;
      _currentIndex = 0;
      _answerRevealed = false;
    });
    await _reload();
  }
}

class _AnswerRevealPanel extends StatelessWidget {
  const _AnswerRevealPanel({required this.question});

  final StudyQuestion question;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppPalette.forestSoft,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppPalette.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (question.hasPendingAcademicReview) ...[
            const AcademicReviewNotice(
              compact: true,
              message:
                  'This question is quarantined pending human academic review. '
                  'Its stored answer key and explanation are withheld.',
            ),
            const SizedBox(height: 8),
          ],
          for (final option in question.options) ...[
            Builder(
              builder: (context) {
                final isCorrect =
                    !question.hasPendingAcademicReview &&
                    option.id == question.correctOptionId;
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        isCorrect
                            ? Icons.check_circle_rounded
                            : Icons.radio_button_unchecked_rounded,
                        size: 18,
                        color:
                            isCorrect
                                ? AppPalette.oliveInk
                                : AppPalette.mutedInk,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: QuestionOptionText(
                          prefix: '${option.id}. ',
                          text: option.text,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight:
                                isCorrect ? FontWeight.w700 : FontWeight.normal,
                            color:
                                isCorrect
                                    ? AppPalette.forestDeep
                                    : AppPalette.ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
          if (question.explanationForDisplay case final explanation?) ...[
            const SizedBox(height: 10),
            const Divider(height: 1),
            const SizedBox(height: 10),
            Text(
              explanation,
              style: const TextStyle(
                fontSize: 13,
                height: 1.4,
                color: AppPalette.ink,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({
    required this.subjectIds,
    required this.topicIds,
    required this.selectedSubjectId,
    required this.selectedTopicId,
    required this.busy,
    required this.onSubjectChanged,
    required this.onTopicChanged,
    required this.onClear,
  });

  final List<String> subjectIds;
  final List<String> topicIds;
  final String? selectedSubjectId;
  final String? selectedTopicId;
  final bool busy;
  final void Function(String? subjectId) onSubjectChanged;
  final void Function(String? topicId) onTopicChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (subjectIds.isNotEmpty || topicIds.isNotEmpty) ...[
          const Text(
            'Filter',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: AppPalette.mutedInk,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilterChip(
                selected: selectedSubjectId == null && selectedTopicId == null,
                label: const Text('All'),
                onSelected: busy ? null : (_) => onClear(),
              ),
              ...subjectIds.map(
                (subjectId) => FilterChip(
                  selected: selectedSubjectId == subjectId,
                  label: Text(displaySubjectName(subjectId)),
                  onSelected: busy ? null : (_) => onSubjectChanged(subjectId),
                ),
              ),
              ...topicIds.map(
                (topicId) => FilterChip(
                  selected: selectedTopicId == topicId,
                  label: Text(topicId),
                  onSelected: busy ? null : (_) => onTopicChanged(topicId),
                ),
              ),
              if (selectedSubjectId != null || selectedTopicId != null)
                OutlinedButton(
                  onPressed: busy ? null : onClear,
                  child: const Text('Clear'),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _RatingRow extends StatelessWidget {
  const _RatingRow({
    required this.busy,
    required this.onAgain,
    required this.onHard,
    required this.onGood,
    required this.onEasy,
  });

  final bool busy;
  final VoidCallback onAgain;
  final VoidCallback onHard;
  final VoidCallback onGood;
  final VoidCallback onEasy;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: busy ? null : onAgain,
            icon: const Icon(Icons.close_rounded, size: 20),
            label: const Text('Again'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppPalette.terracotta,
              minimumSize: const Size(0, 44),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: busy ? null : onHard,
            icon: const Icon(Icons.remove_rounded, size: 20),
            label: const Text('Hard'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 44),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: busy ? null : onGood,
            icon: const Icon(Icons.check_rounded, size: 20),
            label: const Text('Good'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppPalette.oliveInk,
              minimumSize: const Size(0, 44),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: busy ? null : onEasy,
            icon: const Icon(Icons.local_fire_department_rounded, size: 20),
            label: const Text('Easy'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppPalette.deepBlue,
              minimumSize: const Size(0, 44),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
        ),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.filtersActive,
    required this.hasFlashcards,
    required this.onGenerate,
    required this.onClear,
    required this.busy,
  });

  /// True when a subject and/or topic filter is applied, so an empty result
  /// means "nothing matches the filter" rather than "the deck is empty".
  final bool filtersActive;

  /// True when at least one flashcard exists at all.
  final bool hasFlashcards;

  final VoidCallback? onGenerate;
  final VoidCallback? onClear;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    if (filtersActive) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.filter_alt_off_rounded,
                size: 72,
                color: AppPalette.mutedInk,
              ),
              const SizedBox(height: 16),
              const Text(
                'No cards match this filter',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: AppPalette.ink,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'There are no due flashcards for the selected subject or topic. '
                'Try another filter or clear it.',
                style: TextStyle(
                  fontSize: 14,
                  color: AppPalette.mutedInk,
                  height: 1.4,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              OutlinedButton.icon(
                onPressed: busy ? null : onClear,
                icon: const Icon(Icons.filter_alt_off_rounded),
                label: const Text('Clear filters'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(200, 48),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ],
          ),
        ),
      );
    }
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.style_rounded,
              size: 72,
              color: AppPalette.mutedInk,
            ),
            const SizedBox(height: 16),
            Text(
              hasFlashcards ? 'No flashcards due' : 'No flashcards yet',
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: AppPalette.ink,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Generate flashcards from your questions, then review them here.',
              style: TextStyle(
                fontSize: 14,
                color: AppPalette.mutedInk,
                height: 1.4,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: busy ? null : onGenerate,
              icon: const Icon(Icons.add_circle_outline_rounded),
              label: const Text('Generate flashcards'),
              style: FilledButton.styleFrom(
                minimumSize: const Size(200, 48),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
