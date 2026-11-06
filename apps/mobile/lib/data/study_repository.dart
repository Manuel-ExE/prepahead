import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../models/study_models.dart';
import '../models/student_progress.dart';
import 'database.dart';
import 'syllabus.dart';

part 'study_repository_questions.dart';
part 'study_repository_settings.dart';
part 'study_repository_cloud.dart';
part 'study_repository_progress.dart';
part 'study_repository_sessions.dart';

/// Local study data access for PrepAhead.
///
/// Implementation is split across part files by domain:
/// questions, settings, cloud sync snapshot, progress analytics, sessions.
class StudyRepository {
  StudyRepository(this.database);

  final AppDatabase database;
  final Uuid _uuid = const Uuid();

