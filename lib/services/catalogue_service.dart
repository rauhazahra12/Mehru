import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/constants/app_constants.dart';
import '../models/marketplace_filter.dart';
import '../models/outfit.dart';

class OutfitPageResult {
  const OutfitPageResult({
    required this.outfits,
    required this.lastDocument,
    required this.hasMore,
  });

  final List<Outfit> outfits;
  final DocumentSnapshot<Map<String, dynamic>>? lastDocument;
  final bool hasMore;
}

/// Firestore read-only catalogue service for published customer-facing outfits.
class CatalogueService {
  CatalogueService({FirebaseFirestore? db}) : _firestore = db;

  FirebaseFirestore? _firestore;

  FirebaseFirestore get _db => _firestore ??= FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _outfitsCol =>
      _db.collection(AppConstants.outfitsCollection);

  /// Fetches a paginated slice of published outfits from Firestore.
  /// Applies at most one server-side equality/arrayContains filter alongside
  /// `status == 'published'` so queries remain index-safe.
  Future<OutfitPageResult> fetchPublishedOutfitsPage({
    MarketplaceFilter filter = const MarketplaceFilter(),
    DocumentSnapshot<Map<String, dynamic>>? startAfter,
    int pageSize = AppConstants.marketplacePageSize,
  }) async {
    Query<Map<String, dynamic>> query = _outfitsCol.where(
      'status',
      isEqualTo: OutfitStatus.published.value,
    );

    final hasEqualityFilter = filter.city != null ||
        filter.category != null ||
        filter.occasion != null;

    if (filter.category != null) {
      query = query.where('category', isEqualTo: filter.category);
    } else if (filter.city != null) {
      query = query.where('city', isEqualTo: filter.city);
    } else if (filter.occasion != null) {
      query = query.where('occasions', arrayContains: filter.occasion);
    }

    if (!hasEqualityFilter && filter.sort == MarketplaceSort.priceLowToHigh) {
      query = query.orderBy('rentalPricePkr', descending: false);
    } else if (!hasEqualityFilter &&
        filter.sort == MarketplaceSort.priceHighToLow) {
      query = query.orderBy('rentalPricePkr', descending: true);
    } else {
      query = query.orderBy('createdAt', descending: true);
    }

    if (startAfter != null) {
      query = query.startAfterDocument(startAfter);
    }

    final snapshot = await query.limit(pageSize).get();
    final outfits = snapshot.docs
        .map(Outfit.fromFirestore)
        .where((o) => o.isPublished)
        .toList();

    return OutfitPageResult(
      outfits: outfits,
      lastDocument: snapshot.docs.isNotEmpty ? snapshot.docs.last : null,
      hasMore: snapshot.docs.length == pageSize,
    );
  }

  Future<Outfit?> fetchPublishedOutfitById(String outfitId) async {
    final doc = await _outfitsCol.doc(outfitId).get();
    if (!doc.exists) return null;
    final outfit = Outfit.fromFirestore(doc);
    return outfit.isPublished ? outfit : null;
  }

  Future<OutfitPageResult> fetchPublishedLenderPage({
    required String lenderId,
    DocumentSnapshot<Map<String, dynamic>>? startAfter,
    int pageSize = AppConstants.marketplacePageSize,
  }) async {
    Query<Map<String, dynamic>> query = _outfitsCol
        .where('status', isEqualTo: OutfitStatus.published.value)
        .where('lenderId', isEqualTo: lenderId)
        .orderBy('createdAt', descending: true);
    if (startAfter != null) query = query.startAfterDocument(startAfter);
    final snapshot = await query.limit(pageSize).get();
    return OutfitPageResult(
      outfits: snapshot.docs.map(Outfit.fromFirestore).where((o) => o.isPublished).toList(),
      lastDocument: snapshot.docs.isNotEmpty ? snapshot.docs.last : null,
      hasMore: snapshot.docs.length == pageSize,
    );
  }
}
