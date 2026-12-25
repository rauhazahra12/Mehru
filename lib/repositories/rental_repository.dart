import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../core/constants/app_constants.dart';
import '../models/lender_profile.dart';
import '../models/outfit.dart';
import '../models/rental_booking.dart';

import 'activity_repository.dart';
import 'safety_repository.dart';

class RentalRepository {
  final _activity = ActivityRepository();
  FirebaseFirestore get _db => FirebaseFirestore.instance;
  User? get _user => FirebaseAuth.instance.currentUser;
  CollectionReference<Map<String, dynamic>> get _bookings =>
      _db.collection('bookings');
  CollectionReference<Map<String, dynamic>> get _locks =>
      _db.collection('rental_locks');
  DocumentReference<Map<String, dynamic>> _outfit(String id) =>
      _db.collection(AppConstants.outfitsCollection).doc(id);
  DocumentReference<Map<String, dynamic>> _lender(String id) =>
      _db.collection(AppConstants.lendersCollection).doc(id);
  DocumentReference<Map<String, dynamic>> _lock(String outfitId, int day) =>
      _locks.doc('${outfitId}_$day');

  Stream<List<RentalBooking>> watchBookings(
    String uid, {
    required bool lender,
  }) => _bookings
      .where(lender ? 'lenderId' : 'customerId', isEqualTo: uid)
      .snapshots()
      .map(
        (snapshot) => snapshot.docs.map(RentalBooking.fromDoc).toList()
          ..sort(
            (a, b) => (b.createdAt?.millisecondsSinceEpoch ?? 0).compareTo(
              a.createdAt?.millisecondsSinceEpoch ?? 0,
            ),
          ),
      );

  Stream<RentalBooking?> watchBooking(String id) => _bookings
      .doc(id)
      .snapshots()
      .map(
        (snapshot) => snapshot.exists ? RentalBooking.fromDoc(snapshot) : null,
      );

  Stream<Map<String, dynamic>?> watchCollectionPoint(String id) => _bookings
      .doc(id)
      .collection('handover')
      .doc('collection')
      .snapshots()
      .map((snapshot) => snapshot.data());

  Future<LenderProfile> lenderProfile(String uid) async {
    final snapshot = await _lender(uid).get();
    if (!snapshot.exists) throw StateError('This storefront is unavailable.');
    return LenderProfile.fromFirestore(snapshot);
  }

  Stream<Map<int, RentalDayKind>> watchAvailability(String outfitId) => _locks
      .where('outfitId', isEqualTo: outfitId)
      .where('day', isGreaterThanOrEqualTo: RentalDate.today)
      .snapshots()
      .map(
        (snapshot) => {
          for (final doc in snapshot.docs)
            doc.data()['day'] as int: RentalDayKind.values.byName(
              doc.data()['kind'] as String,
            ),
        },
      );

  String _verifiedUid() {
    final user = _user;
    if (user == null || !user.emailVerified) {
      throw StateError('Verify your email to manage rentals.');
    }
    return user.uid;
  }

  Future<String> request(
    RentalQuote displayed, {
    required String note,
    required bool accepted,
    String? conversationId,
    String? revisionOf,
  }) async {
    final uid = _verifiedUid();
    if (!accepted) throw StateError('Accept the rental agreement to continue.');
    if (displayed.outfit.lenderId == uid) {
      throw StateError('You cannot rent your own outfit.');
    }
    await SafetyRepository().requireUnblocked(displayed.outfit.lenderId);
    displayed.validate();
    final ref = _bookings.doc();
    final dealKey = _db
        .collection('deal_keys')
        .doc('${uid}_${displayed.outfit.id}');
    return _db.runTransaction((tx) async {
      final existing = (await tx.get(dealKey)).data()?['bookingId'] as String?;
      if (existing != null) {
        final current = RentalBooking.fromDoc(
          await tx.get(_bookings.doc(existing)),
        );
        if ([
          RentalStatus.requested,
          RentalStatus.awaitingPayment,
        ].contains(current.status)) {
          if (conversationId != null &&
              current.data['conversationId'] == null) {
            tx.update(_bookings.doc(existing), {
              'conversationId': conversationId,
            });
          }
          return existing;
        }
      }
      if (revisionOf != null) {
        final previous = RentalBooking.fromDoc(
          await tx.get(_bookings.doc(revisionOf)),
        );
        if (previous.customerId != uid ||
            previous.outfitId != displayed.outfit.id ||
            previous.status != RentalStatus.changesRequested ||
            existing != revisionOf) {
          throw StateError('This deal revision is no longer available.');
        }
      }
      final outfitDoc = await tx.get(_outfit(displayed.outfit.id));
      final lenderDoc = await tx.get(_lender(displayed.lender.uid));
      final customer = await tx.get(
        _db.collection(AppConstants.usersCollection).doc(uid),
      );
      if (!outfitDoc.exists ||
          !lenderDoc.exists ||
          customer.data()?['profileCompleted'] != true) {
        throw StateError(
          'Complete your customer profile and reopen this listing.',
        );
      }
      final quote = RentalQuote(
        Outfit.fromFirestore(outfitDoc),
        LenderProfile.fromFirestore(lenderDoc),
        displayed.period,
      );
      quote.validate();
      if (quote.outfit.lenderId != displayed.lender.uid ||
          quote.outfit.updatedAt != displayed.outfit.updatedAt ||
          quote.lender.updatedAt != displayed.lender.updatedAt ||
          quote.rentalAmount != displayed.rentalAmount ||
          quote.securityDeposit != displayed.securityDeposit) {
        throw StateError(
          'The listing or terms changed. Reopen this outfit and review the updated terms.',
        );
      }
      for (final day in quote.period.reservedDays(quote.buffer)) {
        if ((await tx.get(_lock(quote.outfit.id, day))).exists) {
          throw StateError(
            'One or more dates are no longer available. Choose another period.',
          );
        }
      }
      tx.set(ref, {
        'customerId': uid,
        'paymentPlan': 'central',
        'conversationId': ?conversationId,
        'revisionOf': ?revisionOf,
        'lenderId': quote.lender.uid,
        'outfitId': quote.outfit.id,
        'customerName': customer.data()!['fullName'],
        'lenderName': quote.lender.storefrontName,
        'outfitSnapshot': quote.outfitSnapshot,
        'styleSnapshot': {
          'city': quote.outfit.city,
          'occasions': quote.outfit.occasions,
          'colors': quote.outfit.colors,
          'styles': quote.outfit.styleTags,
        },
        'period': quote.period.toMap(),
        'reservedEnd': quote.period.end + quote.buffer,
        'cleaningBufferDays': quote.buffer,
        'preparationBufferDays': 0,
        'baseRentalAmount': quote.outfit.rentalPricePkr,
        'includedDays': quote.includedDays,
        'additionalDailyRate': quote.outfit.additionalDailyRatePkr ?? 0,
        'rentalAmount': quote.rentalAmount,
        'securityDeposit': quote.securityDeposit,
        'commissionAmount': quote.commissionAmount,
        'totalAmount': quote.totalAmount,
        'dailyLateFeePkr': quote.outfit.dailyLateFeePkr ?? 0,
        'status': RentalStatus.requested.name,
        'paymentStatus': 'unpaid',
        'depositStatus': 'uncollected',
        'settlementStatus': 'pending',
        'agreement': quote.policies,
        'agreementAcceptedAt': FieldValue.serverTimestamp(),
        'note': note.trim(),
        'expiresAt': Timestamp.fromDate(
          RentalDate.atTime(quote.period.start, quote.period.collectionMinute),
        ),
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
        'statusTimes': {
          RentalStatus.requested.name: FieldValue.serverTimestamp(),
        },
      });
      tx.set(dealKey, {
        'bookingId': ref.id,
        'customerId': uid,
        'outfitId': quote.outfit.id,
      });
      _activity.add(
        tx,
        recipient: quote.lender.uid,
        source: 'booking',
        record: ref.id,
        event: 'requested',
      );
      return ref.id;
    });
  }

  Future<void> accept(String id) async {
    final uid = _verifiedUid();
    final ref = _bookings.doc(id);
    await _db.runTransaction((tx) async {
      final booking = RentalBooking.fromDoc(await tx.get(ref));
      if (booking.lenderId != uid ||
          booking.status != RentalStatus.requested ||
          booking.canExpire) {
        throw StateError('This request can no longer be accepted.');
      }
      final outfit = await tx.get(_outfit(booking.outfitId));
      if (!outfit.exists || !Outfit.fromFirestore(outfit).isPublished) {
        throw StateError('Publish this outfit before accepting new rentals.');
      }
      booking.period.validate(buffer: booking.buffer);
      final privateContact = await tx.get(
        _db.collection(AppConstants.lendersPrivateCollection).doc(uid),
      );
      final wallets = await tx.get(
        _db.collection('lender_payment_settings').doc(uid),
      );
      if (booking.isCentralPayment && wallets.data()?['easypaisa'] is! Map) {
        throw StateError(
          'Save your Easypaisa payout details in Studio before confirming this deal.',
        );
      }
      final dates = booking.period.reservedDays(booking.buffer).toList();
      for (final day in dates) {
        if ((await tx.get(_lock(booking.outfitId, day))).exists) {
          throw StateError(
            'These dates overlap a reservation, cleaning buffer or blocked day.',
          );
        }
      }
      final collection = RentalDate.atTime(
        booking.period.start,
        booking.period.collectionMinute,
      );
      final paymentDeadline = DateTime.now().add(const Duration(hours: 24));
      final expires = collection.isBefore(paymentDeadline)
          ? collection
          : paymentDeadline;
      for (final day in dates) {
        tx.set(_lock(booking.outfitId, day), {
          'outfitId': booking.outfitId,
          'lenderId': uid,
          'day': day,
          'kind':
              (day > booking.period.end
                      ? RentalDayKind.cleaning
                      : RentalDayKind.rental)
                  .name,
          'bookingId': id,
        });
      }
      if (privateContact.exists) {
        final contact = privateContact.data()!;
        tx.set(ref.collection('handover').doc('collection'), {
          'address': contact['collectionAddress'],
          'instructions': contact['collectionInstructions'],
        });
      }
      tx.set(ref.collection('private_checkout').doc('wallets'), {
        if (booking.isCentralPayment) ...{
          'easypaisa': wallets.data()!['easypaisa'],
          'savedAt': FieldValue.serverTimestamp(),
        } else
          ...?wallets.data(),
        'email': _user!.email,
      });
      tx.update(ref, {
        ..._transition(RentalStatus.awaitingPayment),
        'expiresAt': Timestamp.fromDate(expires),
      });
      _activity.add(
        tx,
        recipient: booking.customerId,
        source: 'booking',
        record: id,
        event: 'awaitingPayment',
      );
    });
  }

  Future<void> requestChanges(
    String id,
    String reason, {
    RentalPeriod? proposedPeriod,
  }) async {
    final uid = _verifiedUid();
    final ref = _bookings.doc(id);
    if (reason.trim().isEmpty || reason.trim().length > 500) {
      throw StateError('Explain the changes in up to 500 characters.');
    }
    await _db.runTransaction((tx) async {
      final booking = RentalBooking.fromDoc(await tx.get(ref));
      if (!booking.usesDeal ||
          booking.lenderId != uid ||
          booking.status != RentalStatus.requested ||
          booking.canExpire) {
        throw StateError('This deal can no longer be revised.');
      }
      proposedPeriod?.validate(buffer: booking.buffer);
      tx.update(ref, {
        ..._transition(RentalStatus.changesRequested),
        'changeRequest': reason.trim(),
        if (proposedPeriod != null) 'proposedPeriod': proposedPeriod.toMap(),
      });
      _activity.add(
        tx,
        recipient: booking.customerId,
        source: 'booking',
        record: id,
        event: 'changesRequested',
      );
    });
  }

  Stream<List<RentalBooking>> watchConversationDeals(
    String conversation,
    String uid, {
    required bool customer,
  }) => _bookings
      .where('conversationId', isEqualTo: conversation)
      .where(customer ? 'customerId' : 'lenderId', isEqualTo: uid)
      .snapshots()
      .map(
        (snapshot) => snapshot.docs.map(RentalBooking.fromDoc).toList()
          ..sort(
            (a, b) => (b.createdAt?.millisecondsSinceEpoch ?? 0).compareTo(
              a.createdAt?.millisecondsSinceEpoch ?? 0,
            ),
          ),
      );

  Future<void> close(
    String id,
    RentalStatus target, {
    String reason = '',
  }) async {
    final uid = _verifiedUid();
    final ref = _bookings.doc(id);
    await _db.runTransaction((tx) async {
      final booking = RentalBooking.fromDoc(await tx.get(ref));
      final requested = booking.status == RentalStatus.requested;
      final changes = booking.status == RentalStatus.changesRequested;
      final awaiting = booking.status == RentalStatus.awaitingPayment;
      final confirmed =
          booking.status == RentalStatus.confirmed &&
          booking.data['collectionCustomer'] == null &&
          booking.data['collectionLender'] == null;
      final eligible = uid == booking.lenderId || uid == booking.customerId;
      final allowed = switch (target) {
        RentalStatus.rejected => requested && uid == booking.lenderId,
        RentalStatus.cancelled => requested || changes || awaiting || confirmed,
        RentalStatus.expired => booking.canExpire,
        _ => false,
      };
      if (!eligible || !allowed) {
        throw StateError('This rental can no longer be changed.');
      }
      final locks = <DocumentReference<Map<String, dynamic>>>[];
      if (awaiting || confirmed) {
        for (final day in booking.period.reservedDays(booking.buffer)) {
          final lock = _lock(booking.outfitId, day);
          if ((await tx.get(lock)).data()?['bookingId'] == id) locks.add(lock);
        }
      }
      final payments = <DocumentReference<Map<String, dynamic>>>[];
      if ((awaiting || confirmed) && target != RentalStatus.rejected) {
        for (final component
            in booking.isCentralPayment
                ? ['central']
                : ['commission', 'lender']) {
          final payment = _db
              .collection('rental_payments')
              .doc('${id}_$component');
          if ((await tx.get(payment)).exists) payments.add(payment);
        }
      }
      for (final lock in locks) {
        tx.delete(lock);
      }
      for (final payment in payments) {
        tx.update(payment, {'refundReviewAt': FieldValue.serverTimestamp()});
      }
      tx.update(ref, {
        ..._transition(target),
        if (target == RentalStatus.rejected) 'rejectionReason': reason.trim(),
        if (target == RentalStatus.cancelled || target == RentalStatus.expired)
          'settlementStatus': 'refundReview',
      });
      _activity.add(
        tx,
        recipient: uid == booking.customerId
            ? booking.lenderId
            : booking.customerId,
        source: 'booking',
        record: id,
        event: target.name,
      );
    });
  }

  Future<void> setManualBlock(
    Outfit outfit,
    int day, {
    required bool block,
  }) async {
    final uid = _verifiedUid();
    if (outfit.lenderId != uid ||
        day < RentalDate.today ||
        day > RentalDate.today + RentalDate.horizon) {
      throw StateError('Choose a future date on your own outfit calendar.');
    }
    final ref = _lock(outfit.id, day);
    await _db.runTransaction((tx) async {
      final lock = await tx.get(ref);
      if (block) {
        if (lock.exists) {
          throw StateError('This day already has a reservation or block.');
        }
        tx.set(ref, {
          'outfitId': outfit.id,
          'lenderId': uid,
          'day': day,
          'kind': RentalDayKind.manual.name,
          'bookingId': null,
        });
      } else {
        if (lock.data()?['lenderId'] != uid ||
            lock.data()?['kind'] != RentalDayKind.manual.name) {
          throw StateError('Only manual blocks can be removed here.');
        }
        tx.delete(ref);
      }
    });
  }

  Future<void> reportIssue(String id, {String? dispute}) async {
    final uid = _verifiedUid();
    final ref = _bookings.doc(id);
    await _db.runTransaction((tx) async {
      final booking = RentalBooking.fromDoc(await tx.get(ref));
      final reason = dispute?.trim();
      if (reason != null) {
        if (reason.isEmpty ||
            reason.length > 500 ||
            booking.status != RentalStatus.returned ||
            (uid != booking.customerId && uid != booking.lenderId)) {
          throw StateError(
            'A return dispute requires a reason and a recorded return.',
          );
        }
        tx.update(ref, {
          ..._transition(RentalStatus.disputed),
          'disputeReason': reason,
          'disputeOpenedBy': uid,
        });
        _activity.add(
          tx,
          recipient: uid == booking.customerId
              ? booking.lenderId
              : booking.customerId,
          source: 'booking',
          record: id,
          event: 'disputed',
        );
      } else {
        if (uid != booking.lenderId ||
            booking.status != RentalStatus.collected ||
            !booking.isOverdue ||
            booking.data['actualReturnAt'] != null) {
          throw StateError('This rental cannot be marked overdue.');
        }
        tx.update(ref, _transition(RentalStatus.overdue));
        _activity.add(
          tx,
          recipient: booking.customerId,
          source: 'booking',
          record: id,
          event: 'overdue',
        );
      }
    });
  }

  Future<void> handover(
    String id, {
    required bool returning,
    required Map<String, dynamic> checklist,
  }) async {
    final uid = _verifiedUid();
    final ref = _bookings.doc(id);
    await _db.runTransaction((tx) async {
      final booking = RentalBooking.fromDoc(await tx.get(ref));
      final lender = booking.lenderId == uid;
      if (!returning && booking.data['depositStatus'] != 'held') {
        throw StateError(
          'The lender must confirm cash receipt before collection.',
        );
      }
      final validStatus =
          booking.data['paymentStatus'] == 'paid' &&
          (returning
              ? [
                  RentalStatus.collected,
                  RentalStatus.overdue,
                ].contains(booking.status)
              : booking.status == RentalStatus.confirmed);
      final key = booking.confirmationKey(returning: returning, lender: lender);
      final otherKey = booking.confirmationKey(
        returning: returning,
        lender: !lender,
      );
      if ((!lender && booking.customerId != uid) ||
          !validStatus ||
          booking.data[key] != null) {
        throw StateError('This handover cannot be confirmed at this stage.');
      }
      final now = FieldValue.serverTimestamp();
      final bothConfirmed = booking.data[otherKey] != null;
      if (bothConfirmed && !returning && booking.isCentralPayment) {
        tx.update(_db.collection('rental_payments').doc('${id}_central'), {
          'payoutEligibleAt': now,
        });
      }
      tx.update(ref, {
        key: {...checklist, 'confirmedAt': now},
        'updatedAt': now,
        if (returning && booking.data['actualReturnAt'] == null)
          'actualReturnAt': now,
        if (bothConfirmed) ...{
          ..._transition(
            returning ? RentalStatus.returned : RentalStatus.collected,
          ),
          (returning ? 'returnedAt' : 'collectedAt'): now,
        },
      });
      _activity.add(
        tx,
        recipient: lender ? booking.customerId : booking.lenderId,
        source: 'booking',
        record: id,
        event: bothConfirmed ? (returning ? 'returned' : 'collected') : key,
      );
    });
  }

  Map<String, dynamic> _transition(RentalStatus status) => {
    'status': status.name,
    'updatedAt': FieldValue.serverTimestamp(),
    'statusTimes.${status.name}': FieldValue.serverTimestamp(),
  };
}
