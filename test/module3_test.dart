import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mehru/models/account_mode.dart';
import 'package:mehru/models/marketplace_filter.dart';
import 'package:mehru/models/outfit.dart';
import 'package:mehru/models/style_preferences.dart';
import 'package:mehru/models/user_profile.dart';
import 'package:mehru/providers/auth_provider.dart';
import 'package:mehru/providers/lender_provider.dart';
import 'package:mehru/providers/marketplace_provider.dart';
import 'package:mehru/providers/profile_provider.dart';
import 'package:mehru/repositories/catalogue_repository.dart';
import 'package:mehru/screens/navigation/main_navigation_shell.dart';
import 'package:mehru/services/catalogue_service.dart';
import 'package:mehru/widgets/outfit_skeleton_card.dart';
import 'package:provider/provider.dart';

class _FakeAuthProvider extends AuthProvider {
  _FakeAuthProvider(this._profile) : super(firebaseReady: false);

  final UserProfile _profile;

  @override
  UserProfile? get userProfile => _profile;
}

class _StubCatalogueService extends CatalogueService {
  _StubCatalogueService();

  @override
  Future<OutfitPageResult> fetchPublishedOutfitsPage({
    MarketplaceFilter filter = const MarketplaceFilter(),
    dynamic startAfter,
    int pageSize = 16,
  }) async {
    return const OutfitPageResult(
      outfits: [],
      lastDocument: null,
      hasMore: false,
    );
  }
}

Outfit _sampleOutfit({
  required String id,
  required String title,
  String category = 'Lehenga',
  List<String> occasions = const ['Walima'],
  List<String> colors = const ['Dusty Rose'],
  List<String> styleTags = const ['Traditional'],
  String fabric = 'Organza',
  String standardSize = 'M',
  String condition = 'Like New',
  int price = 8500,
  String city = 'Lahore',
  OutfitStatus status = OutfitStatus.published,
  DateTime? createdAt,
}) {
  return Outfit(
    id: id,
    lenderId: 'lender-1',
    lenderName: 'Studio Zari',
    title: title,
    description: 'Hand-finished occasionwear piece.',
    category: category,
    occasions: occasions,
    colors: colors,
    styleTags: styleTags,
    fabric: fabric,
    standardSize: standardSize,
    condition: condition,
    rentalPricePkr: price,
    securityDepositPkr: 5000,
    city: city,
    status: status,
    createdAt: createdAt ?? DateTime(2026, 12, 1),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  group('Outfit model serialization', () {
    test('round-trips map fields and status values', () {
      final outfit = _sampleOutfit(
        id: 'out-1',
        title: 'Gulabi Lehenga',
        status: OutfitStatus.published,
      );
      final map = outfit.toFirestoreMap(isCreate: true);
      final restored = Outfit.fromMap(map, id: 'out-1');

      expect(restored.id, 'out-1');
      expect(restored.title, 'Gulabi Lehenga');
      expect(restored.category, 'Lehenga');
      expect(restored.occasions, ['Walima']);
      expect(restored.rentalPricePkr, 8500);
      expect(restored.status, OutfitStatus.published);
      expect(restored.isPublished, isTrue);
    });

    test('parses all listing statuses', () {
      expect(OutfitStatus.fromString('draft'), OutfitStatus.draft);
      expect(OutfitStatus.fromString('published'), OutfitStatus.published);
      expect(OutfitStatus.fromString('hidden'), OutfitStatus.hidden);
      expect(OutfitStatus.fromString('suspended'), OutfitStatus.suspended);
      expect(OutfitStatus.fromString('archived'), OutfitStatus.archived);
    });
  });

  group('CatalogueRepository filtering, visibility & sorting', () {
    final repo = CatalogueRepository(catalogueService: _StubCatalogueService());
    final outfits = [
      _sampleOutfit(
        id: '1',
        title: 'Gulabi Lehenga',
        category: 'Lehenga',
        occasions: ['Walima', 'Wedding'],
        colors: ['Dusty Rose'],
        price: 8500,
        city: 'Lahore',
        status: OutfitStatus.published,
        createdAt: DateTime(2026, 12, 10),
      ),
      _sampleOutfit(
        id: '2',
        title: 'Emerald Gharara',
        category: 'Gharara',
        occasions: ['Mehndi'],
        colors: ['Emerald'],
        fabric: 'Silk',
        standardSize: 'S',
        price: 12000,
        city: 'Karachi',
        status: OutfitStatus.published,
        createdAt: DateTime(2026, 12, 12),
      ),
      _sampleOutfit(
        id: '3',
        title: 'Secret Draft Pishwas',
        category: 'Peshwas',
        occasions: ['Barat'],
        price: 6000,
        status: OutfitStatus.draft,
      ),
      _sampleOutfit(
        id: '4',
        title: 'Archived Saree',
        category: 'Saree',
        occasions: ['Formal'],
        price: 5000,
        status: OutfitStatus.archived,
      ),
    ];

    test('excludes unpublished listings from customer results', () {
      final visible = repo.applyClientFilters(outfits, const MarketplaceFilter());
      expect(visible.map((o) => o.id).toList(), ['1', '2']);
    });

    test('filters by search query, occasion, city, and price range', () {
      final bySearch = repo.applyClientFilters(
        outfits,
        const MarketplaceFilter(searchQuery: 'gharara'),
      );
      expect(bySearch.map((o) => o.id).toList(), ['2']);

      final byMulti = repo.applyClientFilters(
        outfits,
        const MarketplaceFilter(
          occasion: 'Walima',
          city: 'Lahore',
          minPricePkr: 7000,
          maxPricePkr: 10000,
        ),
      );
      expect(byMulti.map((o) => o.id).toList(), ['1']);
    });

    test('sorts by price low-to-high and high-to-low', () {
      final published = repo.applyClientFilters(outfits, const MarketplaceFilter());
      final lowToHigh = repo.sortOutfits(
        published,
        MarketplaceSort.priceLowToHigh,
      );
      expect(lowToHigh.map((o) => o.rentalPricePkr).toList(), [8500, 12000]);

      final highToLow = repo.sortOutfits(
        published,
        MarketplaceSort.priceHighToLow,
      );
      expect(highToLow.map((o) => o.rentalPricePkr).toList(), [12000, 8500]);
    });

    test('ranks outfits using consented style preferences and ignores skipped',
        () {
      final consentedPrefs = const StylePreferences(
        occasions: ['Mehndi'],
        categories: ['Gharara'],
        colors: ['Emerald'],
        minBudgetPkr: 10000,
        maxBudgetPkr: 15000,
        gulConsent: true,
        skipped: false,
      );

      final published = repo.applyClientFilters(outfits, const MarketplaceFilter());
      final ranked = repo.sortOutfits(
        published,
        MarketplaceSort.recommended,
        stylePreferences: consentedPrefs,
      );
      expect(ranked.first.id, '2');

      // When skipped=true, style preferences must not influence ranking.
      final skippedPrefs = consentedPrefs.copyWith(skipped: true);
      expect(
        repo.scoreOutfit(outfits[1], stylePreferences: skippedPrefs),
        0,
      );
    });
  });

  group('Customer Home & Explore UI states and navigation', () {
    testWidgets('shows empty marketplace state and navigates Home -> Explore',
        (tester) async {
      final auth = _FakeAuthProvider(
        const UserProfile(
          uid: 'u1',
          fullName: 'Areeba Khan',
          email: 'areeba@mehru.pk',
          city: 'Lahore',
          profileCompleted: true,
          lenderEnabled: false,
          activeMode: AccountMode.customer,
        ),
      );
      final marketplace = MarketplaceProvider(
        catalogueRepository: CatalogueRepository(
          catalogueService: _StubCatalogueService(),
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
            ChangeNotifierProvider<MarketplaceProvider>.value(
              value: marketplace,
            ),
          ],
          child: const MaterialApp(home: MainNavigationShell()),
        ),
      );
      await tester.pumpAndSettle();

      // Home greeting & empty state (scroll to verify below-the-fold card)
      expect(find.text('Hello, Areeba'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('The atelier is preparing its first edit'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        find.text('The atelier is preparing its first edit'),
        findsOneWidget,
      );

      // Scroll back up to tap Mehndi occasion chip -> opens Explore with Mehndi filter active
      await tester.scrollUntilVisible(
        find.text('Mehndi'),
        -200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Mehndi'));
      await tester.pumpAndSettle();

      expect(find.text('Explore'), findsNWidgets(2)); // Header + BottomNav
      expect(find.text('Filters (1)'), findsOneWidget);
      expect(find.text('No matching outfits found'), findsOneWidget);
    });

    testWidgets('renders OutfitSkeletonCard cleanly', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(child: OutfitSkeletonCard(width: 164)),
          ),
        ),
      );
      expect(find.byType(OutfitSkeletonCard), findsOneWidget);
    });
  });
}
