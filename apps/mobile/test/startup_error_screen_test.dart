import 'package:flutter_test/flutter_test.dart';
import 'package:prepahead_mobile/main.dart' show StartupErrorApp;

void main() {
  testWidgets(
    'StartupErrorApp shows a readable error screen instead of closing',
    (tester) async {
      await tester.pumpWidget(
        const StartupErrorApp(message: 'PrepAhead could not start up: boom'),
      );

      // A title and the underlying failure message must both be visible so a
      // user sees *why* startup failed rather than a blank screen.
      expect(find.text("PrepAhead couldn't start"), findsOneWidget);
      expect(find.text('PrepAhead could not start up: boom'), findsOneWidget);
      // Reassures the student their data is intact after a failed launch.
      expect(find.textContaining('data is safe'), findsOneWidget);
    },
  );
}
