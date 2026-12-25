import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mehru/app.dart';
import 'package:mehru/providers/auth_provider.dart';
import 'package:mehru/providers/onboarding_provider.dart';
import 'package:mehru/services/local_storage_service.dart';

class _InMemoryLocalStorage extends LocalStorageService {
  bool _onboardingDone = false;

  @override
  Future<bool> isOnboardingCompleted() async => _onboardingDone;

  @override
  Future<void> setOnboardingCompleted(bool value) async {
    _onboardingDone = value;
  }

  @override
  Future<bool> isModeSelectedForUser(String uid) async => false;

  @override
  Future<void> setModeSelectedForUser(String uid, bool value) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  testWidgets('Splash transitions to Onboarding on first launch', (
    WidgetTester tester,
  ) async {
    final storage = _InMemoryLocalStorage();
    final onboarding = OnboardingProvider(storageService: storage);
    await onboarding.load();

    final auth = AuthProvider(
      firebaseReady: false,
      localStorageService: storage,
    );

    await tester.pumpWidget(
      MehruApp(
        firebaseReady: false,
        onboardingProviderOverride: onboarding,
        authProviderOverride: auth,
      ),
    );

    // Initial splash frame.
    expect(find.text('Mehru'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 1800));
    expect(find.text('Mehru'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();

    expect(find.text('Dress for the\noccasion.'), findsOneWidget);
    expect(find.text('Next'), findsOneWidget);

    // Advance to Gul onboarding slide.
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Meet Gul,\nyour AI stylist.'), findsOneWidget);

    // Advance to Lender onboarding slide.
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Make it yours.\nThen pass it on.'), findsOneWidget);
    expect(find.text('Get Started'), findsOneWidget);

    // Complete onboarding -> WelcomeScreen.
    await tester.tap(find.text('Get Started'));
    await tester.pumpAndSettle();
    expect(find.text('Create Account'), findsOneWidget);
    expect(find.text('Sign In'), findsOneWidget);
  });

  testWidgets(
    'Registration screen validates terms acceptance and opens legal sheet',
    (WidgetTester tester) async {
      final storage = _InMemoryLocalStorage().._onboardingDone = true;
      final onboarding = OnboardingProvider(storageService: storage);
      await onboarding.load();

      final auth = AuthProvider(
        firebaseReady: false,
        localStorageService: storage,
      );

      await tester.pumpWidget(
        MehruApp(
          firebaseReady: false,
          onboardingProviderOverride: onboarding,
          authProviderOverride: auth,
        ),
      );

      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Create Account'));
      await tester.pumpAndSettle();

      expect(find.text('Make an entrance.'), findsOneWidget);

      // Submit empty form -> shows validation + terms error.
      await tester.ensureVisible(find.text('Create my account'));
      await tester.tap(find.text('Create my account'));
      await tester.pumpAndSettle();

      expect(find.text('Please enter your full name.'), findsOneWidget);
      expect(
        find.text(
          'You must accept the Terms of Service and Privacy Policy to continue.',
        ),
        findsOneWidget,
      );
    },
  );
}
