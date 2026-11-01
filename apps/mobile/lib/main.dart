import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'data/database.dart';
import 'data/question_pack_validator.dart';
import 'data/study_repository.dart';
import 'features/home_screen.dart';
import 'features/welcome_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final database = AppDatabase();
  final repository = StudyRepository(database);
  try {
    final source = await rootBundle.loadString('assets/questions.json');
    await repository.syncBundledQuestions(parseQuestionPack(source));
    runApp(PrepAheadApp(repository: repository));
  } catch (error) {
    runApp(StartupErrorApp(
        message: 'PrepAhead could not load its starter question pack. $error'));
  }
}

class PrepAheadApp extends StatelessWidget {
  const PrepAheadApp({super.key, required this.repository});

  final StudyRepository repository;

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
      home: PrepAheadRoot(repository: repository),
    );
  }
}

class PrepAheadRoot extends StatefulWidget {
  const PrepAheadRoot({super.key, required this.repository});

  final StudyRepository repository;

  @override
  State<PrepAheadRoot> createState() => _PrepAheadRootState();
}

class _PrepAheadRootState extends State<PrepAheadRoot> {
  late Future<bool> _welcomeCompleted;
  bool _savingWelcome = false;

  @override
  void initState() {
    super.initState();
    _welcomeCompleted = widget.repository.hasCompletedWelcome();
  }

  Future<void> _continue() async {
    setState(() => _savingWelcome = true);
    try {
      await widget.repository.completeWelcome();
      if (mounted) setState(() => _welcomeCompleted = Future.value(true));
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
  Widget build(BuildContext context) => FutureBuilder<bool>(
        future: _welcomeCompleted,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return StartupErrorApp(
                message:
                    'PrepAhead could not open local settings. ${snapshot.error}');
          }
          if (!snapshot.hasData) {
            return const Scaffold(
                body: Center(child: CircularProgressIndicator()));
          }
          if (snapshot.data!) {
            return PrepAheadHome(repository: widget.repository);
          }
          return WelcomeScreen(
            onContinue: _savingWelcome ? null : _continue,
          );
        },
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
