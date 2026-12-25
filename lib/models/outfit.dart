import 'package:cloud_firestore/cloud_firestore.dart';

enum OutfitStatus {
  draft('draft', 'Draft'),
  published('published', 'Published'),
  hidden('hidden', 'Hidden'),
  suspended('suspended', 'Suspended'),
  archived('archived', 'Archived');

  const OutfitStatus(this.value, this.label);

  final String value;
  final String label;

  static OutfitStatus fromString(String? raw) {
    return OutfitStatus.values.firstWhere(
      (s) => s.value == raw,
      orElse: () => OutfitStatus.draft,
    );
  }
}

/// Shared Outfit listing model stored in `outfits/{outfitId}`.
/// Compatible with Module 3 (Discovery) and Module 5 (Lender Inventory).
class Outfit {
  const Outfit({
    required this.id,
    required this.lenderId,
    this.lenderName,
    required this.title,
    required this.description,
    required this.category,
    this.occasions = const [],
    this.colors = const [],
    this.styleTags = const [],
    this.fabric,
    this.embellishment,
    required this.standardSize,
    this.measurements = const {},
    this.fabricStretch,
    this.fitDescription,
    this.alterationPolicy,
    this.includedAccessories = const [],
    this.rentalDurationDays,
    this.pickupSummary,
    this.additionalDailyRatePkr,
    this.dailyLateFeePkr,
    this.cleaningBufferDays,
    this.cleaningRequirements,
    this.damagePolicy,
    this.missingAccessoryPolicy,
    required this.condition,
    required this.rentalPricePkr,
    this.securityDepositPkr = 0,
    this.coverImageUrl,
    this.imageUrls = const [],
    this.rentalEnabled = true,
    this.isDemoListing = false,
    required this.city,
    required this.status,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String lenderId;
  final String? lenderName;
  final String title;
  final String description;
  final String category;
  final List<String> occasions;
  final List<String> colors;
  final List<String> styleTags;
  final String? fabric;
  final String? embellishment;
  final String standardSize;
  final Map<String, dynamic> measurements;
  final String? fabricStretch;
  final String? fitDescription;
  final String? alterationPolicy;
  final List<String> includedAccessories;
  final int? rentalDurationDays;
  final String? pickupSummary;
  final int? additionalDailyRatePkr;
  final int? dailyLateFeePkr;
  final int? cleaningBufferDays;
  final String? cleaningRequirements;
  final String? damagePolicy;
  final String? missingAccessoryPolicy;
  final String condition;
  final int rentalPricePkr;
  final int securityDepositPkr;
  final String? coverImageUrl;
  final List<String> imageUrls;
  final bool rentalEnabled;
  final bool isDemoListing;
  final String city;
  final OutfitStatus status;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isPublished => status == OutfitStatus.published;
  bool get canOpenDemoCheckout => isPublished && isDemoListing && !rentalEnabled;

  String? get primaryImageUrl {
    final cover = coverImageUrl?.trim();
    if (cover != null && cover.isNotEmpty) return cover;
    if (imageUrls.isNotEmpty && imageUrls.first.trim().isNotEmpty) {
      return imageUrls.first.trim();
    }
    return null;
  }

  factory Outfit.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    return Outfit.fromMap(doc.data() ?? <String, dynamic>{}, id: doc.id);
  }

  factory Outfit.fromMap(Map<String, dynamic> data, {required String id}) {
    return Outfit(
      id: id,
      lenderId: (data['lenderId'] as String?) ?? '',
      lenderName: data['lenderName'] as String?,
      title: (data['title'] as String?) ?? '',
      description: (data['description'] as String?) ?? '',
      category: (data['category'] as String?) ?? '',
      occasions: _stringList(data['occasions']),
      colors: _stringList(data['colors']),
      styleTags: _stringList(data['styleTags']),
      fabric: data['fabric'] as String?,
      embellishment: data['embellishment'] as String?,
      standardSize: (data['standardSize'] as String?) ?? '',
      measurements: data['measurements'] is Map<String, dynamic>
          ? Map<String, dynamic>.from(
              data['measurements'] as Map<String, dynamic>,
            )
          : const {},
      fabricStretch: data['fabricStretch'] as String?,
      fitDescription: data['fitDescription'] as String?,
      alterationPolicy: data['alterationPolicy'] as String?,
      includedAccessories: _stringList(data['includedAccessories']),
      rentalDurationDays: (data['rentalDurationDays'] as num?)?.toInt(),
      pickupSummary: data['pickupSummary'] as String?,
      additionalDailyRatePkr: (data['additionalDailyRatePkr'] as num?)?.toInt(),
      dailyLateFeePkr: (data['dailyLateFeePkr'] as num?)?.toInt(),
      cleaningBufferDays: (data['cleaningBufferDays'] as num?)?.toInt(),
      cleaningRequirements: data['cleaningRequirements'] as String?,
      damagePolicy: data['damagePolicy'] as String?,
      missingAccessoryPolicy: data['missingAccessoryPolicy'] as String?,
      condition: (data['condition'] as String?) ?? 'Gently Worn',
      rentalPricePkr: (data['rentalPricePkr'] as num?)?.toInt() ?? 0,
      securityDepositPkr: (data['securityDepositPkr'] as num?)?.toInt() ?? 0,
      coverImageUrl: data['coverImageUrl'] as String?,
      imageUrls: _stringList(data['imageUrls']),
      rentalEnabled: data['rentalEnabled'] != false,
      isDemoListing: data['mehruSeed'] == 'occasion-edit-v1',
      city: (data['city'] as String?) ?? '',
      status: OutfitStatus.fromString(data['status'] as String?),
      createdAt: _parseTimestamp(data['createdAt']),
      updatedAt: _parseTimestamp(data['updatedAt']),
    );
  }

  Map<String, dynamic> toFirestoreMap({bool isCreate = false}) {
    return {
      'id': id,
      'lenderId': lenderId,
      if (lenderName != null) 'lenderName': lenderName,
      'title': title.trim(),
      'description': description.trim(),
      'category': category,
      'occasions': occasions,
      'colors': colors,
      'styleTags': styleTags,
      'fabric': fabric,
      'embellishment': embellishment,
      'standardSize': standardSize,
      'measurements': measurements,
      if (fabricStretch != null) 'fabricStretch': fabricStretch,
      if (fitDescription != null) 'fitDescription': fitDescription,
      if (alterationPolicy != null) 'alterationPolicy': alterationPolicy,
      'includedAccessories': includedAccessories,
      'rentalDurationDays': rentalDurationDays,
      if (pickupSummary != null) 'pickupSummary': pickupSummary,
      'additionalDailyRatePkr': additionalDailyRatePkr,
      'dailyLateFeePkr': dailyLateFeePkr,
      'cleaningBufferDays': cleaningBufferDays,
      'cleaningRequirements': cleaningRequirements,
      'damagePolicy': damagePolicy,
      'missingAccessoryPolicy': missingAccessoryPolicy,
      'condition': condition,
      'rentalPricePkr': rentalPricePkr,
      'securityDepositPkr': securityDepositPkr,
      'coverImageUrl': coverImageUrl,
      'imageUrls': imageUrls,
      'city': city,
      'status': status.value,
      if (isCreate)
        'createdAt': createdAt != null
            ? Timestamp.fromDate(createdAt!)
            : FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  static List<String> _stringList(dynamic raw) {
    if (raw is List) {
      return raw.whereType<String>().toList();
    }
    return const [];
  }

  static DateTime? _parseTimestamp(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }
}
