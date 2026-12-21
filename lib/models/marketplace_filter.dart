enum MarketplaceSort {
  recommended('Recommended'),
  recentlyAdded('Recently added'),
  priceLowToHigh('Price: Low to High'),
  priceHighToLow('Price: High to Low');

  const MarketplaceSort(this.label);
  final String label;
}

/// Filter and sort configuration for Marketplace Explore & Search.
class MarketplaceFilter {
  const MarketplaceFilter({
    this.searchQuery = '',
    this.occasion,
    this.category,
    this.city,
    this.standardSize,
    this.color,
    this.fabric,
    this.condition,
    this.minPricePkr,
    this.maxPricePkr,
    this.sort = MarketplaceSort.recommended,
  });

  final String searchQuery;
  final String? occasion;
  final String? category;
  final String? city;
  final String? standardSize;
  final String? color;
  final String? fabric;
  final String? condition;
  final int? minPricePkr;
  final int? maxPricePkr;
  final MarketplaceSort sort;

  int get activeFilterCount {
    var count = 0;
    if (occasion != null) count++;
    if (category != null) count++;
    if (city != null) count++;
    if (standardSize != null) count++;
    if (color != null) count++;
    if (fabric != null) count++;
    if (condition != null) count++;
    if (minPricePkr != null || maxPricePkr != null) count++;
    return count;
  }

  bool get hasActiveFilters => activeFilterCount > 0;

  bool get hasSearchOrFilters =>
      searchQuery.trim().isNotEmpty || hasActiveFilters;

  MarketplaceFilter copyWith({
    String? searchQuery,
    String? occasion,
    bool clearOccasion = false,
    String? category,
    bool clearCategory = false,
    String? city,
    bool clearCity = false,
    String? standardSize,
    bool clearStandardSize = false,
    String? color,
    bool clearColor = false,
    String? fabric,
    bool clearFabric = false,
    String? condition,
    bool clearCondition = false,
    int? minPricePkr,
    int? maxPricePkr,
    bool clearPrice = false,
    MarketplaceSort? sort,
  }) {
    return MarketplaceFilter(
      searchQuery: searchQuery ?? this.searchQuery,
      occasion: clearOccasion ? null : (occasion ?? this.occasion),
      category: clearCategory ? null : (category ?? this.category),
      city: clearCity ? null : (city ?? this.city),
      standardSize:
          clearStandardSize ? null : (standardSize ?? this.standardSize),
      color: clearColor ? null : (color ?? this.color),
      fabric: clearFabric ? null : (fabric ?? this.fabric),
      condition: clearCondition ? null : (condition ?? this.condition),
      minPricePkr: clearPrice ? null : (minPricePkr ?? this.minPricePkr),
      maxPricePkr: clearPrice ? null : (maxPricePkr ?? this.maxPricePkr),
      sort: sort ?? this.sort,
    );
  }

  MarketplaceFilter resetFiltersKeepSearch() {
    return MarketplaceFilter(searchQuery: searchQuery, sort: sort);
  }
}
