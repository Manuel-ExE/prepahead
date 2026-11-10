import 'package:flutter/material.dart';

import '../models/question.dart';
import '../services/progress_service.dart';
import '../services/quiz_loader.dart';

/// Spaced-repetition review of bookmarked questions, one card at a time.
class FlashcardScreen extends StatefulWidget {
  const FlashcardScreen({super.key});

  @override
  State<FlashcardScreen> createState() => _FlashcardScreenState();
}

class _FlashcardScreenState extends State<FlashcardScreen> {
  List<Question> _deck = [];
  bool _loading = true;
  bool _revealed = false;
  int _index = 0;
  int _reviewed = 0;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _loadDeck();
  }

  Future<void> _loadDeck() async {
    final bank = await QuizLoader.loadBank();
    final dueIds = await ProgressService.dueFlashcardIds();
    final byId = {for (final q in bank) q.id: q};
    final due = dueIds.map((id) => byId[id]).whereType<Question>().toList();
    if (!mounted) return;
    setState(() {
      _deck = due;
      _loading = false;
    });
  }

  Question? get _current => _index < _deck.length ? _deck[_index] : null;

  Future<void> _grade(bool remembered) async {
    final q = _current;
    if (q == null) return;
    await ProgressService.reviewFlashcard(q.id, remembered);
    if (!mounted) return;
    setState(() {
      _revealed = false;
      _reviewed++;
      if (_index + 1 >= _deck.length) {
        _finished = true;
      } else {
        _index++;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Flashcards')),
      body:
          _loading
              ? const Center(child: CircularProgressIndicator())
              : _deck.isEmpty
              ? _buildEmpty(cs)
              : _finished
              ? _buildComplete(cs)
              : _buildCard(cs),
    );
  }

  Widget _buildEmpty(ColorScheme cs) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.auto_stories_outlined, size: 64, color: cs.primary),
            const SizedBox(height: 16),
            Text(
              'Nothing to review right now. Bookmark questions and come back when they\'re due.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              'Cards you bookmark resurface on a spaced schedule: after 1, 3, 7, 16 and 35 days, so you remember them long term.',
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildComplete(ColorScheme cs) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.celebration_outlined, size: 64, color: cs.primary),
            const SizedBox(height: 16),
            Text(
              'Review complete!',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text(
              'You reviewed $_reviewed ${_reviewed == 1 ? 'card' : 'cards'}. They will come back on their next due date.',
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Done'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCard(ColorScheme cs) {
    final q = _current!;
    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Card ${_index + 1} of ${_deck.length}',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                ),
                Text(
                  '$_reviewed reviewed',
                  style: Theme.of(
                    context,
                  ).textTheme.labelMedium?.copyWith(color: cs.onSurfaceVariant),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: LinearProgressIndicator(
              value: (_index + 1) / _deck.length,
              minHeight: 6,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                width: double.infinity,
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            Chip(
                              label: Text(q.subject),
                              labelStyle: const TextStyle(fontSize: 12),
                              visualDensity: VisualDensity.compact,
                            ),
                            Chip(
                              label: Text(q.topic),
                              labelStyle: const TextStyle(fontSize: 12),
                              visualDensity: VisualDensity.compact,
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          q.text,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        if (_revealed) ...[
                          const SizedBox(height: 16),
                          for (var i = 0; i < q.options.length; i++)
                            _optionRow(q, i, cs),
                          if (q.explanation.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: cs.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                q.explanation,
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ),
                          ],
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child:
                _revealed
                    ? Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _grade(false),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.red.shade700,
                              side: BorderSide(color: Colors.red.shade300),
                            ),
                            icon: const Icon(Icons.close),
                            label: const Text('Forgot'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () => _grade(true),
                            icon: const Icon(Icons.check),
                            label: const Text('Got it'),
                          ),
                        ),
                      ],
                    )
                    : SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () => setState(() => _revealed = true),
                        child: const Text('Show answer'),
                      ),
                    ),
          ),
        ],
      ),
    );
  }

  Widget _optionRow(Question q, int i, ColorScheme cs) {
    final isCorrect = i == q.answerIndex;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: isCorrect ? Colors.green.withOpacity(0.12) : null,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isCorrect ? Colors.green : cs.outlineVariant,
          ),
        ),
        child: Row(
          children: [
            if (isCorrect)
              const Padding(
                padding: EdgeInsets.only(right: 8),
                child: Icon(Icons.check_circle, color: Colors.green, size: 18),
              ),
            Expanded(
              child: Text(
                '${String.fromCharCode(65 + i)}. ${q.options[i]}',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
