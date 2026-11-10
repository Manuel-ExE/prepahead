import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart' show rootBundle;

import '../models/question.dart';

/// The settings a test was started with, kept so it can be retaken.
class QuizConfig {
  /// Practice mode: the single subject or 'All subjects'.
  final String subject;

  /// Practice mode: number of questions.
  final int count;

  final int durationMinutes;

  /// True for JAMB mode: English + 3 other subjects, aggregate over 400.
  final bool isJamb;

  /// JAMB mode: subjects in exam order, English first.
  final List<String> jambSubjects;

  const QuizConfig({
    required this.subject,
    required this.count,
    required this.durationMinutes,
    this.isJamb = false,
    this.jambSubjects = const [],
  });
}

class QuizLoader {
  static const String _assetPath = 'assets/cbt_sim_questions.json';

  /// The compulsory subject in JAMB mode.
  static const String englishSubject = 'English Language';

  /// Loads the full question bank from the bundled JSON file.
  static Future<List<Question>> loadBank() async {
    final raw = await rootBundle.loadString(_assetPath);
    final data = jsonDecode(raw) as Map<String, dynamic>;
    final list = data['questions'] as List;
    return list
        .map((q) => Question.fromJson(q as Map<String, dynamic>))
        .toList();
  }

  /// Picks a shuffled test out of the bank, filtered by subject if given.
  static List<Question> buildTest(
    List<Question> bank, {
    required String subject,
    required int count,
  }) {
    final pool =
        (subject == 'All subjects')
            ? List<Question>.from(bank)
            : bank.where((q) => q.subject == subject).toList();
    pool.shuffle(Random());
    if (count >= pool.length) return pool;
    return pool.sublist(0, count);
  }

  /// Builds a JAMB-style combined paper: every question of each chosen
  /// subject, shuffled within the subject, subjects in the given order
  /// (English first).
  static List<Question> buildJambTest(
    List<Question> bank,
    List<String> subjects,
  ) {
    final out = <Question>[];
    for (final subject in subjects) {
      final pool =
          bank.where((q) => q.subject == subject).toList()..shuffle(Random());
      out.addAll(pool);
    }
    return out;
  }
}
