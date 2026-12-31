import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' show User;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mehru/models/account_mode.dart';
import 'package:mehru/models/lender_profile.dart';
import 'package:mehru/models/outfit.dart';
import 'package:mehru/models/rental_booking.dart';
import 'package:mehru/models/user_profile.dart';
import 'package:mehru/providers/auth_provider.dart';
import 'package:mehru/providers/rental_provider.dart';
import 'package:mehru/repositories/rental_repository.dart';
import 'package:mehru/screens/rentals/rental_request_screen.dart';
import 'package:mehru/widgets/mehru_button.dart';
import 'package:provider/provider.dart';

const _lender = LenderProfile(
  uid: 'lender',
  lenderType: LenderType.boutique,
  storefrontName: 'Studio Zari',
  description: '',
  city: 'Lahore',
  collectionHours: '',
  generalRentalTerms: '',
  cleaningPrepDays: 1,
  alterationPolicy: '',
  lateReturnPolicy: '',
  damagePolicy: '',
  missingAccessoryPolicy: '',
);

const _outfit = Outfit(
  id: 'outfit',
  lenderId: 'lender',
  title: 'Orange Organza Dupatta',
  description: 'Organza with a gold border',
  category: 'Dupatta',
  standardSize: 'M',
  condition: 'Like New',
  rentalPricePkr: 1400,
  city: 'Lahore',
  status: OutfitStatus.published,
);

class _RentalRepository extends Fake implements RentalRepository {
  final updates = StreamController<RentalBooking?>.broadcast();
  RentalBooking? booking;

  @override
  Future<LenderProfile> lenderProfile(String uid) async => _lender;

  @override
  Stream<Map<int, RentalDayKind>> watchAvailability(String outfitId) =>
      Stream.value({RentalDate.today: RentalDayKind.manual});

  @override
  Future<String> request(
    RentalQuote displayed, {
    required String note,
    required bool accepted,
    String? conversationId,
    String? revisionOf,
  }) async {
    expect(accepted, isTrue);
    booking = RentalBooking('deal', {
      'customerId': 'customer',
      'lenderId': _lender.uid,
      'customerName': 'Customer',
      'lenderName': _lender.storefrontName,
      'paymentPlan': 'central',
      'status': 'requested',
      'statusTimes': <String, Timestamp>{},
      'period': displayed.period.toMap(),
      'outfitId': displayed.outfit.id,
      'outfitSnapshot': displayed.outfitSnapshot,
      'agreement': displayed.policies,
      'rentalAmount': displayed.rentalAmount,
      'commissionAmount': displayed.commissionAmount,
      'securityDeposit': displayed.securityDeposit,
      'totalAmount': displayed.totalAmount,
      'dailyLateFeePkr': 0,
      'note': note,
    });
    return booking!.id;
  }

  @override
  Stream<RentalBooking?> watchBooking(String id) async* {
    yield booking;
    yield* updates.stream;
  }

  @override
  Future<void> requestChanges(
    String id,
    String reason, {
    RentalPeriod? proposedPeriod,
  }) async {
    expect(id, booking!.id);
    expect(proposedPeriod, isNull);
    booking = RentalBooking(id, {
      ...booking!.data,
      'status': 'changesRequested',
      'changeRequest': reason,
    });
    updates.add(booking);
  }
}

class _SignedInUser extends Fake implements User {
  _SignedInUser(this.uid);

  @override
  final String uid;

  @override
  bool get emailVerified => true;
}

class _DealAuth extends AuthProvider {
  _DealAuth() : super(firebaseReady: false);

  @override
  User get firebaseUser => _user;

  User _user = _SignedInUser('customer');

  @override
  UserProfile get userProfile => const UserProfile(
    uid: 'customer',
    fullName: 'Customer',
    email: 'customer@example.com',
    profileCompleted: true,
    lenderEnabled: false,
    activeMode: AccountMode.customer,
  );

  void switchToLender() {
    _user = _SignedInUser(_lender.uid);
    notifyListeners();
  }
}

RentalPeriod _period(int day) => RentalPeriod(
  event: day,
  start: day,
  end: day,
  collectionMinute: 600,
  returnMinute: 720,
);
void _narrowPhone(WidgetTester tester) {
  tester.view.physicalSize = const Size(320, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  testWidgets('customer submits a deal and lender requests a revision', (
    tester,
  ) async {
    _narrowPhone(tester);
    final repo = _RentalRepository();
    final auth = _DealAuth();
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      auth.dispose();
      await repo.updates.close();
    });
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider.value(value: RentalProvider(repository: repo)),
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ],
        child: MaterialApp(
          home: RentalRequestScreen(
            outfit: _outfit,
            initialPeriod: _period(RentalDate.today + 2),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final submit = find.widgetWithText(
      MehruButton,
      'Request Deal Confirmation',
    );
    final agreement = find.byType(CheckboxListTile);
    await tester.scrollUntilVisible(
      submit,
      160,
      scrollable: find.byType(Scrollable).first,
    );
    expect(tester.widget<MehruButton>(submit).onPressed, isNull);
    await tester.ensureVisible(agreement);
    await tester.tap(agreement);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      submit,
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(
      find.text('Awaiting Lender Confirmation · Ref. deal'),
      findsOneWidget,
    );
    expect(repo.booking!.total, 1400);

    auth.switchToLender();
    await tester.pumpAndSettle();
    final changes = find.text('Request Changes');
    await tester.scrollUntilVisible(
      changes,
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(changes);
    await tester.pumpAndSettle();
    final dialog = find.byType(AlertDialog);
    final send = find.descendant(
      of: dialog,
      matching: find.widgetWithText(FilledButton, 'Send changes'),
    );
    expect(tester.widget<FilledButton>(send).onPressed, isNull);
    await tester.enterText(
      find.descendant(of: dialog, matching: find.byType(TextField)),
      'Use the evening collection slot.',
    );
    await tester.pumpAndSettle();
    await tester.tap(send);
    await tester.pumpAndSettle();
    expect(repo.booking!.status, RentalStatus.changesRequested);
    expect(
      repo.booking!.data['changeRequest'],
      'Use the evening collection slot.',
    );
    tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position
        .jumpTo(0);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Requested changes'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Use the evening collection slot.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
