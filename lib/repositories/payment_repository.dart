import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../core/utils/validators.dart';
import '../core/utils/photo_format.dart';
import '../models/rental_booking.dart';
import '../models/rental_payment.dart';
import '../services/firestore_photo_service.dart';
import '../services/private_evidence_service.dart';

import 'activity_repository.dart';

class PaymentRepository {
  final _activity = ActivityRepository();
  FirebaseFirestore get _db => FirebaseFirestore.instance;
  User get _user {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || !user.emailVerified) {
      throw StateError('Verify your email to manage payments.');
    }
    return user;
  }

  final evidence = PrivateEvidenceService();
  CollectionReference<Map<String, dynamic>> get _payments =>
      _db.collection('rental_payments');
  DocumentReference<Map<String, dynamic>> _booking(String id) =>
      _db.collection('bookings').doc(id);
  DocumentReference<Map<String, dynamic>> _payment(
    String id,
    PaymentComponent part,
  ) => _payments.doc('${id}_${part.name}');
  DocumentReference<Map<String, dynamic>> _settings(String uid) =>
      _db.collection('lender_payment_settings').doc(uid);
  DocumentReference<Map<String, dynamic>> _checkout(String id) =>
      _booking(id).collection('private_checkout').doc('wallets');
  DocumentReference<Map<String, dynamic>> _readiness(String id) =>
      _db.collection('checkout_readiness').doc(id);
  DocumentReference<Map<String, dynamic>> get _platform =>
      _db.collection('mehru_payment_config').doc('checkout');

  Stream<Map<String, dynamic>?> watchPlatform() =>
      _platform.snapshots().map((doc) => doc.data());
  Stream<Map<String, dynamic>?> watchWallets(String id) =>
      _checkout(id).snapshots().map((doc) => doc.data());
  Stream<Map<String, dynamic>?> watchPayment(
    String id,
    PaymentComponent part,
  ) => _payment(id, part).snapshots().map((doc) => doc.data());
  Stream<QuerySnapshot<Map<String, dynamic>>> watchVerificationQueue() =>
      _payments
          .where('component', whereIn: ['commission', 'central'])
          .where('recipientId', isEqualTo: _user.uid)
          .snapshots();

  Future<void> refreshCheckoutWallets(RentalBooking booking) async {
    final user = _user;
    if (booking.lenderId != user.uid) {
      throw StateError('Only the booking lender can share payment settings.');
    }
    final settings = await _settings(user.uid).get();
    await _checkout(booking.id).set({...?settings.data(), 'email': user.email});
  }

  Future<Map<String, dynamic>?> settings() async =>
      (await _settings(_user.uid).get()).data();

  Future<void> saveSettings(
    Map<PaymentMethod, (String, String)> wallets,
  ) async {
    final user = _user;
    final email = user.email;
    if (email == null) {
      throw StateError('Register an email to save payment settings.');
    }
    final previous = (await _settings(user.uid).get()).data();
    final data = <String, dynamic>{
      'email': email,
      if (previous?['jazzcash'] is Map) 'jazzcash': previous!['jazzcash'],
    };
    for (final entry in wallets.entries) {
      final (name, phone) = entry.value;
      if (name.isEmpty && phone.isEmpty) continue;
      if (Validators.validateFullName(name) != null ||
          Validators.validatePakistaniPhone(phone) != null) {
        throw StateError(
          'Enter a valid account holder name and Pakistani mobile number.',
        );
      }
      data[entry.key.name] = {
        'name': name.trim(),
        'number': Validators.normalizePakistaniPhone(phone),
      };
    }
    await _settings(user.uid).set(data);
  }

  Future<String?> submit({
    required RentalBooking booking,
    required PaymentComponent part,
    required PaymentMethod method,
    required Uint8List image,
    required String senderPlatform,
    required String senderNumber,
  }) async {
    final uid = _user.uid;
    if (Validators.validatePaymentPlatform(senderPlatform) != null ||
        Validators.validatePakistaniPhone(senderNumber) != null) {
      throw StateError('Enter the platform and mobile number used to pay.');
    }
    final number = Validators.normalizePakistaniPhone(senderNumber);
    if (booking.customerId != uid ||
        booking.status != RentalStatus.awaitingPayment ||
        booking.canExpire) {
      throw StateError('The reservation is no longer open for payment.');
    }
    final central = part == PaymentComponent.central;
    if (!booking.isCentralPayment ||
        !central ||
        ![PaymentMethod.easypaisa, PaymentMethod.jazzcash].contains(method)) {
      throw StateError('Choose Easypaisa or JazzCash in Mehru checkout.');
    }
    final destination = await _platform.get();
    final info = destination.data() ?? const <String, dynamic>{};
    final recipient = info['verifierUid'] as String?;
    if (recipient == null || recipient == uid || info[method.name] is! Map) {
      throw StateError('This payment method is unavailable for this booking.');
    }
    final ref = _payment(booking.id, part);
    final existing = (await ref.get()).data();
    final attempt = (existing?['attempt'] as int? ?? 0) + 1;
    final status = PaymentStatus.of(existing);
    if (status != PaymentStatus.awaitingPayment &&
        status != PaymentStatus.rejected) {
      throw StateError('This payment already has a submission.');
    }
    final proof = ref.collection('proofs').doc();
    await _db.runTransaction((tx) async {
      final current = (await tx.get(ref)).data();
      if ((current?['attempt'] as int? ?? 0) != attempt - 1 ||
          ![
            PaymentStatus.awaitingPayment,
            PaymentStatus.rejected,
          ].contains(PaymentStatus.of(current))) {
        throw StateError('This payment changed. Reopen checkout to try again.');
      }
      final now = FieldValue.serverTimestamp();
      tx.set(ref, {
        'bookingId': booking.id,
        'component': part.name,
        'customerId': uid,
        'lenderId': booking.lenderId,
        'recipientId': recipient,
        'amount': switch (part) {
          PaymentComponent.central => booking.total,
          PaymentComponent.commission => booking.commission,
          PaymentComponent.lender => booking.lenderPayment,
        },
        if (central) ...{
          'lenderName': booking.lenderName,
          'rentalAmount': booking.rentalAmount,
          'deposit': booking.deposit,
          'commission': booking.commission,
          'lenderEarnings': booking.lenderEarnings,
          'reservationEndsAt': Timestamp.fromDate(booking.expiresAt!),
        },
        'method': method.name,
        'status': PaymentStatus.awaitingVerification.name,
        'attempt': attempt,
        'submittedAt': now,
        'proofId': proof.id,
      });
      tx.set(proof, {
        'customerId': uid,
        'recipientId': recipient,
        'senderAccount': {'platform': senderPlatform.trim(), 'number': number},
        'evidenceId': 'firestore_${proof.id}',
        'confirmedAt': now,
      });
      FirestorePhotoService.writeParts(proof, image, tx.set);
      _activity.add(
        tx,
        recipient: recipient,
        source: 'payment',
        record: ref.id,
        event: 'submitted$attempt',
      );
    });
    return info['email'] as String?;
  }

  Future<Uint8List> readProofImage(
    String bookingId,
    PaymentComponent part,
    String proofId,
    String evidenceId,
  ) {
    if (evidenceId != 'firestore_$proofId') {
      return evidence.readScoped(
        'payment-${part.name}',
        bookingId,
        proofId,
        evidenceId,
      );
    }
    return FirestorePhotoService.read(
      _payment(bookingId, part).collection('proofs').doc(proofId),
    );
  }

  Future<Map<String, dynamic>> proof(
    String bookingId,
    PaymentComponent part,
    String id,
  ) async {
    final result = await _payment(
      bookingId,
      part,
    ).collection('proofs').doc(id).get();
    if (!result.exists) throw StateError('Payment proof is unavailable.');
    return result.data()!;
  }

  Future<void> verify(
    String bookingId,
    PaymentComponent part, {
    String? rejection,
  }) async {
    final uid = _user.uid;
    final reason = rejection?.trim();
    if (reason != null && (reason.isEmpty || reason.length > 500)) {
      throw StateError('Enter a reason for rejection.');
    }
    final ref = _payment(bookingId, part);
    Future<void> review({
      required bool confirmReservation,
    }) => _db.runTransaction((tx) async {
      final payment = (await tx.get(ref)).data();
      if (payment == null ||
          payment['recipientId'] != uid ||
          payment['customerId'] == uid ||
          PaymentStatus.of(payment) != PaymentStatus.awaitingVerification) {
        throw StateError(
          'This payment is no longer awaiting your verification.',
        );
      }
      if (confirmReservation &&
          reason == null &&
          payment['refundReviewAt'] == null) {
        await _prepareConfirmation(tx, bookingId, part, payment);
      }
      tx.update(ref, {
        'status': reason == null
            ? PaymentStatus.verified.name
            : PaymentStatus.rejected.name,
        'verifiedBy': uid,
        'reviewedAt': FieldValue.serverTimestamp(),
        'rejectionReason': ?reason,
      });
      _activity.add(
        tx,
        recipient: payment['customerId'] as String,
        source: 'payment',
        record: ref.id,
        event:
            '${reason == null ? 'verified' : 'rejected'}${payment['attempt']}',
      );
    });
    try {
      await review(confirmReservation: true);
    } on FirebaseException catch (error) {
      if (part != PaymentComponent.central ||
          reason != null ||
          error.code != 'permission-denied') {
        rethrow;
      }
      // A reservation can expire between the client's check and the commit.
      // Firestore permits verification alone only for a closed or expired hold.
      await review(confirmReservation: false);
    }
  }

  Future<void> _prepareConfirmation(
    Transaction tx,
    String id,
    PaymentComponent part,
    Map<String, dynamic> payment,
  ) async {
    if (part == PaymentComponent.central) {
      final expires = (payment['reservationEndsAt'] as Timestamp).toDate();
      if (expires.isAfter(DateTime.now())) {
        tx.update(_booking(id), _confirmed(cash: false));
        for (final key in ['customerId', 'lenderId']) {
          final uid = payment[key] as String;
          if (uid != _user.uid) {
            _activity.add(
              tx,
              recipient: uid,
              source: 'booking',
              record: id,
              event: 'confirmed',
            );
          }
        }
      }
      return;
    }
    if (part == PaymentComponent.commission) {
      final readiness = (await tx.get(_readiness(id))).data();
      final expires = readiness?['expiresAt'] as Timestamp?;
      if (expires != null && expires.toDate().isAfter(DateTime.now())) {
        tx.update(_booking(id), _confirmed(cash: readiness!['cash'] == true));
        for (final field in ['customerId', 'lenderId']) {
          final recipient = payment[field] as String;
          if (recipient != _user.uid) {
            _activity.add(
              tx,
              recipient: recipient,
              source: 'booking',
              record: id,
              event: 'confirmed',
            );
          }
        }
      }
      return;
    }
    final booking = RentalBooking.fromDoc(await tx.get(_booking(id)));
    if (booking.status != RentalStatus.awaitingPayment || booking.canExpire) {
      return;
    }
    final commission = (await tx.get(_payment(id, PaymentComponent.commission)))
        .data();
    final cash = payment['method'] == 'cash';
    if (PaymentStatus.of(commission) == PaymentStatus.verified) {
      tx.update(_booking(id), _confirmed(cash: cash));
      _activity.add(
        tx,
        recipient: booking.customerId,
        source: 'booking',
        record: id,
        event: 'confirmed',
      );
    } else {
      tx.set(_readiness(id), {
        'cash': cash,
        'expiresAt': Timestamp.fromDate(booking.expiresAt!),
      });
    }
  }

  Map<String, dynamic> _confirmed({required bool cash}) => {
    'status': 'confirmed',
    'updatedAt': FieldValue.serverTimestamp(),
    'statusTimes.confirmed': FieldValue.serverTimestamp(),
    'paymentStatus': 'paid',
    'depositStatus': cash ? 'uncollected' : 'held',
  };

  static bool ready(Map? commission, Map? lender) =>
      PaymentStatus.of(commission) == PaymentStatus.verified &&
      PaymentStatus.of(lender) == PaymentStatus.verified;

  Future<void> confirmBooking(String id) async {
    final ref = _booking(id);
    await _db.runTransaction((tx) async {
      final booking = RentalBooking.fromDoc(await tx.get(ref));
      if (booking.status == RentalStatus.confirmed) return;
      final commission = (await tx.get(
        _payment(id, PaymentComponent.commission),
      )).data();
      final lender = (await tx.get(_payment(id, PaymentComponent.lender)))
          .data();
      if (booking.status != RentalStatus.awaitingPayment ||
          booking.canExpire ||
          !ready(commission, lender)) {
        throw StateError(
          'Both payment approvals and a valid reservation are required.',
        );
      }
      tx.update(ref, _confirmed(cash: lender?['method'] == 'cash'));
      _activity.add(
        tx,
        recipient: _user.uid == booking.customerId
            ? booking.lenderId
            : booking.customerId,
        source: 'booking',
        record: id,
        event: 'confirmed',
      );
    });
  }

  Future<void> receiveCash(String id) async {
    final uid = _user.uid;
    final ref = _payment(id, PaymentComponent.lender);
    await _db.runTransaction((tx) async {
      final booking = RentalBooking.fromDoc(await tx.get(_booking(id)));
      final data = (await tx.get(ref)).data();
      if (booking.status != RentalStatus.confirmed ||
          data?['recipientId'] != uid ||
          data?['method'] != 'cash' ||
          PaymentStatus.of(data) != PaymentStatus.verified ||
          data?['cashReceivedAt'] != null) {
        throw StateError('Cash receipt cannot be recorded here.');
      }
      tx.update(ref, {
        'cashReceivedAt': FieldValue.serverTimestamp(),
        'cashReceivedBy': uid,
      });
      tx.update(_booking(id), {
        'depositStatus': 'held',
        'updatedAt': FieldValue.serverTimestamp(),
      });
      _activity.add(
        tx,
        recipient: booking.customerId,
        source: 'payment',
        record: ref.id,
        event: 'cashReceived',
      );
    });
  }

  Future<void> recordCancellationRefund(
    String id,
    PaymentComponent part, {
    int? amount,
    String? terms,
    String? manualReference,
  }) async {
    final uid = _user.uid;
    final ref = _payment(id, part);
    await _db.runTransaction((tx) async {
      final data = (await tx.get(ref)).data();
      if (data == null) throw StateError('Payment unavailable.');
      final propose = amount != null;
      final existing = data['refund'] as Map?;
      if (amount != null) {
        if (data['recipientId'] != uid ||
            existing != null ||
            amount < 0 ||
            amount > (data['amount'] as int) ||
            terms == null ||
            terms.trim().isEmpty) {
          throw StateError('Enter the agreed refund and applicable terms.');
        }
        final central = part == PaymentComponent.central;
        final deposit = central ? data['deposit'] as int : 0;
        if (central && amount < deposit) {
          throw StateError(
            'Include the full refundable deposit for this cancellation.',
          );
        }
        final transfer = central && amount > 0
            ? _manualTransfer(tx, ref, 'cancellationRefund', manualReference)
            : null;
        tx.update(ref, {
          if (central) 'depositRefundStatus': 'sent',
          'refund': {
            if (central) 'depositAmount': deposit,
            if (central) 'rentalAmount': amount - deposit,
            'reference': ?transfer,
            'amount': amount,
            'terms': terms.trim(),
            'by': uid,
            'recordedAt': FieldValue.serverTimestamp(),
          },
        });
      } else {
        if (data['customerId'] != uid ||
            existing == null ||
            existing['confirmedAt'] != null) {
          throw StateError('There is no pending refund to acknowledge.');
        }
        tx.update(ref, {
          'refund.confirmedAt': FieldValue.serverTimestamp(),
          if (part == PaymentComponent.central)
            'depositRefundStatus': 'received',
        });
      }
      _activity.add(
        tx,
        recipient: data[propose ? 'customerId' : 'recipientId'] as String,
        source: 'payment',
        record: ref.id,
        event: propose ? 'refundRecorded' : 'refundConfirmed',
      );
    });
  }

  String _manualTransfer(
    Transaction tx,
    DocumentReference<Map<String, dynamic>> payment,
    String kind,
    String? reference,
  ) {
    final normalized = reference?.trim().toUpperCase() ?? '';
    if (!RegExp(r'^[A-Z0-9_-]{3,80}$').hasMatch(normalized)) {
      throw StateError(
        'Enter a transfer reference using letters, numbers, hyphens or underscores.',
      );
    }
    tx.set(_db.collection('simulated_transfers').doc(normalized), {
      'paymentId': payment.id,
      'kind': kind,
      'by': _user.uid,
      'recordedAt': FieldValue.serverTimestamp(),
    });
    return normalized;
  }

  Future<void> recordPayout(
    String id,
    String reference,
    DateTime date, {
    Uint8List? image,
  }) async {
    final ref = _payment(id, PaymentComponent.central);
    String? evidenceId;
    if (image != null) {
      final type = photoContentType(image);
      if (type == null) throw StateError('Choose a JPEG, PNG or WebP image.');
      evidenceId = await evidence.uploadScoped(
        scope: 'lender-payout',
        bookingId: id,
        reference: 'initial',
        bytes: image,
        contentType: type,
      );
    }
    await _db.runTransaction((tx) async {
      final payment = (await tx.get(ref)).data();
      if (payment == null ||
          payment['recipientId'] != _user.uid ||
          PaymentStatus.of(payment) != PaymentStatus.verified ||
          payment['payoutEligibleAt'] == null ||
          payment['payout'] != null) {
        throw StateError(
          'This payout is unavailable or has already been recorded.',
        );
      }
      final transfer = _manualTransfer(tx, ref, 'payout', reference);
      tx.update(ref, {
        'payout': {
          'status': 'sent',
          'amount': payment['lenderEarnings'],
          'reference': transfer,
          'transferDate': RentalDate.fromDate(date),
          'by': _user.uid,
          'sentAt': FieldValue.serverTimestamp(),
          'evidence': ?evidenceId,
        },
      });
      _activity.add(
        tx,
        recipient: payment['lenderId'] as String,
        source: 'payment',
        record: ref.id,
        event: 'payoutSent',
      );
    });
  }

  Future<void> respondToPayout(String id, {String? issue}) async {
    final ref = _payment(id, PaymentComponent.central);
    await _db.runTransaction((tx) async {
      final payment = (await tx.get(ref)).data();
      final payout = payment?['payout'] as Map?;
      if (payment == null ||
          payment['lenderId'] != _user.uid ||
          payout?['status'] != 'sent') {
        throw StateError('This payout is no longer awaiting your response.');
      }
      tx.update(ref, {
        'payout.status': issue == null ? 'received' : 'disputed',
        'payout.respondedAt': FieldValue.serverTimestamp(),
        if (issue != null) 'payout.issue': issue.trim(),
      });
      if (payment['recipientId'] != _user.uid) {
        _activity.add(
          tx,
          recipient: payment['recipientId'] as String,
          source: 'payment',
          record: ref.id,
          event: 'payoutResponse',
        );
      }
    });
  }

  Future<void> recordCentralSettlement(
    String id, {
    String? refundRef,
    String? chargeRef,
  }) async {
    final ref = _payment(id, PaymentComponent.central);
    final settlement = _booking(id).collection('financials').doc('settlement');
    await _db.runTransaction((tx) async {
      final payment = (await tx.get(ref)).data();
      final terms = (await tx.get(settlement)).data();
      if (payment == null ||
          payment['recipientId'] != _user.uid ||
          terms == null ||
          terms['respondedAt'] == null ||
          terms['settledAt'] != null ||
          (terms['disputed'] as List).isNotEmpty) {
        throw StateError(
          'Both participants must agree to the charges before settlement.',
        );
      }
      final totals = SettlementAmounts.fromRecords(
        payment['rentalAmount'] as int,
        payment['deposit'] as int,
        terms,
      );
      final refund = totals.refund > 0
          ? _manualTransfer(tx, ref, 'depositRefund', refundRef)
          : null;
      final charges = totals.deduction > 0
          ? _manualTransfer(tx, ref, 'chargePayout', chargeRef)
          : null;
      if (refund != null && refund == charges) {
        throw StateError('Enter a separate reference for each transfer.');
      }
      final now = FieldValue.serverTimestamp();
      tx.update(settlement, {
        'settledAt': now,
        'refund': totals.refund,
        'outstanding': totals.outstanding,
      });
      tx.update(ref, {
        'depositRefundStatus': totals.refund > 0 ? 'sent' : 'noneDue',
        'finalSettlement': {
          'status': totals.outstanding > 0 ? 'outstanding' : 'recorded',
          'refund': totals.refund,
          'deduction': totals.deduction,
          'outstanding': totals.outstanding,
          'by': _user.uid,
          'recordedAt': now,
          'refundReference': ?refund,
          'lenderReference': ?charges,
        },
      });
      for (final key in ['customerId', 'lenderId']) {
        final uid = payment[key] as String;
        if (uid != _user.uid) {
          _activity.add(
            tx,
            recipient: uid,
            source: 'payment',
            record: ref.id,
            event: 'depositSettled',
          );
        }
      }
    });
  }

  Future<void> closeOutstanding(String id, String reference) async {
    final ref = _payment(id, PaymentComponent.central);
    await _db.runTransaction((tx) async {
      final p = (await tx.get(ref)).data();
      final s = p?['finalSettlement'] as Map?;
      if (p == null ||
          p['recipientId'] != _user.uid ||
          s?['status'] != 'outstanding') {
        throw StateError(
          'This booking has no outstanding settlement to record.',
        );
      }
      final transfer = _manualTransfer(tx, ref, 'outstanding', reference);
      tx.update(ref, {
        'finalSettlement.status': 'recorded',
        'finalSettlement.outstandingReference': transfer,
        'finalSettlement.outstandingRecordedAt': FieldValue.serverTimestamp(),
      });
      _activity.add(
        tx,
        recipient: p['customerId'] as String,
        source: 'payment',
        record: ref.id,
        event: 'outstandingSettled',
      );
    });
  }

  Stream<Map<String, dynamic>?> watchCharges(String id) =>
      _booking(id)
          .collection('financials')
          .doc('settlement')
          .snapshots()
          .map((doc) => doc.data());

  Future<void> proposeCharges(
    RentalBooking booking,
    Map<String, Map<String, dynamic>> items,
  ) => _db.runTransaction((tx) async {
    tx.set(_booking(booking.id).collection('financials').doc('settlement'), {
      'items': items,
      'proposedAt': FieldValue.serverTimestamp(),
      'lenderId': _user.uid,
    });
    _activity.add(
      tx,
      recipient: booking.customerId,
      source: 'booking',
      record: booking.id,
      event: 'proposedAt',
    );
  });

  Future<void> respondToCharges(
    RentalBooking booking,
    List<String> accepted,
    List<String> disputed,
    String reason,
  ) => _db.runTransaction((tx) async {
    tx.update(_booking(booking.id).collection('financials').doc('settlement'), {
      'accepted': accepted,
      'disputed': disputed,
      'disputeReason': reason.trim(),
      'respondedAt': FieldValue.serverTimestamp(),
    });
    if (disputed.isNotEmpty) {
      final now = FieldValue.serverTimestamp();
      tx.update(_booking(booking.id), {
        'status': 'disputed',
        'updatedAt': now,
        'statusTimes.disputed': now,
        'disputeReason': reason.trim(),
        'disputeOpenedBy': _user.uid,
      });
    }
    _activity.add(
      tx,
      recipient: booking.lenderId,
      source: 'booking',
      record: booking.id,
      event: 'respondedAt',
    );
  });

  Future<void> settle(String id, {required bool acknowledge}) async {
    final ref = _booking(id);
    final settlement = ref.collection('financials').doc('settlement');
    await _db.runTransaction((tx) async {
      final booking = RentalBooking.fromDoc(await tx.get(ref));
      final record = (await tx.get(settlement)).data();
      final central = booking.isCentralPayment
          ? _payment(id, PaymentComponent.central)
          : null;
      final payment = central == null ? null : (await tx.get(central)).data();
      if (central != null &&
          (!acknowledge ||
              (payment?['finalSettlement'] as Map?)?['status'] != 'recorded')) {
        throw StateError(
          'Mehru must record the refund and settle any outstanding amount first.',
        );
      }
      if (record == null ||
          record['respondedAt'] == null ||
          (record['disputed'] as List).isNotEmpty) {
        throw StateError('Agree on the proposed charges before settling.');
      }
      final now = FieldValue.serverTimestamp();
      if (acknowledge) {
        tx.update(settlement, {'confirmedAt': now});
        if (central != null) {
          tx.update(central, {
            'finalSettlement.status': 'confirmed',
            'finalSettlement.confirmedAt': now,
            if (payment?['depositRefundStatus'] == 'sent')
              'depositRefundStatus': 'received',
          });
        }
        tx.update(ref, {
          'status': 'completed',
          'updatedAt': now,
          'statusTimes.completed': now,
          'depositStatus': 'settled',
          'settlementStatus': 'settled',
        });
      } else {
        final totals = SettlementAmounts.fromRecords(
          booking.rentalAmount,
          booking.deposit,
          record,
        );
        tx.update(settlement, {
          'settledAt': now,
          'refund': totals.refund,
          'outstanding': totals.outstanding,
        });
      }
      _activity.add(
        tx,
        recipient: acknowledge ? booking.lenderId : booking.customerId,
        source: 'booking',
        record: id,
        event: acknowledge ? 'completed' : 'settledAt',
      );
    });
  }
}
