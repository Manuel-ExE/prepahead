import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

Directory _repositoryRoot() {
  var directory = Directory.current.absolute;
  while (!File('${directory.path}/tools/pack_lint.dart').existsSync()) {
    final parent = directory.parent;
    if (parent.path == directory.path) {
      throw StateError(
        'Could not find repository root from ${Directory.current.path}',
      );
    }
    directory = parent;
  }
  return directory;
}

void main() {
  test(
    'pack lint rejects duplicate option labels after normalization',
    () async {
      final root = _repositoryRoot();
      final source =
          jsonDecode(
                File(
                  '${root.path}/content/sample-questions/questions.json',
                ).readAsStringSync(),
              )
              as List<dynamic>;
      final question = Map<String, dynamic>.from(
        source.cast<Map<String, dynamic>>().firstWhere(
          (item) => item['id'] == 'demo-chem-003',
        ),
      );
      final options =
          (question['options'] as List<dynamic>).cast<Map<String, dynamic>>();
      options[1]['text'] = '  FILTRATION\t';

      final temporaryDirectory = await Directory.systemTemp.createTemp(
        'prepahead-pack-lint-test-',
      );
      addTearDown(() => temporaryDirectory.delete(recursive: true));
      final packFile = File('${temporaryDirectory.path}/questions.json');
      await packFile.writeAsString(jsonEncode([question]));

      final result = await Process.run(Platform.resolvedExecutable, [
        'run',
        '${root.path}/tools/pack_lint.dart',
        '--pack',
        packFile.path,
        '--syllabus',
        '${root.path}/content/syllabus.json',
      ], workingDirectory: root.path);

      expect(result.exitCode, isNot(0));
      expect(
        '${result.stdout}\n${result.stderr}',
        contains('duplicate option labels after normalization'),
      );
    },
  );
}
