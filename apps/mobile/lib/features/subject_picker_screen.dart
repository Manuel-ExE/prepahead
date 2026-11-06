import 'package:flutter/material.dart';

import '../app_palette.dart';
import '../data/study_repository.dart';
import '../models/study_models.dart';
import '../widgets/playful_ui.dart';

class SubjectPickerScreen extends StatefulWidget {
  const SubjectPickerScreen({super.key, required this.repository});

  final StudyRepository repository;

  @override
  State<SubjectPickerScreen> createState() => _SubjectPickerScreenState();
}

class _SubjectPickerScreenState extends State<SubjectPickerScreen> {
  late final Future<List<SubjectInfo>> _subjects;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _subjects = widget.repository.availableSubjects();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Choose a subject')),
    body: FutureBuilder<List<SubjectInfo>>(
      future: _subjects,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return EmptyStatePanel(
            icon: Icons.error_outline_rounded,
            title: 'Could not load subjects',
            message: '${snapshot.error}',
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final subjects =
            snapshot.data!
                .where(
                  (subject) => subject.name.toLowerCase().contains(
                    _query.trim().toLowerCase(),
                  ),
                )
                .toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Find a subject to practise',
                    style: TextStyle(
                      color: AppPalette.ink,
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 7),
                  const Text(
                    'Choose from the subjects available in your offline question pack.',
                    style: TextStyle(color: AppPalette.mutedInk, height: 1.4),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    onChanged: (value) => setState(() => _query = value),
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: 'Search subjects',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon:
                          _query.isEmpty
                              ? null
                              : IconButton(
                                tooltip: 'Clear search',
                                onPressed: () => setState(() => _query = ''),
                                icon: const Icon(Icons.close_rounded),
                              ),
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child:
                  subjects.isEmpty
                      ? EmptyStatePanel(
                        icon:
                            _query.isEmpty
                                ? Icons.menu_book_outlined
                                : Icons.search_off_rounded,
                        title:
                            _query.isEmpty
                                ? 'No subjects offline yet'
                                : 'No match for “$_query”',
                        message:
                            _query.isEmpty
                                ? 'Your offline pack has no subjects yet. Check that the app finished loading its starter questions.'
                                : 'Try another spelling, or clear the search to see every subject in your pack.',
                        actionLabel: _query.isEmpty ? null : 'Clear search',
                        onAction:
                            _query.isEmpty
                                ? null
                                : () => setState(() => _query = ''),
                      )
                      : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                        itemCount: subjects.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 9),
                        itemBuilder: (context, index) {
                          final subject = subjects[index];
                          final sparse = subject.questionCount < 5;
                          return Card(
                            child: ListTile(
                              onTap:
                                  () => Navigator.of(context).pop(subject.id),
                              leading: CircleAvatar(
                                backgroundColor: AppPalette.oliveTint,
                                child: Icon(
                                  _iconForSubject(subject.id),
                                  color: AppPalette.oliveInk,
                                ),
                              ),
                              title: Text(
                                subject.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              subtitle: Text(
                                sparse
                                    ? '${subject.questionCount} demo questions · short set — great for a quick warm-up'
                                    : '${subject.questionCount} demo questions available offline',
                              ),
                              trailing: const Icon(Icons.chevron_right_rounded),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 15,
                                vertical: 5,
                              ),
                            ),
                          );
                        },
                      ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: Text(
                'These are original demonstration questions, not official JAMB past questions.',
                style: TextStyle(
                  color: AppPalette.mutedInk,
                  fontSize: 12,
                  height: 1.35,
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
}

IconData _iconForSubject(String id) => switch (id) {
  'use-of-english' => Icons.menu_book_outlined,
  'mathematics' => Icons.calculate_outlined,
  'physics' => Icons.bolt_outlined,
  'chemistry' => Icons.science_outlined,
  _ => Icons.school_outlined,
};
