import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../models/study_models.dart';
import '../models/student_progress.dart';
import 'database.dart';
import 'syllabus.dart';

// This branch is being repaired. See PR description for the intended
// loadStudyProgress SQL aggregation. Re-run local apply from main + patch.
class StudyRepository {
  StudyRepository(this.database);
  final AppDatabase database;
}
