import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

typedef ActivityData = Map<String, dynamic>;

class ActivityRepository {
  FirebaseFirestore get _db => FirebaseFirestore.instance;
  String get _uid => FirebaseAuth.instance.currentUser!.uid;

  CollectionReference<ActivityData> _inbox(String uid) =>
      _db.collection('users').doc(uid).collection('notifications');

  DocumentReference<ActivityData> get _read => _db
      .collection('users')
      .doc(_uid)
      .collection('notification_state')
      .doc('read');

  Stream<QuerySnapshot<ActivityData>> watch() =>
      _inbox(_uid)
          .orderBy('createdAt', descending: true)
          .limit(100)
          .snapshots();

  Stream<Timestamp?> watchRead() =>
      _read.snapshots().map((doc) => doc.data()?['through'] as Timestamp?);

  Future<void> markAllRead() =>
      _read.set({'through': FieldValue.serverTimestamp()});

  void add(
    Transaction tx, {
    required String recipient,
    required String source,
    required String record,
    required String event,
  }) {
    tx.set(_inbox(recipient).doc('${source}_${record}_$event'), {
      'actor': _uid,
      'source': source,
      'record': record,
      'event': event,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }
}
