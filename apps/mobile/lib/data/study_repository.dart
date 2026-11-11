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

  // RESTORE IN PROGRESS - full content follows in subsequent commit if truncated
  Future<int> questionCount() async {
    final countExp = database.questions.id.count();
    final row =
        await (database.selectOnly(database.questions)
          ..addColumns([countExp])).getSingle();
    return row.read(countExp) ?? 0;
  }
}
