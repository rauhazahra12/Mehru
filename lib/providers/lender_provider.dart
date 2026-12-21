import 'package:flutter/foundation.dart';
import '../core/utils/error_mapper.dart';
import '../models/lender_profile.dart';
import '../repositories/user_repository.dart';

/// Manages lender registration, public storefront profile, and restricted
/// private collection/contact details.
class LenderProvider extends ChangeNotifier {
  LenderProvider({UserRepository? userRepository})
      : _userRepository = userRepository ?? UserRepository();

  final UserRepository _userRepository;

  LenderProfile? _lenderProfile;
  LenderPrivateContact? _privateContact;
  bool _isLoading = false;
  String? _errorMessage;
  String? _infoMessage;

  LenderProfile? get lenderProfile => _lenderProfile;
  LenderPrivateContact? get privateContact => _privateContact;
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

  Future<void> loadLenderData(String uid) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final results = await Future.wait([
        _userRepository.fetchLenderProfile(uid),
        _userRepository.fetchLenderPrivateContact(uid),
      ]);
      _lenderProfile = results[0] as LenderProfile?;
      _privateContact = results[1] as LenderPrivateContact?;
    } catch (e) {
      _errorMessage = ErrorMapper.mapAuthError(e);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> registerLender({
    required LenderProfile profile,
    required LenderPrivateContact privateContact,
  }) async {
    clearMessages();
    _isLoading = true;
    notifyListeners();
    try {
      await _userRepository.registerLender(
        profile: profile,
        privateContact: privateContact,
      );
      _lenderProfile = await _userRepository.fetchLenderProfile(profile.uid);
      _privateContact =
          await _userRepository.fetchLenderPrivateContact(profile.uid);
      _infoMessage = 'Lender storefront activated.';
      return true;
    } catch (e) {
      _errorMessage = ErrorMapper.mapAuthError(e);
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> updateStorefront({
    required LenderProfile profile,
    required LenderPrivateContact privateContact,
  }) async {
    clearMessages();
    _isLoading = true;
    notifyListeners();
    try {
      await _userRepository.updateLenderStorefront(
        profile: profile,
        privateContact: privateContact,
      );
      _lenderProfile = await _userRepository.fetchLenderProfile(profile.uid);
      _privateContact =
          await _userRepository.fetchLenderPrivateContact(profile.uid);
      _infoMessage = 'Storefront updated.';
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
    _lenderProfile = null;
    _privateContact = null;
    _errorMessage = null;
    _infoMessage = null;
    notifyListeners();
  }
}
