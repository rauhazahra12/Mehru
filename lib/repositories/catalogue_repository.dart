import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/constants/app_constants.dart';
import '../models/marketplace_filter.dart';
import '../models/outfit.dart';
import '../models/style_preferences.dart';
import '../services/catalogue_service.dart';

/// Coordinates Firestore catalogue queries, client-side multi-filter matching,
/// sorting, and deterministic personalized recommendation ranking.
class CatalogueRepository {
  CatalogueRepository({CatalogueService? catalogueService})
      : _catalogueService = catalogueService ?? CatalogueService();

  final CatalogueService _catalogueService;

  Future<OutfitPageResult> fetchPublishedPage({
    MarketplaceFilter filter = const MarketplaceFilter(),
    DocumentSnapshot<Map<String, dynamic>>? startAfter,
    int pageSize = AppConstants.marketplacePageSize,
  }) {
    return _catalogueService.fetchPublishedOutfitsPage(
      filter: filter,
      startAfter: startAfter,
      pageSize: pageSize,
    );
  }

  Future<Outfit?> fetchPublishedOutfitById(String outfitId) {
    return _catalogueService.fetchPublishedOutfitById(outfitId);
  }

  /// Filters a list of outfits against all active [filter] criteria and
  /// strictly enforces `outfit.isPublished`.
  List<Outfit> applyClientFilters(
    List<Outfit> outfits,
    MarketplaceFilter filter,
  ) {
    final query = filter.searchQuery.trim().toLowerCase();

    return outfits.where((outfit) {
      if (!outfit.isPublished) return false;

      if (query.isNotEmpty) {
        final searchable = <String>[
          outfit.title,
          outfit.category,
          outfit.city,
          if (outfit.fabric != null) outfit.fabric!,
          if (outfit.lenderName != null) outfit.lenderName!,
          ...outfit.occasions,
          ...outfit.styleTags,
        ].join(' ').toLowerCase();
        if (!searchable.contains(query)) return false;
      }

      if (filter.occasion != null &&
          !_containsIgnoreCase(outfit.occasions, filter.occasion!)) {
        return false;
      }

      if (filter.category != null &&
          !_equalsCategory(outfit.category, filter.category!)) {
        return false;
      }

      if (filter.city != null &&
          outfit.city.toLowerCase() != filter.city!.toLowerCase()) {
        return false;
      }

      if (filter.standardSize != null &&
          outfit.standardSize.toLowerCase() !=
              filter.standardSize!.toLowerCase()) {
        return false;
      }

      if (filter.color != null &&
          !_containsIgnoreCase(outfit.colors, filter.color!)) {
        return false;
      }

      if (filter.fabric != null &&
          (outfit.fabric ?? '').toLowerCase() !=
              filter.fabric!.toLowerCase()) {
        return false;
      }

      if (filter.condition != null &&
          outfit.condition.toLowerCase() != filter.condition!.toLowerCase()) {
        return false;
      }

      if (filter.minPricePkr != null &&
          outfit.rentalPricePkr < filter.minPricePkr!) {
        return false;
      }

      if (filter.maxPricePkr != null &&
          outfit.rentalPricePkr > filter.maxPricePkr!) {
        return false;
      }

      return true;
    }).toList();
  }

  /// Sorts outfits using the selected [MarketplaceSort].
  List<Outfit> sortOutfits(
    List<Outfit> outfits,
    MarketplaceSort sort, {
    StylePreferences? stylePreferences,
    String? customerCity,
    String? standardSize,
  }) {
    final sorted = List<Outfit>.from(outfits);
    switch (sort) {
      case MarketplaceSort.priceLowToHigh:
        sorted.sort((a, b) => a.rentalPricePkr.compareTo(b.rentalPricePkr));
      case MarketplaceSort.priceHighToLow:
        sorted.sort((a, b) => b.rentalPricePkr.compareTo(a.rentalPricePkr));
      case MarketplaceSort.recentlyAdded:
        sorted.sort((a, b) {
          final aDate = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
          final bDate = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
          return bDate.compareTo(aDate);
        });
      case MarketplaceSort.recommended:
        sorted.sort((a, b) {
          final scoreB = scoreOutfit(
            b,
            stylePreferences: stylePreferences,
            customerCity: customerCity,
            standardSize: standardSize,
          );
          final scoreA = scoreOutfit(
            a,
            stylePreferences: stylePreferences,
            customerCity: customerCity,
            standardSize: standardSize,
          );
          if (scoreB != scoreA) return scoreB.compareTo(scoreA);
          final aDate = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
          final bDate = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
          return bDate.compareTo(aDate);
        });
    }
    return sorted;
  }

  /// Lightweight deterministic recommendation score based on customer profile
  /// and consented style preferences. Never uses skipped or unconsented prefs.
  int scoreOutfit(
    Outfit outfit, {
    StylePreferences? stylePreferences,
    String? customerCity,
    String? standardSize,
  }) {
    var score = 0;

    if (customerCity != null &&
        customerCity.isNotEmpty &&
        outfit.city.toLowerCase() == customerCity.toLowerCase()) {
      score += 2;
    }

    if (standardSize != null &&
        standardSize.isNotEmpty &&
        outfit.standardSize.toLowerCase() == standardSize.toLowerCase()) {
      score += 2;
    }

    final canUseStyle = stylePreferences != null &&
        !stylePreferences.skipped &&
        stylePreferences.gulConsent;

    if (!canUseStyle) {
      return score;
    }

    for (final occasion in stylePreferences.occasions) {
      if (_containsIgnoreCase(outfit.occasions, occasion)) {
        score += 3;
      }
    }

    for (final category in stylePreferences.categories) {
      if (_equalsCategory(outfit.category, category)) {
        score += 4;
      }
    }

    for (final color in stylePreferences.colors) {
      if (_containsIgnoreCase(outfit.colors, color)) {
        score += 2;
      }
    }

    for (final style in stylePreferences.styles) {
      if (_containsIgnoreCase(outfit.styleTags, style)) {
        score += 2;
      }
    }

    if (outfit.rentalPricePkr >= stylePreferences.minBudgetPkr &&
        outfit.rentalPricePkr <= stylePreferences.maxBudgetPkr) {
      score += 3;
    }

    return score;
  }

  static bool _containsIgnoreCase(List<String> list, String target) {
    final lower = target.toLowerCase();
    return list.any((item) => item.toLowerCase() == lower);
  }

  static bool _equalsCategory(String outfitCategory, String filterCategory) {
    final a = outfitCategory.trim().toLowerCase();
    final b = filterCategory.trim().toLowerCase();
    if (a == b) return true;
    // Handle common transliteration variants ('Pishwas' / 'Peshwas').
    if ((a == 'pishwas' || a == 'peshwas') &&
        (b == 'pishwas' || b == 'peshwas')) {
      return true;
    }
    return false;
  }
}
