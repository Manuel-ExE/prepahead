import 'package:flutter/material.dart';

import '../app_palette.dart';
import '../data/study_repository.dart';
import '../models/study_models.dart';
import '../widgets/question_renderer.dart';
import 'practice_session_screen.dart';

/// Screen for managing globally bookmarked questions.
///
/// Students can filter by subject, remove a bookmark, or reopen a saved
/// question in a new practice session. Bookmarks live in local SQLite so they
/// work offline and survive app restarts.
class BookmarksScreen extends StatefulWidget {
  const BookmarksScreen({super.key, required this.repository});

  final StudyRepository repository;

  @override
  State<BookmarksScreen> createState() => _BookmarksScreenState();
}

typedef _BookmarksData =
    ({List<BookmarkEntry> entries, List<String> subjectIds});

class _BookmarksScreenState extends State<BookmarksScreen> {
  late Future<_BookmarksData> _bookmarks;
  String? _selectedSubjectId;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _bookmarks = _loadBookmarks();
  }

  Future<_BookmarksData> _loadBookmarks() async {
    final results = await Future.wait<Object>([
      widget.repository.loadBookmarks(subjectId: _selectedSubjectId),
      widget.repository.bookmarkSubjectIds(),
    ]);
    return (
      entries: results[0] as List<BookmarkEntry>,
      subjectIds: results[1] as List<String>,
    );
  }

  void _refresh() {
    if (!mounted) return;
    setState(() {
      _bookmarks = _loadBookmarks();
    });
  }

  Future<void> _toggleBookmark(String questionId) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.repository.toggleBookmark(questionId);
      if (!mounted) return;
      _refresh();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not update bookmark: $error')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reopenQuestion(StudyQuestion question) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final session = await widget.repository.startSessionForQuestions(
        questionIds: [question.id],
      );
      if (!mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder:
              (_) => PracticeSessionScreen(
                repository: widget.repository,
                sessionId: session.id,
              ),
        ),
      );
      if (mounted) _refresh();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not reopen question: $error')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Bookmarks'), centerTitle: false),
      body: FutureBuilder<_BookmarksData>(
        future: _bookmarks,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Text('Could not load your bookmarks: ${snapshot.error}'),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final data = snapshot.data!;
          final entries = data.entries;
          final subjectIds = data.subjectIds;
          if (entries.isEmpty && subjectIds.isEmpty) {
            return const _EmptyBookmarks();
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text(
                          'Filter by subject',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppPalette.mutedInk,
                          ),
                        ),
                        const Spacer(),
                        if (_selectedSubjectId != null)
                          TextButton(
                            onPressed:
                                _busy
                                    ? null
                                    : () {
                                      _selectedSubjectId = null;
                                      _refresh();
                                    },
                            child: const Text('Clear'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 40,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          _SubjectChip(
                            label: 'All',
                            selected: _selectedSubjectId == null,
                            onPressed:
                                _busy
                                    ? null
                                    : () {
                                      _selectedSubjectId = null;
                                      _refresh();
                                    },
                          ),
                          ...subjectIds.map(
                            (subjectId) => _SubjectChip(
                              label: _subjectName(subjectId),
                              selected: _selectedSubjectId == subjectId,
                              onPressed:
                                  _busy
                                      ? null
                                      : () {
                                        _selectedSubjectId = subjectId;
                                        _refresh();
                                      },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child:
                    entries.isEmpty
                        ? const _EmptyBookmarks()
                        : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                          itemCount: entries.length,
                          separatorBuilder:
                              (_, __) => const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final entry = entries[index];
                            return _BookmarkCard(
                              entry: entry,
                              repository: widget.repository,
                              onToggle: _toggleBookmark,
                              onReopen: _reopenQuestion,
                              busy: _busy,
                            );
                          },
                        ),
              ),
            ],
          );
        },
      ),
    );
  }

  String _subjectName(String subjectId) {
    switch (subjectId) {
      case 'use-of-english':
        return 'Use of English';
      case 'mathematics':
        return 'Mathematics';
      case 'physics':
        return 'Physics';
      case 'chemistry':
        return 'Chemistry';
      case 'biology':
        return 'Biology';
      case 'english-language':
        return 'English Language';
      case 'literature-in-english':
        return 'Literature in English';
      case 'government':
        return 'Government';
      case 'history':
        return 'History';
      case 'geography':
        return 'Geography';
      case 'economics':
        return 'Economics';
      case 'commerce':
        return 'Commerce';
      case 'accounting':
        return 'Accounting';
      case 'agricultural-science':
        return 'Agricultural Science';
      case 'civic-education':
        return 'Civic Education';
      case 'christian-religious-studies':
        return 'Christian Religious Studies';
      case 'islamic-religious-studies':
        return 'Islamic Religious Studies';
      case 'yoruba':
        return 'Yoruba';
      case 'igbo':
        return 'Igbo';
      case 'hausa':
        return 'Hausa';
      default:
        return subjectId
            .split('-')
            .map(
              (word) =>
                  word.isEmpty
                      ? word
                      : '${word[0].toUpperCase()}${word.substring(1)}',
            )
            .join(' ');
    }
  }
}

class _SubjectChip extends StatelessWidget {
  const _SubjectChip({
    required this.label,
    required this.selected,
    required this.onPressed,
  });

  final String label;
  final bool selected;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: FilterChip(
        selected: selected,
        label: Text(label),
        onSelected: (_) => onPressed?.call(),
        selectedColor: AppPalette.oliveTint,
        checkmarkColor: AppPalette.oliveInk,
        backgroundColor: AppPalette.surface,
        side: BorderSide(
          color: selected ? AppPalette.oliveInk : AppPalette.outline,
        ),
        labelStyle: TextStyle(
          color: selected ? AppPalette.oliveInk : AppPalette.mutedInk,
          fontWeight: selected ? FontWeight.w700 : FontWeight.normal,
        ),
      ),
    );
  }
}

class _BookmarkCard extends StatelessWidget {
  const _BookmarkCard({
    required this.entry,
    required this.repository,
    required this.onToggle,
    required this.onReopen,
    required this.busy,
  });

  final BookmarkEntry entry;
  final StudyRepository repository;
  final Future<void> Function(String questionId) onToggle;
  final Future<void> Function(StudyQuestion question) onReopen;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final question = entry.question;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 5),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${_subjectName(question.subjectId)} · ${question.topic}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppPalette.oliveInk,
                          letterSpacing: 0.6,
                        ),
                      ),
                      const SizedBox(height: 6),
                      QuestionText(
                        text: question.prompt,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                          height: 1.3,
                          color: AppPalette.ink,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Bookmarked ${_ago(entry.createdAtMs)}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppPalette.mutedInk,
                        ),
                      ),
                    ],
                  ),
                ),
                Column(
                  children: [
                    IconButton(
                      icon: const Icon(
                        Icons.bookmark_rounded,
                        color: AppPalette.oliveInk,
                      ),
                      tooltip: 'Remove bookmark',
                      onPressed: busy ? null : () => onToggle(question.id),
                      constraints: const BoxConstraints(),
                      padding: EdgeInsets.zero,
                      iconSize: 24,
                    ),
                    const SizedBox(height: 6),
                    FilledButton.icon(
                      onPressed: busy ? null : () => onReopen(question),
                      icon: const Icon(Icons.play_arrow_rounded, size: 18),
                      label: const Text('Reopen'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(88, 36),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        textStyle: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: busy ? null : () => onReopen(question),
                child: const Text('Open question'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _subjectName(String subjectId) {
    switch (subjectId) {
      case 'use-of-english':
        return 'Use of English';
      default:
        return subjectId
            .split('-')
            .map(
              (word) =>
                  word.isEmpty
                      ? word
                      : '${word[0].toUpperCase()}${word.substring(1)}',
            )
            .join(' ');
    }
  }

  String _ago(int createdAtMs) {
    final minutes =
        ((DateTime.now().millisecondsSinceEpoch - createdAtMs) / 60000).round();
    if (minutes < 1) return 'just now';
    if (minutes < 60) return '$minutes minutes ago';
    final hours = (minutes / 60).round();
    if (hours < 24) return '$hours hours ago';
    final days = (hours / 24).round();
    return '$days days ago';
  }
}

class _EmptyBookmarks extends StatelessWidget {
  const _EmptyBookmarks();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.bookmark_border_rounded,
              size: 80,
              color: AppPalette.mutedInk,
            ),
            SizedBox(height: 16),
            Text(
              'No bookmarks yet',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: AppPalette.ink,
              ),
            ),
            SizedBox(height: 8),
            Text(
              'Save questions you want to revisit while practising or reviewing answers.',
              style: TextStyle(
                fontSize: 14,
                color: AppPalette.mutedInk,
                height: 1.4,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
