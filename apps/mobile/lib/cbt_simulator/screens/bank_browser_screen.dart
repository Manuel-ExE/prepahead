import 'package:flutter/material.dart';

import '../models/question.dart';
import '../services/progress_service.dart';
import '../services/quiz_loader.dart';

/// Browses the question bank with answers and explanations.
/// With [bookmarksOnly] it shows the student's saved bookmarks instead.
class BankBrowserScreen extends StatefulWidget {
  final bool bookmarksOnly;

  const BankBrowserScreen({super.key, this.bookmarksOnly = false});

  @override
  State<BankBrowserScreen> createState() => _BankBrowserScreenState();
}

class _BankBrowserScreenState extends State<BankBrowserScreen> {
  List<Question> _bank = [];
  Set<int> _bookmarks = {};
  Map<int, String> _notes = {};
  bool _loading = true;
  String _subject = 'All subjects';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final bank = await QuizLoader.loadBank();
    final progress = await ProgressService.load();
    if (!mounted) return;
    setState(() {
      _bank = bank;
      _bookmarks = progress.bookmarks;
      _notes = progress.notes;
      _loading = false;
    });
  }

  List<Question> get _filtered {
    final subjects = _bank.map((q) => q.subject).toSet().toList()..sort();
    var list =
        (_subject == 'All subjects')
            ? _bank
            : _bank.where((q) => q.subject == _subject).toList();
    if (widget.bookmarksOnly) {
      list = list.where((q) => _bookmarks.contains(q.id)).toList();
    }
    return list;
  }

  Future<void> _toggle(int id) async {
    final added = await ProgressService.toggleBookmark(id);
    setState(() {
      added ? _bookmarks.add(id) : _bookmarks.remove(id);
    });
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
    final subjects = _bank.map((q) => q.subject).toSet().toList()..sort();

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.bookmarksOnly ? 'Bookmarks' : 'Question bank'),
      ),
      body:
          _loading
              ? const Center(child: CircularProgressIndicator())
              : Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: DropdownButtonFormField<String>(
                      value: _subject,
                      decoration: const InputDecoration(
                        labelText: 'Subject',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      items:
                          ['All subjects', ...subjects]
                              .map(
                                (s) =>
                                    DropdownMenuItem(value: s, child: Text(s)),
                              )
                              .toList(),
                      onChanged:
                          (v) => setState(() => _subject = v ?? _subject),
                    ),
                  ),
                  Expanded(
                    child:
                        _filtered.isEmpty
                            ? Center(
                              child: Text(
                                widget.bookmarksOnly
                                    ? 'No bookmarks yet. Tap the bookmark icon during a test or practice to save questions here.'
                                    : 'No questions for this subject.',
                              ),
                            )
                            : ListView.builder(
                              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                              itemCount: _filtered.length,
                              itemBuilder: (context, i) {
                                final q = _filtered[i];
                                final bookmarked = _bookmarks.contains(q.id);
                                final note = _notes[q.id] ?? '';
                                return Card(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  child: ExpansionTile(
                                    title: Text(
                                      '${q.subject} - ${q.topic}',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    subtitle: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          q.text,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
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
                                    trailing: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        IconButton(
                                          icon: Icon(
                                            note.isNotEmpty
                                                ? Icons.sticky_note_2
                                                : Icons.sticky_note_2_outlined,
                                            color:
                                                note.isNotEmpty
                                                    ? cs.secondary
                                                    : null,
                                            size: 20,
                                          ),
                                          tooltip: 'Personal note',
                                          onPressed: () => _editNote(q),
                                        ),
                                        IconButton(
                                          icon: Icon(
                                            bookmarked
                                                ? Icons.bookmark
                                                : Icons.bookmark_border,
                                            color:
                                                bookmarked ? cs.primary : null,
                                          ),
                                          onPressed: () => _toggle(q.id),
                                        ),
                                      ],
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
                                          style:
                                              Theme.of(
                                                context,
                                              ).textTheme.bodyLarge,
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
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            bottom: 6,
                                          ),
                                          child: Row(
                                            children: [
                                              Icon(
                                                j == q.answerIndex
                                                    ? Icons.check_circle
                                                    : Icons
                                                        .radio_button_unchecked,
                                                size: 16,
                                                color:
                                                    j == q.answerIndex
                                                        ? Colors.green
                                                        : cs.outline,
                                              ),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: Text(q.options[j]),
                                              ),
                                            ],
                                          ),
                                        ),
                                      if (q.explanation.isNotEmpty) ...[
                                        const SizedBox(height: 8),
                                        Container(
                                          width: double.infinity,
                                          padding: const EdgeInsets.all(12),
                                          decoration: BoxDecoration(
                                            color: cs.secondaryContainer,
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                          ),
                                          child: Text(
                                            'Explanation: ${q.explanation}',
                                            style: const TextStyle(
                                              fontStyle: FontStyle.italic,
                                            ),
                                          ),
                                        ),
                                      ],
                                      const SizedBox(height: 8),
                                    ],
                                  ),
                                );
                              },
                            ),
                  ),
                ],
              ),
    );
  }
}
