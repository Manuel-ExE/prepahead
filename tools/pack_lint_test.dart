import 'dart:convert';
import 'dart:io';

/// Regression tests for the pack lint duplicate-prompt / option-set rules.
///
/// These tests exercise tools/pack_lint.dart as a subprocess against
/// temporary question packs, asserting exit codes and output.
///
/// Run from the repository root:
///   dart run tools/pack_lint_test.dart

const _lint = 'tools/pack_lint.dart';

final _passed = <String>[];
final _failed = <String>[];

void check(String name, bool condition, String detail) {
  if (condition) {
    _passed.add(name);
    stdout.write('ok   - $name\n');
  } else {
    _failed.add(name);
    stderr.write('FAIL - $name: $detail\n');
  }
}

Future<ProcessResult> runLint(String packPath, String syllabusPath) async {
  return Process.run(
    'dart',
    ['run', _lint, '--pack', packPath, '--syllabus', syllabusPath],
    workingDirectory: Directory.current.path,
  );
}

Map<String, dynamic> option(String id, String text) => {
      'id': id,
      'text': text,
    };

Map<String, dynamic> question({
  required String id,
  required String prompt,
  required List<Map<String, dynamic>> options,
  String correct = 'A',
}) {
  return {
    'id': id,
    'exam': 'JAMB_UTME',
    'subjectId': 'chemistry',
    'topic': 'JAMB 2003',
    'questionType': 'single_choice',
    'questionText': prompt,
    'options': options,
    'correctOptionId': correct,
    'explanation': 'Answer verified from the question and options.',
    'difficulty': 'medium',
    'source': 'synthetic regression test',
    'license': 'synthetic regression test',
    'status': 'published_user_import',
    'schemaVersion': 1,
  };
}

Map<String, dynamic> syllabus() => {
      'subjects': [
        {'id': 'chemistry', 'topics': [{'name': 'JAMB 2003'}]}
      ],
    };

Future<void> main() async {
  final dir = Directory.systemTemp.createTempSync('pack_lint_test_');
  try {
    final syllabusPath = '${dir.path}/syllabus.json';
    final file = File(syllabusPath)..writeAsStringSync(jsonEncode(syllabus()));

    // Shared option sets used across scenarios.
    final electrolyte = [
      option('A', 'Alcohol'),
      option('B', 'Sodium acetate solution'),
      option('C', 'Solid potassium hydroxide'),
      option('D', 'Mercury'),
    ];
    final electrolyteReordered = [
      option('A', 'Mercury'),
      option('B', 'Alcohol'),
      option('C', 'Sodium acetate solution'),
      option('D', 'Solid potassium hydroxide'),
    ];
    const prompt = 'Which of the following is an electrolyte?';

    // --- Scenario 1: identical prompt + identical option set (different
    //     lettering/order) -> ERROR ---
    {
      final packPath = '${dir.path}/s1.json';
      File(packPath).writeAsStringSync(jsonEncode([
        question(id: 'q1', prompt: prompt, options: electrolyte, correct: 'B'),
        question(id: 'q2', prompt: prompt, options: electrolyteReordered),
      ]));
      final result = await runLint(packPath, syllabusPath);
      check(
        'identical option set -> error exit code',
        result.exitCode == 1,
        'exitCode=${result.exitCode} stderr=${result.stderr}',
      );
      check(
        'identical option set -> reports duplicate prompt and option set',
        result.stderr.contains('duplicates the prompt and option set'),
        'stderr=${result.stderr}',
      );
    }

    // --- Scenario 2: identical prompt + different option set -> WARNING ---
    {
      final packPath = '${dir.path}/s2.json';
      final different = [
        option('A', 'Grape juice'),
        option('B', 'Sugar solution'),
        option('C', 'Alcohol'),
        option('D', 'Paraffin'),
      ];
      File(packPath).writeAsStringSync(jsonEncode([
        question(id: 'q1', prompt: prompt, options: electrolyte, correct: 'B'),
        question(id: 'q2', prompt: prompt, options: different, correct: 'A'),
      ]));
      final result = await runLint(packPath, syllabusPath);
      check(
        'different option set -> warning exit code 0',
        result.exitCode == 0,
        'exitCode=${result.exitCode} stderr=${result.stderr}',
      );
      check(
        'different option set -> reports warning',
        result.stdout.contains('different option set'),
        'stdout=${result.stdout}',
      );
      check(
        'different option set -> finishes with warning status',
        result.stdout.contains('Pack lint with 1 warning(s)'),
        'stdout=${result.stdout}',
      );
    }

    // --- Scenario 3: reordered options (same set) -> ERROR ---
    {
      final packPath = '${dir.path}/s3.json';
      final colors = [
        option('A', 'Red'),
        option('B', 'Green'),
        option('C', 'Blue'),
        option('D', 'Yellow'),
      ];
      final colorsReordered = [
        option('A', 'Yellow'),
        option('B', 'Blue'),
        option('C', 'Green'),
        option('D', 'Red'),
      ];
      File(packPath).writeAsStringSync(jsonEncode([
        question(id: 'q1', prompt: 'Pick a color.', options: colors),
        question(id: 'q2', prompt: 'Pick a color.', options: colorsReordered),
      ]));
      final result = await runLint(packPath, syllabusPath);
      check(
        'reordered options -> error exit code',
        result.exitCode == 1,
        'exitCode=${result.exitCode} stderr=${result.stderr}',
      );
    }

    // --- Scenario 4: A/B/A vs A/B/B (duplicate texts deduped) -> ERROR ---
    {
      final packPath = '${dir.path}/s4.json';
      File(packPath).writeAsStringSync(jsonEncode([
        question(
          id: 'q1',
          prompt: 'Duplicate texts scenario.',
          options: [
            option('A', 'Alpha'),
            option('B', 'Beta'),
            option('C', 'Alpha'),
            option('D', 'Gamma'),
          ],
        ),
        question(
          id: 'q2',
          prompt: 'Duplicate texts scenario.',
          options: [
            option('A', 'Alpha'),
            option('B', 'Beta'),
            option('C', 'Beta'),
            option('D', 'Gamma'),
          ],
        ),
      ]));
      final result = await runLint(packPath, syllabusPath);
      check(
        'A/B/A vs A/B/B deduped -> error exit code',
        result.exitCode == 1,
        'exitCode=${result.exitCode} stderr=${result.stderr}',
      );
      check(
        'A/B/A vs A/B/B deduped -> reports duplicate option set',
        result.stderr.contains('duplicates the prompt and option set'),
        'stderr=${result.stderr}',
      );
    }

    // --- Scenario 5: A/B/C/C (different set size) -> WARNING ---
    {
      final packPath = '${dir.path}/s5.json';
      File(packPath).writeAsStringSync(jsonEncode([
        question(
          id: 'q1',
          prompt: 'Different set size scenario.',
          options: [
            option('A', 'Alpha'),
            option('B', 'Beta'),
            option('C', 'Gamma'),
            option('D', 'Gamma'),
          ],
        ),
        question(
          id: 'q2',
          prompt: 'Different set size scenario.',
          options: [
            option('A', 'Alpha'),
            option('B', 'Beta'),
            option('C', 'Gamma'),
            option('D', 'Delta'),
          ],
        ),
      ]));
      final result = await runLint(packPath, syllabusPath);
      check(
        'A/B/C/C vs A/B/C/D -> warning exit code 0',
        result.exitCode == 0,
        'exitCode=${result.exitCode} stderr=${result.stderr}',
      );
      check(
        'A/B/C/C vs A/B/C/D -> reports warning',
        result.stdout.contains('different option set'),
        'stdout=${result.stdout}',
      );
    }

    // --- Scenario 6: distinct prompts -> pass, no warnings ---
    {
      final packPath = '${dir.path}/s6.json';
      File(packPath).writeAsStringSync(jsonEncode([
        question(id: 'q1', prompt: 'First unique prompt.', options: electrolyte),
        question(id: 'q2', prompt: 'Second unique prompt.', options: electrolyte),
      ]));
      final result = await runLint(packPath, syllabusPath);
      check(
        'distinct prompts -> exit code 0',
        result.exitCode == 0,
        'exitCode=${result.exitCode} stderr=${result.stderr}',
      );
      check(
        'distinct prompts -> no warnings reported',
        !result.stdout.contains('Pack lint warnings'),
        'stdout=${result.stdout}',
      );
    }
  } finally {
    dir.deleteSync(recursive: true);
  }

  stdout.write('\n');
  stdout.write('Results: ${_passed.length} passed, ${_failed.length} failed\n');
  for (final failure in _failed) {
    stderr.write('$failure\n');
  }
  exit(_failed.isEmpty ? 0 : 1);
}
