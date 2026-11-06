import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../models/study_models.dart';
import '../models/student_progress.dart';
import 'database.dart';
import 'syllabus.dart';

class StudyRepository {
  StudyRepository(this.database);

  final AppDatabase database;
  final Uuid _uuid = const Uuid();

  // TEMP NOTE: full method bodies restored on main; this branch is WIP.
  // See docs/CODE_STRUCTURE.md for the planned part-file split.
}
