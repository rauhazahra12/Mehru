import 'dart:convert';
// ignore: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;

const _key = 'mehru_local_prefs';
Future<Map<String, dynamic>> readLocalStore() async {
  try {
    final raw = html.window.localStorage[_key];
    if (raw == null) return {};
    final value = jsonDecode(raw);
    return value is Map<String, dynamic> ? value : {};
  } catch (_) {
    return {};
  }
}

Future<void> writeLocalStore(Map<String, dynamic> data) async {
  try {
    html.window.localStorage[_key] = jsonEncode(data);
  } catch (_) {}
}
