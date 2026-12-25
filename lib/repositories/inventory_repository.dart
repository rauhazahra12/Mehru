import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../core/constants/app_constants.dart';
import '../models/outfit.dart';
import '../models/rental_booking.dart';

class InventoryRepository {
  FirebaseFirestore get _db => FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _outfits =>
      _db.collection(AppConstants.outfitsCollection);

  String newId() => _outfits.doc().id;

  Stream<List<Outfit>> watch(String uid) => _outfits
      .where('lenderId', isEqualTo: uid)
      .snapshots()
      .map((snapshot) => snapshot.docs.map(Outfit.fromFirestore).toList());

  Future<void> save(
    Outfit outfit, {
    required Outfit? previous,
    bool commissionAccepted = false,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user?.emailVerified != true || user?.uid != outfit.lenderId) {
      throw StateError('Verify your email before managing listings.');
    }
    if (outfit.isPublished) {
      validatePublication(outfit);
      if (!commissionAccepted) {
        throw StateError(
          'Acknowledge the commission policy before publishing.',
        );
      }
    }
    final data = outfit.toFirestoreMap(isCreate: previous == null);
    if (outfit.isPublished) {
      data['commissionAcceptedAt'] = FieldValue.serverTimestamp();
      data['commissionPolicyVersion'] = 'central';
    }
    final ref = _outfits.doc(outfit.id);
    if (previous == null) {
      await ref.set(data);
      return;
    }
    await _db.runTransaction((tx) async {
      final snapshot = await tx.get(ref);
      if (!snapshot.exists) throw StateError('This listing is unavailable.');
      final old = Outfit.fromFirestore(snapshot);
      if (old.lenderId != user!.uid ||
          old.status == OutfitStatus.suspended ||
          old.status == OutfitStatus.archived) {
        throw StateError('This listing cannot be edited.');
      }
      if (old.updatedAt != previous.updatedAt) {
        throw StateError('This listing changed. Reopen it and try again.');
      }
      tx.update(ref, data..remove('createdAt'));
    });
  }

  Future<void> changeStatus(Outfit outfit, OutfitStatus status) async {
    final ref = _outfits.doc(outfit.id);
    await _db.runTransaction((tx) async {
      final snapshot = await tx.get(ref);
      if (!snapshot.exists) throw StateError('This listing is unavailable.');
      final latest = Outfit.fromFirestore(snapshot);
      if (!transitions(latest.status).contains(status)) {
        throw StateError('This listing status has changed.');
      }
      if (status == OutfitStatus.published) {
        throw StateError(
          'Open the editor to acknowledge commission and publish.',
        );
      }
      final update = <String, dynamic>{
        'status': status.value,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      tx.update(ref, update);
    });
  }

  static List<OutfitStatus> transitions(OutfitStatus status) =>
      switch (status) {
        OutfitStatus.draft ||
        OutfitStatus.hidden => [OutfitStatus.published, OutfitStatus.archived],
        OutfitStatus.published => [OutfitStatus.hidden, OutfitStatus.archived],
        _ => [],
      };

  static void validatePublication(Outfit outfit) {
    if (outfit.title.isEmpty ||
        outfit.description.isEmpty ||
        !AppConstants.browseCategories.contains(outfit.category) ||
        outfit.standardSize.isEmpty ||
        outfit.rentalPricePkr <= 0 ||
        (outfit.rentalDurationDays ?? 0) < 1 ||
        (outfit.rentalDurationDays ?? 0) + (outfit.cleaningBufferDays ?? 0) >
            RentalDate.maxReservedDays) {
      throw StateError(
        'Complete the title, description, category, size, price and duration.',
      );
    }
    final cover = outfit.primaryImageUrl;
    if (cover == null ||
        !outfit.imageUrls.contains(cover) ||
        outfit.imageUrls.length > 6 ||
        outfit.imageUrls.any((url) => Uri.tryParse(url)?.scheme != 'https')) {
      throw StateError(
        'Upload outfit photographs and choose a cover before publishing.',
      );
    }
  }
}
