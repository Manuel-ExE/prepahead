import 'dart:async';
import 'dart:isolate';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'data/database.dart';
import 'data/firebase_backend_config.dart';
import 'data/firestore_leaderboard_service.dart';
import 'data/question_pack_validator.dart';
import 'data/study_repository.dart';
import 'features/home_screen.dart';
import 'features/welcome_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final database = AppDatabase();
  final repository = StudyRepository(database);
  final questionPackStartup = _syncQuestionPack(repository);
  runApp(PrepAheadApp(
    repository: repository,
    questionPackStartup: questionPackStartup,
  ));
}

/// Imports the bundled question pack without blocking the UI thread.
///
/// Warm launches skip the work entirely: the fingerprint check only needs a
/// single cheap pass over the asset string, and the JSON is decoded on a
/// background isolate so cold launches never jank or ANR on low-end devices.
Future<void> _syncQuestionPack(StudyRepository repository) async {
  final source = await rootBundle.loadString('assets/questions.json');
  if (await repository.isBundledPackSynced(packSource: source)) return;
  final questions = await Isolate.run(() => parseQuestionPack(source));
  await repository.syncBundledQuestions(questions);
  await repository.markBundledPackSynced(packSource: source);
}

class PrepAheadApp extends StatefulWidget {
  const PrepAheadApp({
    super.key,
    required this.repository,
    this.leaderboardService,
    this.questionPackStartup,
  });

  final StudyRepository repository;
  final FirestoreLeaderboardService? leaderboardService;
  final Future<void>? questionPackStartup;

  @override
  State<PrepAheadApp> createState() => _PrepAheadAppState();
}

class _PrepAheadAppState extends State<PrepAheadApp> {
  FirestoreLeaderboardService? _leaderboardService;

  @override
  void initState() {
    super.initState();
    _leaderboardService = widget.leaderboardService;
    if (_leaderboardService == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_initializeLeaderboard());
      });
    }
  }

  Future<void> _initializeLeaderboard() async {
    try {
      if (await FirebaseBackendConfig.initializeIfConfigured() == null) {
        return;
      }
      if (mounted) {
        setState(() => _leaderboardService = FirestoreLeaderboardService());
      }
    } catch (error) {
      debugPrint(
          'Firebase leaderboard unavailable; continuing offline: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF172A3A);
    const orange = Color(0xFFDB5A25);
    const paper = Color(0xFFFBF5EB);
    return MaterialApp(
      title: 'PrepAhead',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
            seedColor: orange, primary: orange, surface: paper),
        scaffoldBackgroundColor: paper,
        textTheme: const TextTheme(
          headlineMedium: TextStyle(
              fontWeight: FontWeight.w800, color: ink, letterSpacing: -0.7),
          titleLarge: TextStyle(fontWeight: FontWeight.w700, color: ink),
          bodyLarge: TextStyle(color: ink, height: 1.45),
        ),
        cardTheme: CardThemeData(
            color: const Color(0xFFFFFEFC),
            elevation: 0,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            margin: EdgeInsets.zero),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFFFFFEFC),
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: Color(0xFFE8DCCB))),
          enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: Color(0xFFE8DCCB))),
          focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: orange, width: 1.7)),
        ),
      ),
      home: PrepAheadRoot(
        repository: widget.repository,
        leaderboardService: _leaderboardService,
        questionPackStartup: widget.questionPackStartup,
      ),
    );
  }
}

class PrepAheadRoot extends StatefulWidget {
  const PrepAheadRoot({
    super.key,
    required this.repository,
    this.leaderboardService,
    this.questionPackStartup,
  });

  final StudyRepository repository;
  final FirestoreLeaderboardService? leaderboardService;
  final Future<void>? questionPackStartup;

  @override
  State<PrepAheadRoot> createState() => _PrepAheadRootState();
}

class _PrepAheadRootState extends State<PrepAheadRoot> {
  late Future<void> _questionPackStartup;
  late Future<bool> _welcomeCompleted;
  bool _savingWelcome = false;

  @override
  void initState() {
    super.initState();
    _questionPackStartup = widget.questionPackStartup ?? Future<void>.value();
    _welcomeCompleted = widget.repository.hasCompletedWelcome();
  }

  Future<void> _continue() async {
    setState(() => _savingWelcome = true);
    try {
      await widget.repository.completeWelcome();
      if (mounted) {
        setState(() {
          _welcomeCompleted = Future<bool>.value(true);
        });
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Could not save this setting: $error')));
      }
    } finally {
      if (mounted) setState(() => _savingWelcome = false);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
        future: _questionPackStartup,
        builder: (context, startupSnapshot) {
          if (startupSnapshot.hasError) {
            return StartupErrorApp(
              message:
                  'PrepAhead could not load its starter question pack. ${startupSnapshot.error}',
            );
          }
          if (startupSnapshot.connectionState != ConnectionState.done) {
            return const _StartupLoadingScreen();
          }
          return FutureBuilder<bool>(
            future: _welcomeCompleted,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return StartupErrorApp(
                  message:
                      'PrepAhead could not open local settings. ${snapshot.error}',
                );
              }
              if (!snapshot.hasData) {
                return const _StartupLoadingScreen();
              }
              if (snapshot.data!) {
                return PrepAheadHome(
                  repository: widget.repository,
                  leaderboardService: widget.leaderboardService,
                );
              }
              return WelcomeScreen(
                onContinue: _savingWelcome ? null : _continue,
              );
            },
          );
        },
      );
}

class _StartupLoadingScreen extends StatelessWidget {
  const _StartupLoadingScreen();

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  color: const Color(0xFFE2F4EF),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: const Icon(
                  Icons.menu_book_rounded,
                  color: Color(0xFF0A8F72),
                  size: 30,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'PrepAhead',
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              const Text('Getting your study space ready'),
              const SizedBox(height: 20),
              const SizedBox(
                width: 160,
                child: LinearProgressIndicator(minHeight: 4),
              ),
            ],
          ),
        ),
      );
}

class StartupErrorApp extends StatelessWidget {
  const StartupErrorApp({super.key, required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => MaterialApp(
        home: Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(message, textAlign: TextAlign.center),
            ),
          ),
        ),
      );
}
