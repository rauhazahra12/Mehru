import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';

/// Lightweight local persistence for non-sensitive UI state such as
/// first-launch onboarding completion and whether mode selection was completed.
class LocalStorageService {
  static const String _fileName = 'mehru_local_prefs.json';
  static const String _onboardingKey = 'onboarding_completed';
  static const String _modeSelectedPrefix = 'mode_selected_';
  static const String _recentSearchesPrefix = 'recent_searches_';

  Future<File> _getPrefsFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/$_fileName');
  }

  Future<Map<String, dynamic>> _readAll() async {
    try {
      final file = await _getPrefsFile();
      if (!await file.exists()) return <String, dynamic>{};
      final raw = await file.readAsString();
      if (raw.trim().isEmpty) return <String, dynamic>{};
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
      return <String, dynamic>{};
    } catch (_) {
      return <String, dynamic>{};
    }
  }

  Future<void> _writeAll(Map<String, dynamic> data) async {
    try {
      final file = await _getPrefsFile();
      await file.writeAsString(jsonEncode(data), flush: true);
    } catch (_) {
      // Non-fatal: local preference write failures shouldn't crash auth flows.
    }
  }

  Future<bool> isOnboardingCompleted() async {
    final data = await _readAll();
    return data[_onboardingKey] == true;
  }

  Future<void> setOnboardingCompleted(bool value) async {
    final data = await _readAll();
    data[_onboardingKey] = value;
    await _writeAll(data);
  }

  Future<bool> isModeSelectedForUser(String uid) async {
    final data = await _readAll();
    return data['$_modeSelectedPrefix$uid'] == true;
  }

  Future<void> setModeSelectedForUser(String uid, bool value) async {
    final data = await _readAll();
    data['$_modeSelectedPrefix$uid'] = value;
    await _writeAll(data);
  }

  Future<List<String>> getRecentSearches(String uid) async {
    final data = await _readAll();
    final raw = data['$_recentSearchesPrefix$uid'];
    if (raw is List) {
      return raw.whereType<String>().toList();
    }
    return const [];
  }

  Future<List<String>> saveRecentSearch(String uid, String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return getRecentSearches(uid);
    final current = List<String>.from(await getRecentSearches(uid));
    current.removeWhere((item) => item.toLowerCase() == trimmed.toLowerCase());
    current.insert(0, trimmed);
    final capped = current.take(8).toList();
    final data = await _readAll();
    data['$_recentSearchesPrefix$uid'] = capped;
    await _writeAll(data);
    return capped;
  }

  Future<void> clearRecentSearches(String uid) async {
    final data = await _readAll();
    data.remove('$_recentSearchesPrefix$uid');
    await _writeAll(data);
  }
}
