import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';


import '../models/marketplace_filter.dart';
import '../models/outfit.dart';
import '../models/style_preferences.dart';
import '../repositories/catalogue_repository.dart';
import '../services/catalogue_service.dart';
import '../services/local_storage_service.dart';

/// ViewModel for Customer Home discovery and Explore search/filtering.
class MarketplaceProvider extends ChangeNotifier {
  MarketplaceProvider({
    CatalogueRepository? catalogueRepository,
    LocalStorageService? localStorageService,
  }) : _repository = catalogueRepository ?? CatalogueRepository(),
       _localStorage = localStorageService ?? LocalStorageService();

  final CatalogueRepository _repository;
  final LocalStorageService _localStorage;

  // Home state
  List<Outfit> _recentlyAdded = const [];
  List<Outfit> _recommended = const [];
  List<Outfit> _nearby = const [];
  bool _isHomeLoading = false;
  String? _homeError;
  bool _homeLoadedOnce = false;

  // Explore state
  List<Outfit> _rawExploreOutfits = const [];
  DocumentSnapshot<Map<String, dynamic>>? _lastExploreDoc;
  bool _hasMoreExplore = false;
  bool _isExploreLoading = false;
  bool _isLoadingMore = false;
  int _exploreRequest = 0;
  String? _exploreError;
  MarketplaceFilter _filter = const MarketplaceFilter();
  List<String> _recentSearches = const [];

  List<Outfit> get recentlyAdded => _recentlyAdded;
  List<Outfit> get recommended => _recommended;
  List<Outfit> get nearby => _nearby;
  bool get isHomeLoading => _isHomeLoading;
  String? get homeError => _homeError;
  bool get homeLoadedOnce => _homeLoadedOnce;

  MarketplaceFilter get filter => _filter;
  bool get isExploreLoading => _isExploreLoading;
  bool get isLoadingMore => _isLoadingMore;
  bool get hasMoreExplore => _hasMoreExplore;
  String? get exploreError => _exploreError;
  List<String> get recentSearches => _recentSearches;

  StylePreferences? _activeStylePreferences;
  String? _activeCustomerCity;
  String? _activeStandardSize;

  List<Outfit> get exploreOutfits {
    final filtered = _repository.applyClientFilters(
      _rawExploreOutfits,
      _filter,
    );
    return _repository.sortOutfits(
      filtered,
      _filter.sort,
      stylePreferences: _activeStylePreferences,
      customerCity: _activeCustomerCity,
      standardSize: _activeStandardSize,
    );
  }

  void updatePersonalizationContext({
    StylePreferences? stylePreferences,
    String? customerCity,
    String? standardSize,
  }) {
    _activeStylePreferences = stylePreferences;
    _activeCustomerCity = customerCity;
    _activeStandardSize = standardSize;
  }

  Future<void> loadHome({
    required bool firebaseReady,
    StylePreferences? stylePreferences,
    String? customerCity,
    String? standardSize,
  }) async {
    updatePersonalizationContext(
      stylePreferences: stylePreferences,
      customerCity: customerCity,
      standardSize: standardSize,
    );

    if (!firebaseReady) {
      _homeLoadedOnce = true;
      _recentlyAdded = const [];
      _recommended = const [];
      _nearby = const [];
      notifyListeners();
      return;
    }

    _isHomeLoading = true;
    _homeError = null;
    notifyListeners();

    try {
      final recentPage = await _repository.fetchPublishedPage(
        filter: const MarketplaceFilter(sort: MarketplaceSort.recentlyAdded),
        pageSize: 12,
      );

      _recentlyAdded = recentPage.outfits.take(8).toList();
      _recommended = _repository
          .sortOutfits(
            recentPage.outfits.where((outfit) => outfit.rentalEnabled).toList(),
            MarketplaceSort.recommended,
            stylePreferences: stylePreferences,
            customerCity: customerCity,
            standardSize: standardSize,
          )
          .take(8)
          .toList();

      if (customerCity != null && customerCity.trim().isNotEmpty) {
        final nearbyPage = await _repository.fetchPublishedPage(
          filter: MarketplaceFilter(
            city: customerCity,
            sort: MarketplaceSort.recentlyAdded,
          ),
          pageSize: 8,
        );
        _nearby = nearbyPage.outfits
            .where((outfit) => outfit.rentalEnabled)
            .toList();
      } else {
        _nearby = const [];
      }

      _homeLoadedOnce = true;
    } catch (e) {
      debugPrint('Marketplace home: $e');
      _homeError = 'Could not load the marketplace. Please try again.';
    } finally {
      _isHomeLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadRecentSearches(String uid) async {
    _recentSearches = await _localStorage.getRecentSearches(uid);
    notifyListeners();
  }

  Future<void> clearRecentSearches(String uid) async {
    await _localStorage.clearRecentSearches(uid);
    _recentSearches = const [];
    notifyListeners();
  }

  Future<void> loadExplore({
    required bool firebaseReady,
    MarketplaceFilter? newFilter,
    String? uid,
    bool resetPagination = true,
  }) async {
    final request = ++_exploreRequest;
    if (newFilter != null) {
      _filter = newFilter;
    }
    final filter = _filter;
    _isLoadingMore = false;

    if (!firebaseReady) {
      _rawExploreOutfits = const [];
      _hasMoreExplore = false;
      _isExploreLoading = false;
      notifyListeners();
      return;
    }

    if (resetPagination) {
      _lastExploreDoc = null;
      _rawExploreOutfits = const [];
      _isExploreLoading = true;
      _exploreError = null;
      notifyListeners();
    }

    try {
      if (uid != null && filter.searchQuery.trim().isNotEmpty) {
        final searches = await _localStorage.saveRecentSearch(
          uid,
          filter.searchQuery,
        );
        if (request != _exploreRequest) return;
        _recentSearches = searches;
      }
      final page = await _fetchMatchingPage(filter, request);
      if (request != _exploreRequest) return;
      _rawExploreOutfits = page.outfits;
      _lastExploreDoc = page.lastDocument;
      _hasMoreExplore = page.hasMore;
    } catch (e) {
      if (request == _exploreRequest) {
        debugPrint('Marketplace catalogue: $e');
        _exploreError = 'Could not load outfits. Please try again.';
      }
    } finally {
      if (request == _exploreRequest) {
        _isExploreLoading = false;
        notifyListeners();
      }
    }
  }

  Future<OutfitPageResult> _fetchMatchingPage(
    MarketplaceFilter filter,
    int request, {
    DocumentSnapshot<Map<String, dynamic>>? startAfter,
  }) async {
    var cursor = startAfter;
    while (true) {
      final page = await _repository.fetchPublishedPage(
        filter: filter,
        startAfter: cursor,
      );
      if (request != _exploreRequest ||
          !page.hasMore ||
          page.lastDocument == null ||
          _repository.applyClientFilters(page.outfits, filter).isNotEmpty) {
        return page;
      }
      cursor = page.lastDocument;
    }
  }

  Future<void> loadMoreExplore({required bool firebaseReady}) async {
    if (!firebaseReady ||
        _isLoadingMore ||
        _isExploreLoading ||
        !_hasMoreExplore ||
        _lastExploreDoc == null) {
      return;
    }

    final request = _exploreRequest;
    _isLoadingMore = true;
    notifyListeners();

    try {
      final page = await _fetchMatchingPage(
        _filter,
        request,
        startAfter: _lastExploreDoc,
      );
      if (request != _exploreRequest) return;
      final existingIds = _rawExploreOutfits.map((o) => o.id).toSet();
      final additions = page.outfits
          .where((o) => !existingIds.contains(o.id))
          .toList();
      _rawExploreOutfits = [..._rawExploreOutfits, ...additions];
      _lastExploreDoc = page.lastDocument;
      _hasMoreExplore = page.hasMore;
    } catch (e) {
      if (request == _exploreRequest) {
        debugPrint('Marketplace catalogue: $e');
        _exploreError = 'Could not load outfits. Please try again.';
      }
    } finally {
      if (request == _exploreRequest) {
        _isLoadingMore = false;
        notifyListeners();
      }
    }
  }

  Future<Outfit?> fetchOutfitPreview(String outfitId) {
    return _repository.fetchPublishedOutfitById(outfitId);
  }

  void resetLocalState() {
    _exploreRequest++;
    _isExploreLoading = false;
    _isLoadingMore = false;
    _recentlyAdded = const [];
    _recommended = const [];
    _nearby = const [];
    _rawExploreOutfits = const [];
    _lastExploreDoc = null;
    _hasMoreExplore = false;
    _homeLoadedOnce = false;
    _homeError = null;
    _exploreError = null;
    _filter = const MarketplaceFilter();
    _recentSearches = const [];
    notifyListeners();
  }
}
