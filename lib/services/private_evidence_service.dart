import 'dart:convert';
import 'dart:typed_data';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

/// The endpoint must verify the caller's Firebase token and authorize access
/// against the booking and handover stage. Objects must be private.
class PrivateEvidenceService {
  static final _endpoint = Uri.tryParse(
    const String.fromEnvironment('PRIVATE_EVIDENCE_ENDPOINT'),
  );

  // The separate rental media endpoint must verify the Firebase ID token and
  // authorize the scope and record on every request. Payment reads must match
  // the referenced proof document and its customer or authorized recipient.
  // payment-central uses the booking's central payment proof. lender-payout
  // uses the initial payout record and permits only its lender and verifier.
  // Charge and chat reads must match the linked private record and participant.
  // Uploads must validate role, eligible record state, content type and size,
  // and expire orphaned objects. The endpoint returns only opaque object IDs.
  static final _scopedEndpoint = Uri.tryParse(
    const String.fromEnvironment('PRIVATE_RENTAL_MEDIA_ENDPOINT'),
  );

  bool get scopedConfigured =>
      _scopedEndpoint?.scheme == 'https' && _scopedEndpoint!.host.isNotEmpty;

  bool get isConfigured =>
      _endpoint?.scheme == 'https' && _endpoint!.host.isNotEmpty;

  Future<String> upload({
    required String bookingId,
    required bool returning,
    required Uint8List bytes,
    required String contentType,
  }) async {
    final response = await _send('POST', bookingId, (request) {
      request.headers['X-Handover-Stage'] = returning ? 'return' : 'collection';
      request.headers['Content-Type'] = contentType;
      request.bodyBytes = bytes;
    });
    final id = (jsonDecode(response.body) as Map)['id'];
    if (id is! String || !RegExp(r'^[a-zA-Z0-9_-]{1,100}$').hasMatch(id)) {
      throw const FormatException('Invalid evidence reference');
    }
    return id;
  }

  Future<Uint8List> read(String bookingId, String id) async {
    final response = await _send('GET', bookingId, (request) {
      request.headers['X-Evidence-Id'] = id;
    });
    return response.bodyBytes;
  }

  Future<String> uploadScoped({
    required String scope,
    required String bookingId,
    required String reference,
    required Uint8List bytes,
    required String contentType,
    void Function(double)? onProgress,
  }) async {
    final response = await _scoped(
      method: 'POST',
      scope: scope,
      resourceId: bookingId,
      reference: reference,
      bytes: bytes,
      contentType: contentType,
      onProgress: onProgress,
    );
    final id = (jsonDecode(response.body) as Map)['id'];
    if (id is! String || !RegExp(r'^[a-zA-Z0-9_-]{1,100}$').hasMatch(id)) {
      throw const FormatException('Invalid private media reference.');
    }
    return id;
  }

  Future<Uint8List> readScoped(
    String scope,
    String resourceId,
    String reference,
    String id,
  ) async {
    final response = await _scoped(
      method: 'GET',
      scope: scope,
      resourceId: resourceId,
      reference: reference,
      objectId: id,
    );
    return response.bodyBytes;
  }

  Future<http.Response> _scoped({
    required String method,
    required String scope,
    required String resourceId,
    required String reference,
    String? objectId,
    Uint8List? bytes,
    String? contentType,
    void Function(double)? onProgress,
  }) async {
    if (!scopedConfigured) {
      throw StateError('Private media storage is unavailable.');
    }
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    if (token == null) {
      throw StateError('Sign in again to access private media.');
    }
    final client = http.Client();
    try {
      final request = http.StreamedRequest(method, _scopedEndpoint!)
        ..followRedirects = false
        ..headers.addAll({
          'Authorization': 'Bearer $token',
          'X-Media-Scope': scope,
          'X-Resource-Id': resourceId,
          'X-Record-Id': reference,
          'X-Evidence-Id': ?objectId,
          'Content-Type': ?contentType,
        });
      if (bytes != null) request.contentLength = bytes.length;
      final responseFuture = client
          .send(request)
          .then(http.Response.fromStream);
      if (bytes != null) {
        for (var offset = 0; offset < bytes.length; offset += 65536) {
          final end = (offset + 65536).clamp(0, bytes.length).toInt();
          request.sink.add(Uint8List.sublistView(bytes, offset, end));
          onProgress?.call(end / bytes.length);
          await Future<void>.delayed(Duration.zero);
        }
      }
      await request.sink.close();
      final response = await responseFuture.timeout(
        const Duration(seconds: 45),
      );
      if (![200, 201].contains(response.statusCode)) {
        throw StateError('Private media could not be accessed.');
      }
      return response;
    } finally {
      client.close();
    }
  }

  Future<http.Response> _send(
    String method,
    String bookingId,
    void Function(http.Request) configure,
  ) async {
    if (!isConfigured) {
      throw StateError('Private evidence storage is unavailable.');
    }
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    if (token == null) throw StateError('Sign in again to access evidence.');
    final client = http.Client();
    try {
      final request = http.Request(method, _endpoint!)
        ..followRedirects = false
        ..headers['Authorization'] = 'Bearer $token'
        ..headers['X-Booking-Id'] = bookingId;
      configure(request);
      final response = await client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 45));
      if (response.statusCode != 200 && response.statusCode != 201) {
        throw StateError('Private evidence could not be accessed.');
      }
      return response;
    } finally {
      client.close();
    }
  }
}
