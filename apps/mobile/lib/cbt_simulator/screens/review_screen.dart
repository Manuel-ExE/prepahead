import 'package:flutter/material.dart';

import '../models/attempt.dart';
import '../models/question.dart';
import '../services/progress_service.dart';

class ReviewScreen extends StatefulWidget {
  final List<AnswerRecord> records;

  const ReviewScreen({super.key, required this.records});

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  Map<int, String> _notes = {};

  @override
  void initState() {
    super.initState();
    _loadNotes();
  }

  Future<void> _loadNotes() async {
    final progress = await ProgressService.load();
    if (!mounted) return;
    setState(() => _notes = progress.notes);
  }

  /// Opens the personal-note dialog for [q]; Save persists the text,
  /// Remove clears the note.
  Future<void> _editNote(Question q) async {
    final controller = TextEditingController(text: _notes[q.id] ?? '');
    final saved = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Personal note'),
            content: TextField(
              controller: controller,
              maxLines: 5,
              autofocus: true,
              decoration: const InputDecoration(
                hintText: 'Write a reminder for this question...',
                border: OutlineInputBorder(),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Remove'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Save'),
              ),
            ],
          ),
    );
    final text = controller.text.trim();
    controller.dispose();
    if (saved == null || !mounted) return;
    await ProgressService.saveNote(q.id, saved ? text : '');
    if (!mounted) return;
    setState(() {
      if (saved && text.isNotEmpty) {
        _notes[q.id] = text;
      } else {
        _notes.remove(q.id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Review answers')),
      body: ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: widget.records.length,
        itemBuilder: (context, i) {
          final r = widget.records[i];
          final q = r.question;
          final note = _notes[q.id] ?? '';
          return Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ExpansionTile(
              backgroundColor:
                  r.isCorrect
                      ? Colors.green.withOpacity(0.06)
                      : Colors.red.withOpacity(0.06),
              collapsedBackgroundColor:
                  r.isCorrect
                      ? Colors.green.withOpacity(0.06)
                      : Colors.red.withOpacity(0.06),
              leading: Icon(
                r.isCorrect ? Icons.check_circle : Icons.cancel,
                color: r.isCorrect ? Colors.green : Colors.red,
              ),
              title: Text(
                'Q${i + 1}. ${q.subject} - ${q.topic}',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(q.text, maxLines: 2, overflow: TextOverflow.ellipsis),
                  if (note.isNotEmpty)
                    Text(
                      'My note: $note',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                ],
              ),
              trailing: IconButton(
                icon: Icon(
                  note.isNotEmpty
                      ? Icons.sticky_note_2
                      : Icons.sticky_note_2_outlined,
                  color: note.isNotEmpty ? cs.secondary : null,
                  size: 20,
                ),
                tooltip: 'Personal note',
                onPressed: () => _editNote(q),
              ),
              childrenPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 8,
              ),
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    q.text,
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                ),
                if (note.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'My note: $note',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                for (var j = 0; j < q.options.length; j++)
                  _optionRow(q, j, r, cs),
                if (q.explanation.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: cs.secondaryContainer,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      'Explanation: ${q.explanation}',
                      style: const TextStyle(fontStyle: FontStyle.italic),
                    ),
                  ),
                ],
                const SizedBox(height: 8),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _optionRow(Question q, int j, AnswerRecord r, ColorScheme cs) {
    final isCorrectOption = j == q.answerIndex;
    final isSelected = r.selectedIndex == j;
    Color? bg;
    IconData? icon;
    if (isCorrectOption) {
      bg = Colors.green.withOpacity(0.12);
      icon = Icons.check;
    } else if (isSelected) {
      bg = Colors.red.withOpacity(0.12);
      icon = Icons.close;
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color:
              isCorrectOption
                  ? Colors.green
                  : isSelected
                  ? Colors.red
                  : cs.outlineVariant,
        ),
      ),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(
              icon,
              size: 16,
              color: isCorrectOption ? Colors.green : Colors.red,
            ),
            const SizedBox(width: 8),
          ],
          Expanded(child: Text(q.options[j])),
          if (isSelected && !isCorrectOption)
            const Text(
              'Your answer',
              style: TextStyle(fontSize: 11, color: Colors.red),
            ),
          if (isCorrectOption)
            const Text(
              'Correct',
              style: TextStyle(fontSize: 11, color: Colors.green),
            ),
        ],
      ),
    );
  }
}
