import 'package:flutter/foundation.dart';
import '../core/utils/error_mapper.dart';
import '../models/style_preferences.dart';
import '../models/user_measurements.dart';
import '../repositories/user_repository.dart';

/// Manages private customer style preferences, AI personalisation consent,
/// and private body/garment measurements.
class ProfileProvider extends ChangeNotifier {
  ProfileProvider({UserRepository? userRepository})
      : _userRepository = userRepository ?? UserRepository();

  final UserRepository _userRepository;

  StylePreferences? _stylePreferences;
  UserMeasurements? _measurements;
  bool _isLoading = false;
  String? _errorMessage;
  String? _infoMessage;

  StylePreferences? get stylePreferences => _stylePreferences;
  UserMeasurements? get measurements => _measurements;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  String? get infoMessage => _infoMessage;

  void clearMessages() {
    if (_errorMessage != null || _infoMessage != null) {
      _errorMessage = null;
      _infoMessage = null;
      notifyListeners();
    }
  }

  Future<void> loadAll(String uid) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final results = await Future.wait([
        _userRepository.fetchStylePreferences(uid),
        _userRepository.fetchMeasurements(uid),
      ]);
      _stylePreferences = results[0] as StylePreferences?;
      _measurements = results[1] as UserMeasurements?;
    } catch (e) {
      _errorMessage = ErrorMapper.mapAuthError(e);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> saveStylePreferences(
    String uid,
    StylePreferences preferences,
  ) async {
    clearMessages();
    _isLoading = true;
    notifyListeners();
    try {
      await _userRepository.saveStylePreferences(uid, preferences);
      _stylePreferences = preferences;
      _infoMessage = 'Style preferences saved.';
      return true;
    } catch (e) {
      _errorMessage = ErrorMapper.mapAuthError(e);
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> setGulConsent(String uid, bool consent) async {
    final current = _stylePreferences ?? const StylePreferences();
    return saveStylePreferences(uid, current.copyWith(gulConsent: consent));
  }

  Future<bool> resetStylePreferences(String uid) async {
    clearMessages();
    _isLoading = true;
    notifyListeners();
    try {
      await _userRepository.resetStylePreferences(uid);
      _stylePreferences = null;
      _infoMessage = 'Style preferences reset.';
      return true;
    } catch (e) {
      _errorMessage = ErrorMapper.mapAuthError(e);
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> saveMeasurements(
    String uid,
    UserMeasurements measurements,
  ) async {
    clearMessages();
    _isLoading = true;
    notifyListeners();
    try {
      await _userRepository.saveMeasurements(uid, measurements);
      _measurements = measurements;
      _infoMessage = 'Measurements saved privately.';
      return true;
    } catch (e) {
      _errorMessage = ErrorMapper.mapAuthError(e);
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> deleteMeasurements(String uid) async {
    clearMessages();
    _isLoading = true;
    notifyListeners();
    try {
      await _userRepository.deleteMeasurements(uid);
      _measurements = null;
      _infoMessage = 'Measurements deleted.';
      return true;
    } catch (e) {
      _errorMessage = ErrorMapper.mapAuthError(e);
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void resetLocalState() {
    _stylePreferences = null;
    _measurements = null;
    _errorMessage = null;
    _infoMessage = null;
    notifyListeners();
  }
}
