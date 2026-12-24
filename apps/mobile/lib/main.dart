import 'app_palette.dart';

import 'dart:async';
import 'dart:isolate';
import 'dart:ui' show PlatformDispatcher;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'data/database.dart';
import 'data/firebase_backend_config.dart';
import 'data/firestore_leaderboard_service.dart';
import 'data/offline_policy.dart';
import 'data/question_pack_validator.dart';
import 'data/study_repository.dart';
import 'models/onboarding.dart';
import 'models/student_progress.dart';
import 'features/auth_screen.dart';
import 'features/home_screen.dart';
import 'features/onboarding_screen.dart';
import 'features/welcome_screen.dart';

void main() {
  // Run startup inside a guarded zone so a Dart-side initialization failure is
  // reported and (where possible) surfaced on screen instead of silently
  // terminating the app.
  //
  // Note: a *native* failure to load the Flutter engine (for example a missing
  // libflutter.so for the device's ABI) happens before Dart runs and cannot be
  // caught here; that class of crash is prevented at packaging time (see the
  // ABI filters in android/app/build.gradle.kts and the CI ABI gate).
  runZonedGuarded(() {
    WidgetsFlutterBinding.ensureInitialized();
    _installStartupErrorHandlers();
    try {
      final database = AppDatabase();
      final repository = StudyRepository(database);
      // Pack import must never block first paint; warm launches skip work.
      final questionPackStartup = _syncQuestionPack(repository);
      runApp(
        PrepAheadApp(
          repository: repository,
          questionPackStartup: questionPackStartup,
        ),
      );
    } catch (error, stackTrace) {
      _showStartupFailure(error, stackTrace);
    }
  }, (error, stackTrace) => _reportStartupFailure(error, stackTrace));
}

/// Routes framework and platform errors to a single place so an initialization
/// failure produces a readable log entry rather than a silent crash.
void _installStartupErrorHandlers() {
  final previousOnError = FlutterError.onError;
  FlutterError.onError = (details) {
    previousOnError?.call(details);
    _reportStartupFailure(details.exception, details.stack);
  };
  PlatformDispatcher.instance.onError = (error, stackTrace) {
    _reportStartupFailure(error, stackTrace);
    return true;
  };
}

/// Logs a startup failure. `debugPrint` survives release builds (unlike
/// `print` being throttled) and lands in `adb logcat`, so a crash can still be
/// diagnosed even when no UI can be shown.
void _reportStartupFailure(Object error, StackTrace? stackTrace) {
  debugPrint('PrepAhead startup failure: $error');
  if (stackTrace != null) {
    debugPrint('$stackTrace');
  }
}

/// Displays a meaningful error screen for a Dart-side startup failure instead
/// of letting the app close with a blank white screen.
void _showStartupFailure(Object error, StackTrace stackTrace) {
  _reportStartupFailure(error, stackTrace);
  runApp(StartupErrorApp(message: 'PrepAhead could not start up.\n\n$error'));
}

const _bundledPackVersion = 'jamb-enriched-5664-v1';
const _bundledQuestionCount = 5664;

/// Loads the bundled question pack on a background isolate so low-end devices
/// never jank or block first paint while the asset is parsed. Warm launches
/// still avoid the bulk SQLite import when the pack is unchanged, while the
/// repository verifies that all bundled question IDs are present.

Future<void> _syncQuestionPack(StudyRepository repository) async {
  if (await repository.isBundledPackVersionSynced(
    packVersion: _bundledPackVersion,
    minimumQuestionCount: _bundledQuestionCount,
  )) {
    return;
  }
  final source = await rootBundle.loadString('assets/questions.json');
  final questions = await Isolate.run(() => parseQuestionPack(source));
  await repository.syncBundledQuestionsIfChanged(
    packSource: source,
    questions: questions,
    packVersion: _bundledPackVersion,
  );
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
    // Online features are off by default. Only touch Firebase (which would
    // reach the network via App Check and Firestore) when a build explicitly
    // enables them, so a fresh install makes no network request at startup.
    if (_leaderboardService == null && AppFeatures.online) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_initializeLeaderboard());
      });
    }
  }

  Future<void> _initializeLeaderboard() async {
    try {
      if (await FirebaseBackendConfig.initializeIfConfigured() == null) return;
      if (mounted) {
        setState(() => _leaderboardService = FirestoreLeaderboardService());
      }
    } catch (error) {
      debugPrint(
        'Firebase leaderboard unavailable; continuing offline: $error',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PrepAhead',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppPalette.forest,
          primary: AppPalette.forest,
          secondary: AppPalette.terracotta,
          tertiary: AppPalette.forest,
          surface: AppPalette.surface,
        ),
        scaffoldBackgroundColor: AppPalette.paper,
        textTheme: const TextTheme(
          headlineMedium: TextStyle(
            fontFamily: 'Fraunces',
            fontWeight: FontWeight.w700,
            fontSize: 30,
            height: 1.08,
            color: AppPalette.ink,
            letterSpacing: -0.5,
          ),
          titleLarge: TextStyle(
            fontFamily: 'Fraunces',
            fontWeight: FontWeight.w700,
            fontSize: 22,
            color: AppPalette.ink,
          ),
          bodyLarge: TextStyle(color: AppPalette.ink, height: 1.45),
          bodyMedium: TextStyle(color: AppPalette.ink, height: 1.45),
          bodySmall: TextStyle(color: AppPalette.mutedInk, height: 1.4),
          labelMedium: TextStyle(color: AppPalette.mutedInk),
        ),
        cardTheme: CardThemeData(
          color: AppPalette.surface,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          margin: EdgeInsets.zero,
          shadowColor: AppPalette.ink,
          surfaceTintColor: Colors.transparent,
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(54),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            textStyle: const TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(54),
            side: const BorderSide(color: AppPalette.controlBorder, width: 1.2),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            textStyle: const TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
        pageTransitionsTheme: const PageTransitionsTheme(
          builders: {
            TargetPlatform.android: FadeUpwardsPageTransitionsBuilder(),
            TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          },
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: AppPalette.surface,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: AppPalette.controlBorder),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: AppPalette.controlBorder),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: AppPalette.forest, width: 1.7),
          ),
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
  late Future<({bool welcome, bool onboarding})> _gates;
  StreamSubscription<User?>? _authSubscription;

  @override
  void initState() {
    super.initState();
    _questionPackStartup = widget.questionPackStartup ?? Future<void>.value();
    _gates = _loadGates();
    _watchAuthentication(widget.leaderboardService);
  }

  Future<({bool welcome, bool onboarding})> _loadGates() async {
    final welcome = widget.repository.hasCompletedWelcome();
    final onboarding = widget.repository.hasCompletedOnboarding();
    final results = await Future.wait([welcome, onboarding]);
    return (welcome: results[0], onboarding: results[1]);
  }

  @override
  void didUpdateWidget(covariant PrepAheadRoot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.leaderboardService != widget.leaderboardService) {
      _watchAuthentication(widget.leaderboardService);
    }
  }

  void _watchAuthentication(FirestoreLeaderboardService? service) {
    unawaited(_authSubscription?.cancel());
    _authSubscription = service?.authStateChanges.listen((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    unawaited(_authSubscription?.cancel());
    super.dispose();
  }

  Future<void> _continueWelcome() async {
    try {
      await widget.repository.completeWelcome();
      if (mounted) {
        setState(() {
          _gates = _loadGates();
        });
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save this setting: $error')),
        );
      }
    }
  }

  Future<void> _completeOnboarding(OnboardingPreferences prefs) async {
    try {
      await widget.repository.completeWelcome();
      await widget.repository.saveOnboardingPreferences(prefs);
      await widget.repository.saveStudentGoals(
        StudentGoals(
          targetScore: prefs.targetScore,
          schoolChoice: prefs.institution,
        ),
      );
      if (mounted) {
        setState(() {
          _gates = Future.value((welcome: true, onboarding: true));
        });
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save your choices: $error')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final service = widget.leaderboardService;
    if (service != null && service.currentUser == null) {
      return AuthScreen(service: service);
    }

    // First paint: welcome / onboarding immediately. Pack sync runs in parallel.
    return FutureBuilder<({bool welcome, bool onboarding})>(
      future: _gates,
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
        final gates = snapshot.data!;
        if (!gates.welcome) {
          return WelcomeScreen(onContinue: _continueWelcome);
        }
        // Show the 4 first-launch questions immediately on fresh install:
        if (!gates.onboarding) {
          return OnboardingScreen(onComplete: _completeOnboarding);
        }
        return FutureBuilder<void>(
          future: _questionPackStartup,
          builder: (context, packSnapshot) {
            if (packSnapshot.hasError) {
              return StartupErrorApp(
                message:
                    'PrepAhead could not load its starter question pack. '
                    '${packSnapshot.error}',
              );
            }
            if (packSnapshot.connectionState != ConnectionState.done) {
              return const _StartupLoadingScreen(
                message: 'Preparing your question bank…',
              );
            }
            return PrepAheadHome(
              repository: widget.repository,
              leaderboardService: widget.leaderboardService,
            );
          },
        );
      },
    );
  }
}

class _StartupLoadingScreen extends StatelessWidget {
  const _StartupLoadingScreen({
    this.message = 'Getting your study space ready',
  });

  final String message;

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
              color: AppPalette.blueTint,
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Icon(
              Icons.menu_book_rounded,
              color: AppPalette.oliveInk,
              size: 30,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'PrepAhead',
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Text(message),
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

/// Full-screen fallback shown when startup fails, so an initialization problem
/// produces a readable message instead of the app silently closing on a blank
/// white screen.
class StartupErrorApp extends StatelessWidget {
  const StartupErrorApp({super.key, required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    home: Scaffold(
      backgroundColor: AppPalette.paper,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    color: AppPalette.blueTint,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const Icon(
                    Icons.error_outline_rounded,
                    color: AppPalette.terracotta,
                    size: 30,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  "PrepAhead couldn't start",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Fraunces',
                    fontWeight: FontWeight.w700,
                    fontSize: 22,
                    color: AppPalette.ink,
                  ),
                ),
                const SizedBox(height: 10),
                Text(message, textAlign: TextAlign.center),
                const SizedBox(height: 16),
                const Text(
                  'Your saved study data is safe. Reopen the app to try again, '
                  'or contact support with the message above if this persists.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppPalette.mutedInk),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
