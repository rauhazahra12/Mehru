import '../models/account_mode.dart';
import '../models/lender_profile.dart';
import '../models/style_preferences.dart';
import '../models/user_measurements.dart';
import '../models/user_profile.dart';
import '../services/firestore_service.dart';

class UserRepository {
  UserRepository({FirestoreService? firestoreService})
    : _firestoreService = firestoreService ?? FirestoreService();

  final FirestoreService _firestoreService;

  Future<UserProfile?> fetchProfile(String uid) {
    return _firestoreService.getUserProfile(uid);
  }

  Future<Map<String, String>?> fetchPaymentAccount(String uid) =>
      _firestoreService.getPaymentAccount(uid);

  Future<void> savePaymentAccount(String uid, String platform, String number) =>
      _firestoreService.savePaymentAccount(uid, platform, number);

  Future<void> createInitialProfile({
    required String uid,
    required String fullName,
    required String email,
    required DateTime termsAcceptedAt,
    ({String platform, String number})? paymentAccount,
  }) {
    final profile = UserProfile(
      uid: uid,
      fullName: fullName.trim(),
      email: email.trim(),
      profileCompleted: false,
      lenderEnabled: false,
      activeMode: AccountMode.customer,
      termsAcceptedAt: termsAcceptedAt,
    );
    return _firestoreService.createUserProfile(
      profile,
      paymentAccount: paymentAccount,
    );
  }

  Future<void> completeProfile({
    required String uid,
    required String fullName,
    required String phoneNumber,
    required String city,
  }) {
    return _firestoreService.completeUserProfile(
      uid: uid,
      fullName: fullName,
      phoneNumber: phoneNumber,
      city: city,
    );
  }

  Future<void> setAccountMode({
    required String uid,
    required AccountMode mode,
  }) {
    return _firestoreService.updateAccountMode(uid: uid, mode: mode);
  }

  Future<void> updatePersonalProfile({
    required String uid,
    required String fullName,
    required String phoneNumber,
    required String city,
    String? profilePhotoUrl,
  }) {
    return _firestoreService.updatePersonalProfile(
      uid: uid,
      fullName: fullName,
      phoneNumber: phoneNumber,
      city: city,
      profilePhotoUrl: profilePhotoUrl,
    );
  }

  Future<StylePreferences?> fetchStylePreferences(String uid) {
    return _firestoreService.getStylePreferences(uid);
  }

  Future<void> saveStylePreferences(String uid, StylePreferences preferences) {
    return _firestoreService.saveStylePreferences(uid, preferences);
  }

  Future<void> resetStylePreferences(String uid) {
    return _firestoreService.deleteStylePreferences(uid);
  }

  Future<UserMeasurements?> fetchMeasurements(String uid) {
    return _firestoreService.getMeasurements(uid);
  }

  Future<void> saveMeasurements(String uid, UserMeasurements measurements) {
    return _firestoreService.saveMeasurements(uid, measurements);
  }

  Future<void> deleteMeasurements(String uid) {
    return _firestoreService.deleteMeasurements(uid);
  }

  Future<LenderProfile?> fetchLenderProfile(String uid) {
    return _firestoreService.getLenderProfile(uid);
  }

  Future<LenderPrivateContact?> fetchLenderPrivateContact(String uid) {
    return _firestoreService.getLenderPrivateContact(uid);
  }

  Future<void> registerLender({
    required LenderProfile profile,
    required LenderPrivateContact privateContact,
  }) {
    return _firestoreService.registerLender(
      profile: profile,
      privateContact: privateContact,
    );
  }

  Future<void> updateLenderStorefront({
    required LenderProfile profile,
    required LenderPrivateContact privateContact,
  }) {
    return _firestoreService.updateLenderStorefront(
      profile: profile,
      privateContact: privateContact,
    );
  }
}
