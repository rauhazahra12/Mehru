import 'dart:convert';
import 'dart:typed_data';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

abstract interface class ImageStorageService {
  bool get isConfigured;

  Future<Uri> uploadOutfitPhoto({
    required String outfitId,
    required String photoId,
    required Uint8List bytes,
    required String contentType,
    required void Function(double) onProgress,
  });
}

/// The HTTPS endpoint must verify the Firebase ID token, authorize the lender
/// and outfit, validate and re-encode bytes, and upsert by outfit/photo ID.
class AuthenticatedImageStorage implements ImageStorageService {
  static final _endpoint = Uri.tryParse(
    const String.fromEnvironment('OUTFIT_UPLOAD_ENDPOINT'),
  );

  @override
  bool get isConfigured =>
      _endpoint?.scheme == 'https' && _endpoint!.host.isNotEmpty;

  @override
  Future<Uri> uploadOutfitPhoto({
    required String outfitId,
    required String photoId,
    required Uint8List bytes,
    required String contentType,
    required void Function(double) onProgress,
  }) async {
    if (!isConfigured) throw StateError('Image uploads are unavailable.');
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    if (token == null) throw StateError('Sign in again to upload photographs.');
    final client = http.Client();
    try {
      final request = _UploadRequest(_endpoint!, onProgress)
        ..followRedirects = false
        ..headers['Authorization'] = 'Bearer $token'
        ..headers['Content-Type'] = contentType
        ..headers['X-Outfit-Id'] = outfitId
        ..headers['X-Photo-Id'] = photoId
        ..bodyBytes = bytes;
      final response = await client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 60));
      if (response.statusCode != 200 && response.statusCode != 201) {
        throw StateError('The photo could not be uploaded.');
      }
      final url = Uri.tryParse(
        (jsonDecode(response.body) as Map)['url'] as String,
      );
      if (url == null || url.scheme != 'https' || url.host.isEmpty) {
        throw const FormatException('Invalid upload response');
      }
      onProgress(1);
      return url;
    } finally {
      client.close();
    }
  }
}

class _UploadRequest extends http.Request {
  _UploadRequest(Uri uri, this.onProgress) : super('POST', uri);
  final void Function(double) onProgress;

  @override
  http.ByteStream finalize() {
    final source = super.finalize();
    return http.ByteStream(_track(source));
  }

  Stream<List<int>> _track(http.ByteStream source) async* {
    var sent = 0;
    await for (final chunk in source) {
      for (var offset = 0; offset < chunk.length; offset += 65536) {
        final end = (offset + 65536).clamp(0, chunk.length).toInt();
        yield chunk.sublist(offset, end);
        sent += end - offset;
        onProgress((sent / contentLength).clamp(0, .95).toDouble());
      }
    }
  }
}
