import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens a user-controlled email draft. The return value only indicates whether
/// a mail app opened; it never indicates delivery.
Future<bool> composeMehruEmail({
  String? recipient,
  required String subject,
  required String body,
}) async {
  final uri = Uri(
    scheme: 'mailto',
    path: recipient,
    query:
        'subject=${Uri.encodeComponent(subject)}&body=${Uri.encodeComponent(body)}',
  );
  try {
    if (await launchUrl(uri)) return true;
  } catch (_) {
    // A device may not have a mail handler.
  }
  await Clipboard.setData(
    ClipboardData(
      text: [
        if (recipient?.isNotEmpty == true) recipient!,
        subject,
        '',
        body,
      ].join('\n'),
    ),
  );
  return false;
}
