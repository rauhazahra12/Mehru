import 'package:cloud_firestore/cloud_firestore.dart';
import 'account_mode.dart';

/// Private user profile document stored at `users/{uid}` in Cloud Firestore.
class UserProfile {
  const UserProfile({
    required this.uid,
    required this.fullName,
    required this.email,
    this.phoneNumber,
    this.city,
    this.profilePhotoUrl,
    required this.profileCompleted,
    required this.lenderEnabled,
    required this.activeMode,
    this.termsAcceptedAt,
    this.createdAt,
    this.updatedAt,
  });

  final String uid;
  final String fullName;
  final String email;
  final String? phoneNumber;
  final String? city;
  final String? profilePhotoUrl;
  final bool profileCompleted;
  final bool lenderEnabled;
  final AccountMode activeMode;
  final DateTime? termsAcceptedAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// Whether the user has selected a mode (stored in Firestore or inferred).
  bool get hasSelectedMode => activeMode == AccountMode.customer || activeMode == AccountMode.lender;

  factory UserProfile.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? <String, dynamic>{};
    return UserProfile(
      uid: (data['uid'] as String?) ?? doc.id,
      fullName: (data['fullName'] as String?) ?? '',
      email: (data['email'] as String?) ?? '',
      phoneNumber: data['phoneNumber'] as String?,
      city: data['city'] as String?,
      profilePhotoUrl: data['profilePhotoUrl'] as String?,
      profileCompleted: (data['profileCompleted'] as bool?) ?? false,
      lenderEnabled: (data['lenderEnabled'] as bool?) ?? false,
      activeMode: AccountMode.fromString(data['activeMode'] as String?),
      termsAcceptedAt: _parseTimestamp(data['termsAcceptedAt']),
      createdAt: _parseTimestamp(data['createdAt']),
      updatedAt: _parseTimestamp(data['updatedAt']),
    );
  }

  Map<String, dynamic> toCreateMap() {
    return {
      'uid': uid,
      'fullName': fullName,
      'email': email,
      'phoneNumber': phoneNumber,
      'city': city,
      'profilePhotoUrl': profilePhotoUrl,
      'profileCompleted': profileCompleted,
      'lenderEnabled': false, // Always false until Module 2 lender registration.
      'activeMode': activeMode.value,
      'termsAcceptedAt': termsAcceptedAt != null
          ? Timestamp.fromDate(termsAcceptedAt!)
          : FieldValue.serverTimestamp(),
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  UserProfile copyWith({
    String? fullName,
    String? email,
    String? phoneNumber,
    String? city,
    String? profilePhotoUrl,
    bool? profileCompleted,
    bool? lenderEnabled,
    AccountMode? activeMode,
    DateTime? termsAcceptedAt,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return UserProfile(
      uid: uid,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      city: city ?? this.city,
      profilePhotoUrl: profilePhotoUrl ?? this.profilePhotoUrl,
      profileCompleted: profileCompleted ?? this.profileCompleted,
      lenderEnabled: lenderEnabled ?? this.lenderEnabled,
      activeMode: activeMode ?? this.activeMode,
      termsAcceptedAt: termsAcceptedAt ?? this.termsAcceptedAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  static DateTime? _parseTimestamp(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }
}
