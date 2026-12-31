import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mehru/app.dart';
import 'package:mehru/providers/auth_provider.dart';
import 'package:mehru/providers/onboarding_provider.dart';
import 'package:mehru/services/local_storage_service.dart';

class _ReturningUserStorage extends LocalStorageService {
  @override
  Future<bool> isOnboardingCompleted() async => true;
}

class _ResetAuth extends AuthProvider {
  _ResetAuth() : super(firebaseReady: false);

  final requestedEmails = <String>[];

  @override
  Future<bool> sendPasswordReset(String email) async {
    requestedEmails.add(email);
    return true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  testWidgets('returning user can request a password reset from sign-in', (
    tester,
  ) async {
    final onboarding = OnboardingProvider(
      storageService: _ReturningUserStorage(),
    );
    await onboarding.load();
    final auth = _ResetAuth();
    await tester.pumpWidget(
      MehruApp(
        firebaseReady: false,
        authProviderOverride: auth,
        onboardingProviderOverride: onboarding,
      ),
    );
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign In'));
    await tester.pumpAndSettle();

    final forgotPassword = find.text('Forgot password?');
    await tester.ensureVisible(forgotPassword);
    await tester.tap(forgotPassword);
    await tester.pumpAndSettle();
    expect(find.text('Reset password.'), findsOneWidget);

    final sendLink = find.text('Send reset link');
    await tester.tap(sendLink);
    await tester.pumpAndSettle();
    expect(find.text('Please enter your email address.'), findsOneWidget);
    expect(auth.requestedEmails, isEmpty);

    await tester.enterText(
      find.byType(TextFormField),
      ' customer@example.com ',
    );
    await tester.tap(sendLink);
    await tester.pumpAndSettle();
    expect(auth.requestedEmails, ['customer@example.com']);

    await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Forgot password?'), findsOneWidget);
  });
}
