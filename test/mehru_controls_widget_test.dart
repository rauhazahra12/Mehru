import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mehru/widgets/mehru_button.dart';
import 'package:mehru/widgets/rental_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  testWidgets('a loading booking action ignores repeated taps', (tester) async {
    var submissions = 0;
    Future<void> showButton({required bool loading}) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MehruButton(
            label: 'Submit booking',
            isLoading: loading,
            onPressed: () => submissions++,
          ),
        ),
      ),
    );

    await showButton(loading: true);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(
      tester.widget<ElevatedButton>(find.byType(ElevatedButton)).onPressed,
      isNull,
    );
    await tester.tap(find.byType(ElevatedButton), warnIfMissed: false);
    expect(submissions, 0);

    await showButton(loading: false);
    await tester.tap(find.text('Submit booking'));
    expect(submissions, 1);
  });

  testWidgets('rental load failure shows its message and exposes retry', (
    tester,
  ) async {
    var retries = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LoadFailure('Could not load this rental.', () => retries++),
        ),
      ),
    );

    expect(find.text('Could not load this rental.'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    expect(retries, 1);
  });
}
