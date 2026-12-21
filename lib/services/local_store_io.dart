import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';

Future<Map<String, dynamic>> readLocalStore() async {
  try {
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/mehru_local_prefs.json');
    if (!await file.exists()) return {};
    final value = jsonDecode(await file.readAsString());
    return value is Map<String, dynamic> ? value : {};
  } catch (_) { return {}; }
}
Future<void> writeLocalStore(Map<String, dynamic> data) async {
  try {
    final dir = await getApplicationDocumentsDirectory();
    await File('${dir.path}/mehru_local_prefs.json').writeAsString(jsonEncode(data), flush: true);
  } catch (_) {}
}
