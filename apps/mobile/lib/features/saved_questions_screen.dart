import 'package:flutter/material.dart';

import '../app_palette.dart';
import '../data/study_repository.dart';
import '../models/study_models.dart';

class SavedQuestionsScreen extends StatefulWidget {
  const SavedQuestionsScreen({super.key, required this.repository});

  final StudyRepository repository;

  @override
  State<SavedQuestionsScreen> createState() => _SavedQuestionsScreenState();
}

class _SavedQuestionsScreenState extends State<SavedQuestionsScreen> {
  late Future<List<StudyQuestion>> _future;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _future = widget.repository.loadBookmarkedQuestions();
  }

  Future<void> _remove(StudyQuestion question) async {
    await widget.repository.unbookmarkQuestion(question.id);
    if (!mounted) return;
    setState(_reload);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Removed from Saved questions.')),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Saved questions')),
    body: FutureBuilder<List<StudyQuestion>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Text('Could not load saved questions. ${snapshot.error}'),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final questions = snapshot.data!;
        if (questions.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(28),
              child: Text(
                'No saved questions yet. Use the bookmark action while practising to keep a question here for later.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppPalette.mutedInk, height: 1.45),
              ),
            ),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          itemCount: questions.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final question = questions[index];
            return Card(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            question.subjectId
                                .replaceAll('-', ' ')
                                .toUpperCase(),
                            style: const TextStyle(
                              color: AppPalette.oliveInk,
                              fontWeight: FontWeight.w700,
                              fontSize: 11,
                              letterSpacing: .6,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            question.prompt,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              height: 1.3,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            'Saved · ${question.topic}',
                            style: const TextStyle(
                              color: AppPalette.mutedInk,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Remove bookmark',
                      onPressed: () => _remove(question),
                      icon: const Icon(Icons.bookmark_rounded),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    ),
  );
}
