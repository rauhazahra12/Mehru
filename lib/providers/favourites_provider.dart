import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../models/outfit.dart';
import '../services/catalogue_service.dart';

class FavouritesProvider extends ChangeNotifier {
  FavouritesProvider({FirebaseFirestore? firestore, FirebaseAuth? auth})
      : _db = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;
  final FirebaseFirestore _db;
  final FirebaseAuth _auth;
  String? _uid;
  final Set<String> _ids = {};
  final Map<String, Future<void>> _writes = {};
  final Map<String, int> _revisions = {};
  bool loading = false;
  String? error;
  List<Outfit> outfits = [];
  Set<String> get ids => Set.unmodifiable(_ids);
  bool contains(String id) => _ids.contains(id);
  CollectionReference<Map<String, dynamic>> _collection(String uid) =>
      _db.collection('users').doc(uid).collection('favourites');

  Future<void> load() async {
    final uid = _auth.currentUser?.uid;
    if (uid != _uid) { _ids.clear(); outfits = []; _uid = uid; }
    if (uid == null) { notifyListeners(); return; }
    loading = true; error = null; notifyListeners();
    try {
      final saved = await _collection(uid).orderBy('savedAt', descending: true).get();
      _ids..clear()..addAll(saved.docs.map((d) => d.id));
      final service = CatalogueService();
      final valid = <Outfit>[];
      for (final doc in saved.docs) {
        final outfit = await service.fetchPublishedOutfitById(doc.id);
        if (outfit != null) {
          valid.add(outfit);
        } else {
          await _collection(uid).doc(doc.id).delete();
        }
      }
      outfits = valid;
    } catch (e) { error = e.toString(); }
    loading = false; notifyListeners();
  }

  Future<void> toggle(String id) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;
    final wasSaved = _ids.contains(id);
    if (wasSaved) {
      _ids.remove(id);
    } else {
      _ids.add(id);
    }
    final desired = !wasSaved;
    final revision = (_revisions[id] ?? 0) + 1;
    _revisions[id] = revision;
    notifyListeners();
    final previous = _writes[id] ?? Future<void>.value();
    final write = previous.catchError((_) {}).then((_) async {
      final ref = _collection(uid).doc(id);
      if (desired) {
        await ref.set({'outfitId': id, 'savedAt': FieldValue.serverTimestamp()});
      } else {
        await ref.delete();
        outfits.removeWhere((o) => o.id == id);
      }
    });
    _writes[id] = write;
    try { await write; }
    catch (_) {
      if (_revisions[id] == revision) {
        if (wasSaved) {
          _ids.add(id);
        } else {
          _ids.remove(id);
        }
        notifyListeners();
      }
      rethrow;
    } finally {
      if (identical(_writes[id], write)) _writes.remove(id);
    }
    notifyListeners();
  }
}
