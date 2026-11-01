import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prepahead_mobile/data/database.dart';
import 'package:prepahead_mobile/data/study_repository.dart';
import 'package:prepahead_mobile/features/student_shell.dart';

void main() {
  testWidgets('pill navigation switches among all six student destinations',
      (tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);

    await tester.pumpWidget(
      MaterialApp(
        home: StudentShell(repository: StudyRepository(database)),
      ),
    );
    await tester.pumpAndSettle();

    for (final label in const [
      'Home',
      'Practice',
      'Analytics',
      'Syllabus',
      'Leaderboard',
      'Account',
    ]) {
      expect(find.byTooltip(label), findsOneWidget);
    }

    Future<void> openTab(String label, String title) async {
      await tester.tap(find.byTooltip(label));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.text(title),
        ),
        findsOneWidget,
      );
      expect(find.byTooltip('Home'), findsOneWidget);
    }

    await openTab('Practice', 'Practice');
    await openTab('Analytics', 'Analytics');
    await openTab('Syllabus', 'Syllabus coverage');
    await openTab('Leaderboard', 'Weekly leaderboard');
    await openTab('Account', 'Account');

    await tester.tap(find.byTooltip('Home'));
    await tester.pumpAndSettle();
    expect(find.text('Ready for your next study session?'), findsOneWidget);
  });
}
