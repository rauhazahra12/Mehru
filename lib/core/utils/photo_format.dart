import 'dart:typed_data';

import 'package:flutter/foundation.dart';

String? photoContentType(Uint8List bytes) {
  if (bytes.length < 12) return null;
  if (bytes[0] == 255 && bytes[1] == 216 && bytes[2] == 255)
    return 'image/jpeg';
  if (listEquals(bytes.sublist(0, 8), [137, 80, 78, 71, 13, 10, 26, 10]))
    return 'image/png';
  if (String.fromCharCodes(bytes.take(4)) == 'RIFF' &&
      String.fromCharCodes(bytes.skip(8).take(4)) == 'WEBP')
    return 'image/webp';
  return null;
}
