
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prepahead_mobile/features/onboarding_screen.dart';
import 'package:prepahead_mobile/models/student_preferences.dart';

void main() {
  testWidgets('onboarding recommends JAMB subjects for the chosen course', (
    tester,
  ) async {
    OnboardingPreferences? saved;
    await tester.pumpWidget(
      MaterialApp(
        home: OnboardingScreen(onDone: (preferences) => saved = preferences),
      ),
    );

    await tester.tap(find.text('Science'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Computer Science'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(find.text('Use of English'), findsOneWidget);
    expect(find.text('Mathematics'), findsOneWidget);
    expect(find.text('Physics'), findsOneWidget);
    expect(find.text('Chemistry'), findsOneWidget);
    expect(find.text('Compulsory'), findsOneWidget);

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Finish setup'));
    await tester.pumpAndSettle();

    expect(saved, isNotNull);
    expect(saved!.courseId, 'computer_science');
    expect(saved!.subjects, contains('Use of English'));
    expect(saved!.examYear, greaterThan(DateTime.now().year));
  });
}
