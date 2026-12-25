import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../core/utils/photo_format.dart';
import '../models/rental_booking.dart';
import '../services/private_evidence_service.dart';

typedef SafetyData = Map<String, dynamic>;

class SafetyRepository {
  FirebaseFirestore get _db => FirebaseFirestore.instance;
  final evidence = PrivateEvidenceService();

  bool get canAccess =>
      FirebaseAuth.instance.currentUser?.emailVerified == true;

  String get uid {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || !user.emailVerified) {
      throw StateError('Verify your email to use Mehru safety features.');
    }
    return user.uid;
  }

  DocumentReference<SafetyData> _block(String owner, String other) => _db
      .collection('users')
      .doc(owner)
      .collection('blocked_accounts')
      .doc(other);

  Stream<bool> watchOwnBlock(String other) =>
      _block(uid, other).snapshots().map((doc) => doc.exists);

  Stream<bool> watchIncomingBlock(String other) =>
      _block(other, uid).snapshots().map((doc) => doc.exists);

  Stream<QuerySnapshot<SafetyData>> blocked() => _db
      .collection('users')
      .doc(uid)
      .collection('blocked_accounts')
      .snapshots();

  Future<void> setBlocked(String other, bool blocked, {String? label}) async {
    final owner = uid;
    if (other == owner || other.isEmpty || other.contains('/')) {
      throw StateError('Choose another Mehru account.');
    }
    final record = _block(owner, other);
    if (blocked) {
      final given = label?.trim();
      final name = given == null || given.isEmpty ? 'Mehru account' : given;
      await record.set({
        'label': name.length > 100 ? name.substring(0, 100) : name,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } else {
      await record.delete();
    }
  }

  Future<void> requireUnblocked(String other) async {
    final owner = uid;
    final records = await Future.wait([
      _block(owner, other).get(const GetOptions(source: Source.server)),
      _block(other, owner).get(const GetOptions(source: Source.server)),
    ]);
    if (records.any((record) => record.exists)) {
      throw StateError(
        'New messages and deals are unavailable between these accounts.',
      );
    }
  }

  Stream<QuerySnapshot<SafetyData>> cases(bool dispute) => _db
      .collection(dispute ? 'disputes' : 'reports')
      .where('reporterId', isEqualTo: uid)
      .snapshots();

  Future<DocumentReference<SafetyData>> submitCase({
    required String category,
    required String description,
    required String kind,
    required String reference,
    String? messageId,
    bool dispute = false,
    String? relatedRecord,
  }) async {
    final ref = _db.collection(dispute ? 'disputes' : 'reports').doc();
    await ref.set({
      'reporterId': uid,
      'category': category,
      'description': description.trim(),
      'targetKind': kind,
      'reference': reference,
      'messageId': ?messageId,
      'relatedRecord': ?relatedRecord,
      'status': 'Submitted',
      'createdAt': FieldValue.serverTimestamp(),
    });
    return ref;
  }

  Future<void> attachCaseEvidence(
    DocumentReference<SafetyData> ref,
    Uint8List bytes,
  ) async {
    final type = photoContentType(bytes);
    final scope = ref.parent.id;
    if (type == null ||
        bytes.length > 8 * 1024 * 1024 ||
        !['reports', 'disputes'].contains(scope)) {
      throw StateError('Choose a supported photograph under 8 MB.');
    }
    final record = (await ref.get(const GetOptions(source: Source.server)))
        .data();
    if (record?['reporterId'] != uid ||
        record?['status'] != 'Submitted' ||
        record?['evidence'] != null) {
      throw StateError(
        'Evidence can be added to an open submission without an attachment.',
      );
    }
    final id = await evidence.uploadScoped(
      scope: scope,
      bookingId: ref.id,
      reference: ref.id,
      bytes: bytes,
      contentType: type,
    );
    await ref.update({'evidence': id});
  }

  Stream<DocumentSnapshot<SafetyData>> bookingReview(String id, bool lender) =>
      _db
          .collection('rental_reviews')
          .doc('${id}_${lender ? 'lender' : 'customer'}')
          .snapshots();

  Stream<QuerySnapshot<SafetyData>> reputation(
    String id, {
    required bool outfit,
  }) => _db
      .collection('rental_reviews')
      .where('role', isEqualTo: 'customer')
      .where(outfit ? 'outfitId' : 'subjectId', isEqualTo: id)
      .snapshots();

  Stream<QuerySnapshot<SafetyData>> customerReputation() => _db
      .collection('rental_reviews')
      .where('subjectId', isEqualTo: uid)
      .where('role', isEqualTo: 'lender')
      .snapshots();

  Future<void> review(
    RentalBooking b,
    Map<String, int> ratings,
    String feedback,
  ) async {
    final author = uid;
    final lender = b.lenderId == author;
    if (b.status != RentalStatus.completed ||
        (!lender && b.customerId != author) ||
        b.customerId == b.lenderId) {
      throw StateError(
        'Reviews require a completed rental you participated in.',
      );
    }
    final role = lender ? 'lender' : 'customer';
    await _db.collection('rental_reviews').doc('${b.id}_$role').set({
      'bookingId': b.id,
      'role': role,
      'subjectId': lender ? b.customerId : b.lenderId,
      'outfitId': b.outfitId,
      if (lender) 'authorId': author,
      'ratings': ratings,
      'feedback': feedback.trim(),
      'submittedAt': FieldValue.serverTimestamp(),
    });
  }

  Stream<QuerySnapshot<SafetyData>> demand() => _db
      .collection('marketplace_demand')
      .where('expiresAt', isGreaterThan: Timestamp.now())
      .limit(40)
      .snapshots();

  Stream<QuerySnapshot<SafetyData>> ownDemand() =>
      _db.collection('users').doc(uid).collection('shared_demand').snapshots();

  Future<void> shareDemand({
    required String city,
    required String occasion,
    required String category,
    required String color,
    required int budget,
    required DateTime event,
  }) async {
    final id = _db.collection('marketplace_demand').doc().id;
    final batch = _db.batch();
    batch.set(_db.collection('marketplace_demand').doc(id), {
      'city': city,
      'occasion': occasion,
      'category': category,
      'color': color,
      'budget': budget,
      'eventDay': RentalDate.fromDate(event),
      'expiresAt': Timestamp.fromDate(
        RentalDate.atTime(RentalDate.fromDate(event) + 1, 0),
      ),
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.set(
      _db.collection('users').doc(uid).collection('shared_demand').doc(id),
      {'label': '$color $category · $occasion · $city'},
    );
    batch.set(_db.collection('demand_owners').doc(id), {'uid': uid});
    await batch.commit();
  }

  Future<void> withdrawDemand(String id) async {
    final batch = _db.batch();
    batch.delete(_db.collection('marketplace_demand').doc(id));
    batch.delete(
      _db.collection('users').doc(uid).collection('shared_demand').doc(id),
    );
    batch.delete(_db.collection('demand_owners').doc(id));
    await batch.commit();
  }
}
