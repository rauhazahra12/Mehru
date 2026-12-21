import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../core/utils/validators.dart';
import '../models/rental_booking.dart';
import '../models/rental_payment.dart';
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
  Stream<QuerySnapshot<Map<String, dynamic>>> watchCommissionQueue() =>
      _payments
          .where('component', isEqualTo: 'commission')
          .where('recipientId', isEqualTo: _user.uid)
          .snapshots();

  Future<void> refreshCheckoutWallets(RentalBooking booking) async {
    final user = _user;
    if (booking.lenderId != user.uid)
      throw StateError('Only the booking lender can share payment settings.');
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
    if (email == null)
      throw StateError('Register an email to save payment settings.');
    final data = <String, dynamic>{'email': email};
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
    String sender = '',
    String phone = '',
    String reference = '',
    Uint8List? image,
    String? contentType,
    void Function(double)? onProgress,
  }) async {
    final uid = _user.uid;
    if (booking.customerId != uid ||
        booking.status != RentalStatus.awaitingPayment ||
        booking.canExpire) {
      throw StateError('The reservation is no longer open for payment.');
    }
    final cash = method == PaymentMethod.cash;
    final destination =
        await (part == PaymentComponent.commission
                ? _platform
                : _checkout(booking.id))
            .get();
    final info = destination.data() ?? const <String, dynamic>{};
    final recipient = part == PaymentComponent.commission
        ? info['verifierUid'] as String?
        : booking.lenderId;
    if (recipient == null ||
        recipient == uid ||
        cash && part != PaymentComponent.lender ||
        !cash && info[method.name] is! Map) {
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
    String? evidenceId;
    if (!cash) {
      if (image == null ||
          contentType == null ||
          Validators.validateFullName(sender) != null ||
          Validators.validatePakistaniPhone(phone) != null ||
          reference.trim().isEmpty ||
          reference.trim().length > 100) {
        throw StateError(
          'Complete the sender details and attach a screenshot.',
        );
      }
      evidenceId = await evidence.uploadScoped(
        scope: 'payment-${part.name}',
        bookingId: booking.id,
        reference: proof.id,
        bytes: image,
        contentType: contentType,
        onProgress: onProgress,
      );
    }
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
        'amount': part == PaymentComponent.commission
            ? booking.commission
            : booking.lenderPayment,
        'method': method.name,
        'status': PaymentStatus.awaitingVerification.name,
        'attempt': attempt,
        'submittedAt': now,
        if (!cash) 'proofId': proof.id,
      });
      if (!cash) {
        tx.set(proof, {
          'customerId': uid,
          'recipientId': recipient,
          'sender': sender.trim(),
          'phone': Validators.normalizePakistaniPhone(phone),
          'reference': reference.trim(),
          'evidenceId': evidenceId,
          'confirmedAt': now,
        });
      }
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
    await _db.runTransaction((tx) async {
      final payment = (await tx.get(ref)).data();
      if (payment == null ||
          payment['recipientId'] != uid ||
          payment['customerId'] == uid ||
          PaymentStatus.of(payment) != PaymentStatus.awaitingVerification) {
        throw StateError(
          'This payment is no longer awaiting your verification.',
        );
      }
      if (reason == null && payment['refundReviewAt'] == null) {
        await _prepareConfirmation(tx, bookingId, part, payment);
      }
      tx.update(ref, {
        'status': reason == null
            ? PaymentStatus.verified.name
            : PaymentStatus.rejected.name,
        'verifiedBy': uid,
        'reviewedAt': FieldValue.serverTimestamp(),
        if (reason != null) 'rejectionReason': reason,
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
  }

  Future<void> _prepareConfirmation(
    Transaction tx,
    String id,
    PaymentComponent part,
    Map<String, dynamic> payment,
  ) async {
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
    if (booking.status != RentalStatus.awaitingPayment || booking.canExpire)
      return;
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
        tx.update(ref, {
          'refund': {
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
        tx.update(ref, {'refund.confirmedAt': FieldValue.serverTimestamp()});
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
      if (record == null ||
          record['respondedAt'] == null ||
          (record['disputed'] as List).isNotEmpty) {
        throw StateError('Agree on the proposed charges before settling.');
      }
      final now = FieldValue.serverTimestamp();
      if (acknowledge) {
        tx.update(settlement, {'confirmedAt': now});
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
