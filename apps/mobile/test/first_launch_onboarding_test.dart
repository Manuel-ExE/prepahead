import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prepahead_mobile/features/onboarding_screen.dart';
import 'package:prepahead_mobile/models/onboarding.dart';

void main() {
  testWidgets('OnboardingScreen displays 4 first-launch questions in order', (
    WidgetTester tester,
  ) async {
    OnboardingPreferences? completedPreferences;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: OnboardingScreen(
            onComplete: (prefs) async {
              completedPreferences = prefs;
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Step 1: Department
    expect(find.text('Which department do you belong to'), findsOneWidget);
    expect(find.text('Science'), findsOneWidget);
    expect(find.text('Management & Commercial'), findsOneWidget);
    expect(find.text('Arts & Humanities'), findsOneWidget);

    // Tap Science and proceed
    await tester.tap(find.text('Science'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();

    // Step 2: Institution
    expect(
      find.text('Which university or Polytechnic are you planning on going to'),
      findsOneWidget,
    );
    expect(find.text('Select school of choice'), findsOneWidget);

    // Tap to open picker and select an institution
    await tester.tap(find.text('Select school of choice'));
    await tester.pumpAndSettle();
    final firstTile = find.byType(ListTile).first;
    await tester.tap(firstTile);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();

    // Step 3: Score slider & question
    expect(
      find.text('How many marks do you want to score in JAMB'),
      findsOneWidget,
    );
    expect(find.text('Target UTME score (0–400)'), findsOneWidget);
    expect(find.byType(Slider), findsOneWidget);

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();

    // Step 4: Course
    expect(find.text('What do you want to study'), findsOneWidget);
  });
}
