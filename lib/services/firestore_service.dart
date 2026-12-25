import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/constants/app_constants.dart';
import '../models/account_mode.dart';
import '../models/lender_profile.dart';
import '../models/style_preferences.dart';
import '../models/user_measurements.dart';
import '../models/user_profile.dart';

/// Cloud Firestore data-access service for user profiles.
class FirestoreService {
  FirestoreService({FirebaseFirestore? db}) : _firestore = db;

  FirebaseFirestore? _firestore;

  FirebaseFirestore get _db => _firestore ??= FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> _userDoc(String uid) {
    return _db.collection(AppConstants.usersCollection).doc(uid);
  }

  DocumentReference<Map<String, dynamic>> _stylePreferencesDoc(String uid) {
    return _userDoc(uid)
        .collection(AppConstants.styleProfileSubcollection)
        .doc(AppConstants.stylePreferencesDoc);
  }

  DocumentReference<Map<String, dynamic>> _measurementsDoc(String uid) {
    return _userDoc(uid)
        .collection(AppConstants.styleProfileSubcollection)
        .doc(AppConstants.measurementsDoc);
  }

  DocumentReference<Map<String, dynamic>> _lenderDoc(String uid) {
    return _db.collection(AppConstants.lendersCollection).doc(uid);
  }

  DocumentReference<Map<String, dynamic>> _lenderPrivateDoc(String uid) {
    return _db.collection(AppConstants.lendersPrivateCollection).doc(uid);
  }

  Future<UserProfile?> getUserProfile(String uid) async {
    final snapshot = await _userDoc(uid).get();
    if (!snapshot.exists) return null;
    return UserProfile.fromFirestore(snapshot);
  }

  Future<void> createUserProfile(
    UserProfile profile, {
    ({String platform, String number})? paymentAccount,
  }) => _userDoc(profile.uid).set({
    ...profile.toCreateMap(),
    if (paymentAccount != null)
      'paymentAccount': {
        'platform': paymentAccount.platform,
        'number': paymentAccount.number,
      },
  });

  Future<Map<String, String>?> getPaymentAccount(String uid) async {
    final value = (await _userDoc(uid).get()).data()?['paymentAccount'];
    return value is Map ? Map<String, String>.from(value) : null;
  }

  Future<void> savePaymentAccount(String uid, String platform, String number) =>
      _userDoc(uid).update({
        'paymentAccount': {'platform': platform, 'number': number},
      });

  /// Updates the user's personal profile fields and marks `profileCompleted = true`.
  Future<void> completeUserProfile({
    required String uid,
    required String fullName,
    required String phoneNumber,
    required String city,
  }) async {
    await _userDoc(uid).set({
      'uid': uid,
      'fullName': fullName.trim(),
      'phoneNumber': phoneNumber,
      'city': city,
      'profileCompleted': true,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Updates the user's selected mode (`customer` or `lender`).
  /// Note: `lenderEnabled` is NEVER set to true here; lender registration in
  /// Module 2 is required before listing publication permissions are granted.
  Future<void> updateAccountMode({
    required String uid,
    required AccountMode mode,
  }) async {
    await _userDoc(uid).set({
      'activeMode': mode.value,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> updatePersonalProfile({
    required String uid,
    required String fullName,
    required String phoneNumber,
    required String city,
    String? profilePhotoUrl,
  }) async {
    await _userDoc(uid).set({
      'fullName': fullName.trim(),
      'phoneNumber': phoneNumber,
      'city': city,
      'profilePhotoUrl': profilePhotoUrl,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  // --- Style Preferences ---

  Future<StylePreferences?> getStylePreferences(String uid) async {
    final snapshot = await _stylePreferencesDoc(uid).get();
    if (!snapshot.exists) return null;
    return StylePreferences.fromFirestore(snapshot);
  }

  Future<void> saveStylePreferences(
    String uid,
    StylePreferences preferences,
  ) async {
    await _stylePreferencesDoc(uid)
        .set(preferences.toFirestoreMap(), SetOptions(merge: true));
  }

  Future<void> deleteStylePreferences(String uid) async {
    await _stylePreferencesDoc(uid).delete();
  }

  // --- Measurements ---

  Future<UserMeasurements?> getMeasurements(String uid) async {
    final snapshot = await _measurementsDoc(uid).get();
    if (!snapshot.exists) return null;
    return UserMeasurements.fromFirestore(snapshot);
  }

  Future<void> saveMeasurements(
    String uid,
    UserMeasurements measurements,
  ) async {
    await _measurementsDoc(uid)
        .set(measurements.toFirestoreMap(), SetOptions(merge: true));
  }

  Future<void> deleteMeasurements(String uid) async {
    await _measurementsDoc(uid).delete();
  }

  // --- Lender Registration & Storefront ---

  Future<LenderProfile?> getLenderProfile(String uid) async {
    final snapshot = await _lenderDoc(uid).get();
    if (!snapshot.exists) return null;
    return LenderProfile.fromFirestore(snapshot);
  }

  Future<LenderPrivateContact?> getLenderPrivateContact(String uid) async {
    final snapshot = await _lenderPrivateDoc(uid).get();
    if (!snapshot.exists) return null;
    return LenderPrivateContact.fromFirestore(snapshot);
  }

  Future<void> registerLender({
    required LenderProfile profile,
    required LenderPrivateContact privateContact,
  }) async {
    final batch = _db.batch();
    batch.set(_lenderDoc(profile.uid), profile.toCreateMap());
    batch.set(_lenderPrivateDoc(profile.uid), privateContact.toFirestoreMap());
    batch.update(_userDoc(profile.uid), {
      'lenderEnabled': true,
      'activeMode': AccountMode.lender.value,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
  }

  Future<void> updateLenderStorefront({
    required LenderProfile profile,
    required LenderPrivateContact privateContact,
  }) async {
    final batch = _db.batch();
    batch.update(_lenderDoc(profile.uid), profile.toUpdateMap());
    batch.set(
      _lenderPrivateDoc(profile.uid),
      privateContact.toFirestoreMap(),
      SetOptions(merge: true),
    );
    await batch.commit();
  }
}
