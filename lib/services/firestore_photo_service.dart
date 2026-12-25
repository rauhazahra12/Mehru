import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/utils/photo_format.dart';
import '../firebase_options.dart';

/// Small images stored as ordered byte documents because a Firestore document
/// is limited to 1 MiB. All parts are written in the caller's atomic commit.
abstract final class FirestorePhotoService {
  static const maxBytes = 6 * 1024 * 1024;
  static const _partSize = 512 * 1024;
  static const _maxParts = maxBytes ~/ _partSize;
  static const _outfitRoot = 'outfit_media';
  static const _documentPrefix =
      '/v1/projects/${DefaultFirebaseOptions.projectId}/databases/(default)/documents/';

  static FirebaseFirestore get _db => FirebaseFirestore.instance;

  static DocumentReference<Map<String, dynamic>> outfit(
    String owner,
    String outfitId,
    String photoId,
  ) => _db.doc('$_outfitRoot/$owner/listings/$outfitId/photos/$photoId');

  static Uri outfitReference(DocumentReference<Map<String, dynamic>> photo) =>
      Uri.parse(
        'https://firestore.googleapis.com$_documentPrefix${photo.path}',
      );

  static String? outfitPath(String url) {
    final uri = Uri.tryParse(url);
    const prefix = '$_documentPrefix$_outfitRoot/';
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.authority != 'firestore.googleapis.com' ||
        uri.hasQuery ||
        uri.hasFragment ||
        !uri.path.startsWith(prefix)) {
      return null;
    }
    final path = uri.path.substring(_documentPrefix.length);
    return RegExp(r'^outfit_media/[\w-]+/listings/[\w-]+/photos/[\w-]+$')
            .hasMatch(path)
        ? path
        : null;
  }

  static void writeParts(
    DocumentReference<Map<String, dynamic>> parent,
    Uint8List bytes,
    void Function(DocumentReference<Map<String, dynamic>>, Map<String, dynamic>)
    write,
  ) {
    if (bytes.length > maxBytes || photoContentType(bytes) == null) {
      throw StateError('Choose a JPEG, PNG or WebP photograph under 6 MB.');
    }
    for (var offset = 0, part = 0; offset < bytes.length; part++) {
      final end = (offset + _partSize).clamp(0, bytes.length);
      write(
        parent.collection('mehru_photo_parts').doc('$part'.padLeft(2, '0')),
        {'bytes': Blob(Uint8List.sublistView(bytes, offset, end))},
      );
      offset = end;
    }
  }

  static Future<Uint8List> readOutfit(String path) => read(_db.doc(path));

  static Future<Uint8List> read(
    DocumentReference<Map<String, dynamic>> parent,
  ) async {
    final snapshot = await parent
        .collection('mehru_photo_parts')
        .orderBy(FieldPath.documentId)
        .limit(_maxParts)
        .get(const GetOptions(source: Source.server));
    final bytes = BytesBuilder(copy: false);
    for (final part in snapshot.docs) {
      bytes.add((part.data()['bytes'] as Blob).bytes);
    }
    final result = bytes.takeBytes();
    if (photoContentType(result) == null) {
      throw StateError('This photograph is unavailable.');
    }
    return result;
  }
}
