import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'activity_repository.dart';
import 'safety_repository.dart';
import '../services/firestore_photo_service.dart';
import '../services/private_evidence_service.dart';

typedef ChatData = Map<String, dynamic>;

class ChatRepository {
  FirebaseFirestore get _db => FirebaseFirestore.instance;
  CollectionReference<ChatData> get _chats => _db.collection('conversations');
  final _evidence = PrivateEvidenceService();

  static String _attachmentId(String messageId) => 'firestore_$messageId';

  Future<Uint8List> readAttachment(
    String chatId,
    String messageId,
    String attachment,
  ) {
    if (attachment != _attachmentId(messageId)) {
      return _evidence.readScoped('chat', chatId, messageId, attachment);
    }
    final post = _chats.doc(chatId).collection('messages').doc(messageId);
    return FirestorePhotoService.read(post);
  }

  String get uid {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || !user.emailVerified) {
      throw StateError('Verify your email to use Chats.');
    }
    return user.uid;
  }

  Stream<QuerySnapshot<ChatData>> inbox() =>
      _chats.where('participants', arrayContains: uid).snapshots();

  Stream<DocumentSnapshot<ChatData>> conversation(String id) =>
      _chats.doc(id).snapshots();

  Stream<QuerySnapshot<ChatData>> messages(String id, int limit) => _chats
      .doc(id)
      .collection('messages')
      .orderBy('sequence', descending: true)
      .limit(limit)
      .snapshots();

  Future<String> start(String lenderId) async {
    final customer = uid;
    if (customer == lenderId) {
      throw StateError('Choose another storefront to start a chat.');
    }
    await SafetyRepository().requireUnblocked(lenderId);
    final id = '${customer}_$lenderId';
    final ref = _chats.doc(id);
    await _db.runTransaction((tx) async {
      if ((await tx.get(ref)).exists) return;
      final account = (await tx.get(_db.collection('users').doc(customer)))
          .data();
      final lender = (await tx.get(_db.collection('lenders').doc(lenderId)))
          .data();
      if (account?['profileCompleted'] != true || lender == null) {
        throw StateError(
          'Complete your profile and choose an active storefront.',
        );
      }
      tx.set(ref, {
        'customerId': customer,
        'lenderId': lenderId,
        'participants': [customer, lenderId],
        'customerName': account!['fullName'],
        'lenderName': lender['storefrontName'],
        'lenderAvatar': lender['logoUrl'],
        'customerSent': 0,
        'lenderSent': 0,
        'customerRead': 0,
        'lenderRead': 0,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
    return id;
  }

  Future<void> send(
    String id,
    String text, {
    bool acknowledged = false,
    String? outfitId,
    String? bookingId,
    Uint8List? image,
  }) async {
    final sender = uid;
    final message = text.trim().isEmpty && image != null
        ? 'Photograph'
        : text.trim();
    if (message.isEmpty || message.length > 2000) {
      throw StateError('Write a message of up to 2,000 characters.');
    }
    if (ChatSafety.needsWarning(message) && !acknowledged) {
      throw StateError('Acknowledge the safety notice to send.');
    }
    final ref = _chats.doc(id);
    final current = (await ref.get()).data();
    if (current == null || !(current['participants'] as List).contains(sender)) {
      throw StateError('This conversation is unavailable.');
    }
    final other = current[sender == current['customerId'] ? 'lenderId' : 'customerId'] as String;
    await SafetyRepository().requireUnblocked(other);
    final post = ref.collection('messages').doc();
    await _db.runTransaction((tx) async {
      final chat = (await tx.get(ref)).data();
      if (chat == null || !(chat['participants'] as List).contains(sender)) {
        throw StateError('This conversation is unavailable.');
      }
      final customer = sender == chat['customerId'];
      final sentKey = customer ? 'customerSent' : 'lenderSent';
      final receivedKey = customer ? 'lenderSent' : 'customerSent';
      final recipient = chat[customer ? 'lenderId' : 'customerId'] as String;
      final now = FieldValue.serverTimestamp();
      tx.set(post, {
        'senderId': sender,
        'text': message,
        'sentAt': now,
        'sequence': (chat[sentKey] as int) + (chat[receivedKey] as int) + 1,
        'senderSequence': (chat[sentKey] as int) + 1,
        if (acknowledged) 'safetyAcknowledgedAt': now,
        'outfitId': ?outfitId,
        'bookingId': ?bookingId,
        if (image != null) 'attachment': _attachmentId(post.id),
      });
      if (image != null) {
        FirestorePhotoService.writeParts(post, image, tx.set);
      }
      tx.update(ref, {
        sentKey: (chat[sentKey] as int) + 1,
        'latestId': post.id,
        'latestText': message,
        'latestSender': sender,
        'updatedAt': now,
      });
      ActivityRepository().add(
        tx,
        recipient: recipient,
        source: 'chat',
        record: id,
        event: post.id,
      );
    });
  }

  Future<void> markRead(String id, int seen) async {
    final user = uid;
    final ref = _chats.doc(id);
    await _db.runTransaction((tx) async {
      final chat = (await tx.get(ref)).data();
      if (chat == null || !(chat['participants'] as List).contains(user)) {
        return;
      }
      final customer = user == chat['customerId'];
      final read = customer ? 'customerRead' : 'lenderRead';
      final received = chat[customer ? 'lenderSent' : 'customerSent'] as int;
      if (seen > (chat[read] as int) && seen <= received) {
        tx.update(ref, {read: seen});
      }
    });
  }

  static int unread(ChatData chat, String user) {
    final customer = user == chat['customerId'];
    return (chat[customer ? 'lenderSent' : 'customerSent'] as int) -
        (chat[customer ? 'customerRead' : 'lenderRead'] as int);
  }
}

abstract final class ChatSafety {
  static final _phone = RegExp(
    r'(?:^|[^\w])(?:(?:\+|00)\s*\d{1,3}[\s().-]*\d(?:[\s().-]*\d){7,12}|(?:92[\s().-]*|0[\s().-]*)3(?:[\s().-]*\d){9})(?!\d)',
  );
  static final _whatsapp = RegExp(
    r'\b(?:whats\s*app|what\s*sapp|w\s*app|wa\.me|api\.whatsapp\.com)\b',
    caseSensitive: false,
  );
  static final _iban = RegExp(
    r'\b[A-Z]{2}\s*\d{2}(?:[ -]?[A-Z0-9]){11,30}\b',
    caseSensitive: false,
  );
  static final _account = RegExp(
    r'\b(?:eas[yi]\s*pais[ae]|jazz\s*cash|iban|bank\s*(?:account|a/c)|account\s*(?:no\.?|number))[^\n]{0,35}\d(?:[ -]*\d){5,}',
    caseSensitive: false,
  );
  static final _contactNumber = RegExp(
    r'\b(?:mobile|phone|contact)\s*(?:number|no\.?|#)?\s*[:=]?\s*\d(?:[ ().-]*\d){8,14}\b',
    caseSensitive: false,
  );
  static final _outside = RegExp(
    r'\b(?:off[ -]?(?:app|platform)|outside\s+(?:mehru|the app|checkout)|(?:skip|bypass|avoid)\s+(?:the\s+)?(?:mehru|checkout)|instead\s+of\s+checkout)\b',
    caseSensitive: false,
  );
  static final _direct = RegExp(
    r'\b(?:pay|send|transfer)\b.{0,50}\b(?:directly\s+to\s+me|my\s+(?:bank|wallet|easy\s*paisa|jazz\s*cash|account))\b',
    caseSensitive: false,
  );
  static final _officialCheckout = RegExp(
    r'\b(?:in|via|through|using)\s+(?:the\s+)?(?:official\s+)?(?:mehru\s+)?checkout\b',
    caseSensitive: false,
  );

  static bool needsWarning(String text) =>
      [
        _phone,
        _contactNumber,
        _whatsapp,
        _account,
        _outside,
      ].any((pattern) => pattern.hasMatch(text)) ||
      _iban.allMatches(text).any((match) => _validIban(match.group(0)!)) ||
      (_direct.hasMatch(text) && !_officialCheckout.hasMatch(text));

  static bool _validIban(String input) {
    final account = input.toUpperCase().replaceAll(RegExp(r'[ -]'), '');
    if (RegExp(r'^PK\d{2}[A-Z]{4}[A-Z0-9]{16}$').hasMatch(account)) return true;
    var remainder = 0;
    for (final code
        in (account.substring(4) + account.substring(0, 4)).codeUnits) {
      if (code >= 65 && code <= 90) {
        remainder = (remainder * 100 + code - 55) % 97;
      } else if (code >= 48 && code <= 57) {
        remainder = (remainder * 10 + code - 48) % 97;
      } else {
        return false;
      }
    }
    return remainder == 1;
  }
}
