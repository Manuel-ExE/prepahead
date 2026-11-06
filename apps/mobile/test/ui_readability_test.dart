import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prepahead_mobile/app_palette.dart';
import 'package:prepahead_mobile/features/welcome_screen.dart';

double _contrastRatio(Color first, Color second) {
  final luminances = [first.computeLuminance(), second.computeLuminance()]
    ..sort();
  return (luminances.last + 0.05) / (luminances.first + 0.05);
}

void main() {
  test('shared text and control colors meet their contrast targets', () {
    expect(
      _contrastRatio(AppPalette.mutedInk, AppPalette.paper),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      _contrastRatio(AppPalette.mutedInk, AppPalette.surface),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      _contrastRatio(AppPalette.accentInk, AppPalette.paper),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      _contrastRatio(AppPalette.pinkInk, AppPalette.pinkTint),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      _contrastRatio(AppPalette.onDarkAccent, AppPalette.deepBlue),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      _contrastRatio(Colors.white, AppPalette.spruce),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      _contrastRatio(AppPalette.controlBorder, AppPalette.paper),
      greaterThanOrEqualTo(3),
    );
  });

  testWidgets('welcome content scrolls on a short screen with large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        builder:
            (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
        home: WelcomeScreen(onContinue: () {}),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('Start learning'));
    await tester.pump();
    expect(find.text('Start learning'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('welcome loading state is announced to screen readers', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    addTearDown(semantics.dispose);

    await tester.pumpWidget(
      const MaterialApp(home: WelcomeScreen(onContinue: null)),
    );
    await tester.pump();

    final loadingNode = tester.getSemantics(
      find.bySemanticsLabel('Starting learning'),
    );
    // Flutter's semantics flags use Tristate, not bool.
    expect(loadingNode.flagsCollection.isLiveRegion, Tristate.isTrue);
  });
}
