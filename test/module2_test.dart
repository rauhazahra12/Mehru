import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mehru/firebase_options.dart';
import 'package:mehru/models/account_mode.dart';
import 'package:mehru/models/lender_profile.dart';
import 'package:mehru/models/user_measurements.dart';
import 'package:mehru/models/user_profile.dart';
import 'package:mehru/providers/auth_provider.dart';
import 'package:mehru/providers/inventory_provider.dart';
import 'package:mehru/providers/lender_provider.dart';
import 'package:mehru/providers/marketplace_provider.dart';
import 'package:mehru/providers/profile_provider.dart';
import 'package:mehru/providers/rental_provider.dart';
import 'package:mehru/screens/navigation/main_navigation_shell.dart';
import 'package:provider/provider.dart';

class _FakeAuthProvider extends AuthProvider {
  _FakeAuthProvider(this._mockProfile) : super(firebaseReady: false);

  UserProfile _mockProfile;

  @override
  UserProfile? get userProfile => _mockProfile;

  @override
  Future<bool> switchActiveMode(AccountMode targetMode) async {
    if (targetMode == AccountMode.lender && !_mockProfile.lenderEnabled) {
      return false;
    }
    _mockProfile = _mockProfile.copyWith(activeMode: targetMode);
    notifyListeners();
    return true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  group('FirebaseOptions configuration', () {
    test('matches mehru-c8794 Android registration', () {
      expect(DefaultFirebaseOptions.isConfigured, isTrue);
      expect(DefaultFirebaseOptions.android.projectId, 'mehru-c8794');
      expect(DefaultFirebaseOptions.android.messagingSenderId, '505268727052');
      expect(
        DefaultFirebaseOptions.android.appId,
        '1:505268727052:android:7833f338367939e1632d29',
      );
    });
  });

  group('UserMeasurements unit conversion', () {
    test('converts inches to cm and back cleanly', () {
      final inInches = const UserMeasurements(
        unit: MeasurementUnit.inches,
        height: 64.0,
        bust: 36.0,
        waist: 28.0,
      );

      final inCm = inInches.convertedTo(MeasurementUnit.centimetres);
      expect(inCm.unit, MeasurementUnit.centimetres);
      expect(inCm.height, 162.6);
      expect(inCm.bust, 91.4);
      expect(inCm.waist, 71.1);

      final backToInches = inCm.convertedTo(MeasurementUnit.inches);
      expect(backToInches.height, 64.0);
      expect(backToInches.bust, 36.0);
      expect(backToInches.waist, 28.0);
    });
  });

  group('LenderType', () {
    test('parses individual and boutique types', () {
      expect(LenderType.fromString('boutique'), LenderType.boutique);
      expect(LenderType.fromString('individual'), LenderType.individual);
      expect(LenderType.fromString(null), LenderType.individual);
    });
  });

  group('MainNavigationShell mode gating & bottom nav', () {
    testWidgets('shows Customer bottom nav when lenderEnabled is false',
        (tester) async {
      final auth = _FakeAuthProvider(
        const UserProfile(
          uid: 'u1',
          fullName: 'Areeba Khan',
          email: 'areeba@mehru.pk',
          city: 'Lahore',
          profileCompleted: true,
          lenderEnabled: false,
          activeMode: AccountMode.lender, // Even if set, gated by lenderEnabled!
        ),
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
            ChangeNotifierProvider<ProfileProvider>(
              create: (_) => ProfileProvider(),
            ),
            ChangeNotifierProvider<LenderProvider>(
              create: (_) => LenderProvider(),
            ),
            ChangeNotifierProvider<MarketplaceProvider>(
              create: (_) => MarketplaceProvider(),
            ),
          ],
          child: const MaterialApp(home: MainNavigationShell()),
        ),
      );

      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Explore'), findsOneWidget);
      expect(find.text('Gul'), findsOneWidget);
      expect(find.text('Chats'), findsOneWidget);
      expect(find.text('Profile'), findsOneWidget);
      expect(find.text('Studio'), findsNothing);
    });

    testWidgets('shows Lender bottom nav when lenderEnabled and activeMode=lender',
        (tester) async {
      final auth = _FakeAuthProvider(
        const UserProfile(
          uid: 'u2',
          fullName: 'Sana Tariq',
          email: 'sana@mehru.pk',
          city: 'Lahore',
          profileCompleted: true,
          lenderEnabled: true,
          activeMode: AccountMode.lender,
        ),
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
            ChangeNotifierProvider<ProfileProvider>(
              create: (_) => ProfileProvider(),
            ),
            ChangeNotifierProvider<LenderProvider>(
              create: (_) => LenderProvider(),
            ),
            ChangeNotifierProvider<MarketplaceProvider>(
              create: (_) => MarketplaceProvider(),
            ),
            Provider<InventoryProvider>(create: (_) => InventoryProvider()),
            Provider<RentalProvider>(create: (_) => RentalProvider()),
          ],
          child: const MaterialApp(home: MainNavigationShell()),
        ),
      );

      final nav = tester.widget<BottomNavigationBar>(
        find.byType(BottomNavigationBar),
      );
      expect(nav.items.map((item) => item.label), [
        'Studio', 'Listings', 'Rentals', 'Chats', 'Profile',
      ]);
    });
  });
}
