import 'package:cloud_firestore/cloud_firestore.dart';

enum LenderType {
  individual('individual', 'Individual Outfit Owner',
      'Share pieces from your personal occasionwear wardrobe.'),
  boutique('boutique', 'Boutique or Fashion Business',
      'Manage a curated studio or designer rental collection.');

  const LenderType(this.value, this.title, this.subtitle);

  final String value;
  final String title;
  final String subtitle;

  static LenderType fromString(String? raw) {
    return LenderType.values.firstWhere(
      (t) => t.value == raw,
      orElse: () => LenderType.individual,
    );
  }
}

/// Public storefront profile and rental policies stored at `lenders/{uid}`.
class LenderProfile {
  const LenderProfile({
    required this.uid,
    required this.lenderType,
    required this.storefrontName,
    required this.description,
    required this.city,
    this.logoUrl,
    required this.collectionHours,
    required this.generalRentalTerms,
    required this.cleaningPrepDays,
    required this.alterationPolicy,
    required this.lateReturnPolicy,
    required this.damagePolicy,
    required this.missingAccessoryPolicy,
    this.emailVerified = true,
    this.lenderTermsAcceptedAt,
    this.activeListingsCount = 0,
    this.completedRentalsCount = 0,
    this.ratingAverage,
    this.reviewCount = 0,
    this.createdAt,
    this.updatedAt,
  });

  final String uid;
  final LenderType lenderType;
  final String storefrontName;
  final String description;
  final String city;
  final String? logoUrl;
  final String collectionHours;
  final String generalRentalTerms;
  final int cleaningPrepDays;
  final String alterationPolicy;
  final String lateReturnPolicy;
  final String damagePolicy;
  final String missingAccessoryPolicy;
  final bool emailVerified;
  final DateTime? lenderTermsAcceptedAt;

  // Reserved authoritative / aggregate fields for future modules (never user-edited directly).
  final int activeListingsCount;
  final int completedRentalsCount;
  final double? ratingAverage;
  final int reviewCount;

  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory LenderProfile.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    return LenderProfile(
      uid: (data['uid'] as String?) ?? doc.id,
      lenderType: LenderType.fromString(data['lenderType'] as String?),
      storefrontName: (data['storefrontName'] as String?) ?? '',
      description: (data['description'] as String?) ?? '',
      city: (data['city'] as String?) ?? '',
      logoUrl: data['logoUrl'] as String?,
      collectionHours: (data['collectionHours'] as String?) ?? '',
      generalRentalTerms: (data['generalRentalTerms'] as String?) ?? '',
      cleaningPrepDays: (data['cleaningPrepDays'] as num?)?.toInt() ?? 2,
      alterationPolicy: (data['alterationPolicy'] as String?) ?? '',
      lateReturnPolicy: (data['lateReturnPolicy'] as String?) ?? '',
      damagePolicy: (data['damagePolicy'] as String?) ?? '',
      missingAccessoryPolicy: (data['missingAccessoryPolicy'] as String?) ?? '',
      emailVerified: (data['emailVerified'] as bool?) ?? true,
      lenderTermsAcceptedAt:
          (data['lenderTermsAcceptedAt'] as Timestamp?)?.toDate(),
      activeListingsCount: (data['activeListingsCount'] as num?)?.toInt() ?? 0,
      completedRentalsCount:
          (data['completedRentalsCount'] as num?)?.toInt() ?? 0,
      ratingAverage: (data['ratingAverage'] as num?)?.toDouble(),
      reviewCount: (data['reviewCount'] as num?)?.toInt() ?? 0,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toCreateMap() {
    return {
      'uid': uid,
      'lenderType': lenderType.value,
      'storefrontName': storefrontName.trim(),
      'description': description.trim(),
      'city': city,
      'logoUrl': logoUrl,
      'collectionHours': collectionHours.trim(),
      'generalRentalTerms': generalRentalTerms.trim(),
      'cleaningPrepDays': cleaningPrepDays,
      'alterationPolicy': alterationPolicy.trim(),
      'lateReturnPolicy': lateReturnPolicy.trim(),
      'damagePolicy': damagePolicy.trim(),
      'missingAccessoryPolicy': missingAccessoryPolicy.trim(),
      'emailVerified': true,
      'lenderTermsAcceptedAt': FieldValue.serverTimestamp(),
      'activeListingsCount': 0,
      'completedRentalsCount': 0,
      'ratingAverage': null,
      'reviewCount': 0,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  Map<String, dynamic> toUpdateMap() {
    return {
      'lenderType': lenderType.value,
      'storefrontName': storefrontName.trim(),
      'description': description.trim(),
      'city': city,
      'logoUrl': logoUrl,
      'collectionHours': collectionHours.trim(),
      'generalRentalTerms': generalRentalTerms.trim(),
      'cleaningPrepDays': cleaningPrepDays,
      'alterationPolicy': alterationPolicy.trim(),
      'lateReturnPolicy': lateReturnPolicy.trim(),
      'damagePolicy': damagePolicy.trim(),
      'missingAccessoryPolicy': missingAccessoryPolicy.trim(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }
}

/// Restricted private lender document stored at `lenders_private/{uid}`
/// containing exact collection address, instructions, and private contact number.
class LenderPrivateContact {
  const LenderPrivateContact({
    required this.uid,
    required this.contactNumber,
    required this.collectionAddress,
    required this.collectionInstructions,
    this.updatedAt,
  });

  final String uid;
  final String contactNumber;
  final String collectionAddress;
  final String collectionInstructions;
  final DateTime? updatedAt;

  factory LenderPrivateContact.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    return LenderPrivateContact(
      uid: (data['uid'] as String?) ?? doc.id,
      contactNumber: (data['contactNumber'] as String?) ?? '',
      collectionAddress: (data['collectionAddress'] as String?) ?? '',
      collectionInstructions: (data['collectionInstructions'] as String?) ?? '',
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toFirestoreMap() {
    return {
      'uid': uid,
      'contactNumber': contactNumber,
      'collectionAddress': collectionAddress.trim(),
      'collectionInstructions': collectionInstructions.trim(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }
}
