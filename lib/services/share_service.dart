import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../models/outfit.dart';

/// Native share helper using Android's Intent.ACTION_SEND via MethodChannel.
class ShareService {
  ShareService._();

  static const MethodChannel _channel = MethodChannel('com.mehru.mehru/share');
  static final NumberFormat _pkr = NumberFormat('#,##0');

  static String buildOutfitShareMessage(Outfit outfit) {
    final buffer = StringBuffer()
      ..writeln('${outfit.title} — PKR ${_pkr.format(outfit.rentalPricePkr)}')
      ..writeln(
        '${outfit.category} · ${outfit.city}${outfit.standardSize.isNotEmpty ? ' · Size ${outfit.standardSize}' : ''}',
      )
      ..write('Discover on Mehru — Occasionwear, worth repeating.');
    return buffer.toString();
  }

  static Future<void> shareOutfit(Outfit outfit) async {
    final text = buildOutfitShareMessage(outfit);
    if (kIsWeb) return;
    await _channel.invokeMethod<void>('shareText', {
      'subject': '${outfit.title} on Mehru',
      'text': text,
    });
  }
}
