import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../models/onboarding.dart';
import '../models/study_models.dart';
import '../models/student_progress.dart';
import 'database.dart';
import 'syllabus.dart';

class StudyRepository {
  StudyRepository(this.database);

  final AppDatabase database;
  final Uuid _uuid = const Uuid();

  /// Adds newly bundled IDs without rewriting question rows used by attempts.
  /// Content corrections should receive a new stable ID.
  Future<void> syncBundledQuestions(List<StudyQuestion> samples) async {
    await database.transaction(() async {
      await database.batch((batch) {
        batch.insertAll(
          database.questions,
          samples.map(
            (question) => QuestionsCompanion.insert(
              id: question.id,
              exam: const Value('JAMB_UTME'),
              subjectId: question.subjectId,
              topic: question.topic,
              prompt: question.prompt,
              optionsJson: jsonEncode(
                question.options.map((option) => option.toJson()).toList(),
              ),
              correctOptionId: question.correctOptionId,
              explanation: question.explanation,
              sourceLabel: question.sourceLabel,
              schemaVersion: const Value(1),
            ),
          ),
          mode: InsertMode.insertOrIgnore,
        );
      });
    });
  }
}
