import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mehru/models/lender_profile.dart';
import 'package:mehru/models/outfit.dart';
import 'package:mehru/models/rental_booking.dart';
import 'package:mehru/providers/inventory_provider.dart';
import 'package:mehru/providers/rental_provider.dart';
import 'package:mehru/repositories/rental_repository.dart';
import 'package:mehru/screens/auth/welcome_screen.dart';
import 'package:mehru/screens/lender/outfit_editor_screen.dart';
import 'package:mehru/screens/rentals/demo_checkout_screen.dart';
import 'package:mehru/screens/rentals/rental_request_screen.dart';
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
  @override
  Future<LenderProfile> lenderProfile(String uid) async => _lender;

  @override
  Stream<Map<int, RentalDayKind>> watchAvailability(String outfitId) =>
      Stream.value({RentalDate.today: RentalDayKind.manual});
}

void _narrowPhone(WidgetTester tester) {
  tester.view.physicalSize = const Size(320, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  testWidgets('illustrated outfit checkout takes rent-only screenshot proof', (
    tester,
  ) async {
    _narrowPhone(tester);
    const data = {
      'title': 'Orange Organza Dupatta',
      'status': 'published',
      'rentalEnabled': false,
      'rentalPricePkr': 1400,
      'securityDepositPkr': 2500,
    };
    final outfit = Outfit.fromMap({
      ...data,
      'mehruSeed': 'occasion-edit-v1',
    }, id: 'seeded-outfit');
    expect(outfit.canOpenDemoCheckout, isTrue);
    expect(
      Outfit.fromMap(data, id: 'regular-outfit').canOpenDemoCheckout,
      isFalse,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => DemoCheckoutScreen(outfit: outfit),
                ),
              ),
              child: const Text('Open checkout'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open checkout'));
    await tester.pumpAndSettle();
    expect(find.text('Checkout'), findsOneWidget);
    expect(find.text('PKR 1,400'), findsOneWidget);
    expect(find.text('Easypaisa'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) => widget is Image && widget.semanticLabel == 'Easypaisa',
      ),
      findsOneWidget,
    );
    expect(find.text('Cash at Collection'), findsNothing);
    expect(find.textContaining('Refundable deposit'), findsNothing);
    await tester.tap(find.text('JazzCash'));
    await tester.pumpAndSettle();
    final checkoutScroll = find.byType(Scrollable).first;
    for (final label in ['Sender platform', 'Sender mobile number']) {
      final field = find.widgetWithText(TextFormField, label).hitTestable();
      await tester.scrollUntilVisible(field, 80, scrollable: checkoutScroll);
      expect(field, findsOneWidget);
    }
    final screenshot = find.text('Select screenshot');
    await tester.scrollUntilVisible(
      screenshot,
      120,
      scrollable: checkoutScroll,
    );
    expect(screenshot, findsOneWidget);
    final submit = find.text('Submit payment proof');
    await tester.scrollUntilVisible(submit, 120, scrollable: checkoutScroll);
    await tester.pumpAndSettle();
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('Attach a screenshot before submitting.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('welcome actions fit a short phone through scrolling', (
    tester,
  ) async {
    _narrowPhone(tester);
    tester.view.physicalSize = const Size(320, 480);
    var tappedSignIn = false;
    await tester.pumpWidget(
      MaterialApp(
        home: WelcomeScreen(
          onSignIn: () => tappedSignIn = true,
          onCreateAccount: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -400));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign In'));
    expect(tappedSignIn, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('listing measurements accept either unit on a narrow phone', (
    tester,
  ) async {
    _narrowPhone(tester);
    await tester.pumpWidget(
      Provider<InventoryProvider>(
        create: (_) => InventoryProvider(),
        child: const MaterialApp(
          home: OutfitEditorScreen(lender: _lender, outfit: _outfit),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final list = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text('Size and fit').hitTestable(),
      200,
      scrollable: list,
    );
    await tester.tap(find.text('Size and fit'));
    await tester.pumpAndSettle();

    final shoulder = find.ancestor(
      of: find.text('Shoulder'),
      matching: find.byType(Table),
    );
    await tester.scrollUntilVisible(shoulder, 130, scrollable: list);
    final fields = find.descendant(
      of: shoulder,
      matching: find.byType(TextFormField),
    );
    await tester.enterText(fields.at(0), '15.5');
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextFormField>(fields.at(1)).controller!.text,
      '39.37',
    );
    expect(
      tester.widget<TextFormField>(fields.at(2)).controller!.text,
      isEmpty,
    );

    expect(tester.takeException(), isNull);
  });

  testWidgets('rental dates open a calendar and times accept manual entry', (
    tester,
  ) async {
    _narrowPhone(tester);
    await tester.pumpWidget(
      Provider<RentalProvider>(
        create: (_) => RentalProvider(repository: _RentalRepository()),
        child: const MaterialApp(home: RentalRequestScreen(outfit: _outfit)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Event date'));
    await tester.pumpAndSettle();
    final calendar = tester.widget<CalendarDatePicker>(
      find.byType(CalendarDatePicker),
    );
    final today = RentalDate.today;
    expect(calendar.selectableDayPredicate!(RentalDate.asDate(today)), isFalse);
    expect(
      calendar.selectableDayPredicate!(RentalDate.asDate(today + 1)),
      isTrue,
    );
    await tester.tap(find.text('Cancel', skipOffstage: false).hitTestable());
    await tester.pumpAndSettle();

    final time = find.widgetWithText(TextField, 'Collection time');
    await tester.scrollUntilVisible(
      time,
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(time, '24:00');
    await tester.pump();
    expect(find.text('Enter a time like 14:30.'), findsOneWidget);
    await tester.enterText(time, '14:30');
    await tester.pump();
    expect(find.text('Enter a time like 14:30.'), findsNothing);
    expect(RentalDate.parseTimeInput('14:30'), 870);
    expect(tester.takeException(), isNull);
  });
}
