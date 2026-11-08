import 'dart:async';

import 'package:flutter/material.dart';

import '../app_palette.dart';
import '../data/cloud_sync_service.dart';
import '../data/firestore_leaderboard_service.dart';
import '../data/study_repository.dart';
import '../models/study_models.dart';
import '../models/student_progress.dart';
import 'coverage_screen.dart';
import 'leaderboard_screen.dart';
import 'mock_exam_screen.dart';
import 'mock_setup_screen.dart';
import 'practice_session_screen.dart';
import 'student_goals_screen.dart';
import 'study_session_setup_screen.dart';
import 'subject_picker_screen.dart';
import 'settings_screen.dart';
import '../widgets/playful_ui.dart';

part 'home_widgets.dart';

class PrepAheadHome extends StatefulWidget {
  const PrepAheadHome({
    super.key,
    required this.repository,
    this.leaderboardService,
  });
  final StudyRepository repository;
  final FirestoreLeaderboardService? leaderboardService;

  @override
  State<PrepAheadHome> createState() => _PrepAheadHomeState();
}
