import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../core/constants/app_constants.dart';
import '../core/utils/error_mapper.dart';
import '../models/account_mode.dart';
import '../models/user_profile.dart';
import '../repositories/auth_repository.dart';
import '../repositories/user_repository.dart';
import '../services/local_storage_service.dart';

enum AuthFlowState {
  initializing,
  unauthenticated,
  needsEmailVerification,
  needsProfileCompletion,
  needsModeSelection,
  authenticated,
}

/// Central MVVM ViewModel for authentication, email verification,
/// profile completion, and account mode selection.
class AuthProvider extends ChangeNotifier {
  AuthProvider({
    required this.firebaseReady,
    AuthRepository? authRepository,
    UserRepository? userRepository,
    LocalStorageService? localStorageService,
  }) : _authRepository = authRepository ?? AuthRepository(),
       _userRepository = userRepository ?? UserRepository(),
       _localStorage = localStorageService ?? LocalStorageService() {
    _init();
  }

  final bool firebaseReady;
  final AuthRepository _authRepository;
  final UserRepository _userRepository;
  final LocalStorageService _localStorage;

  StreamSubscription<User?>? _authSub;
  Timer? _cooldownTimer;

  AuthFlowState _flowState = AuthFlowState.initializing;
  User? _firebaseUser;
  UserProfile? _userProfile;
  bool _isLoading = false;
  String? _errorMessage;
  String? _infoMessage;
  int _resendCooldownSeconds = 0;
  bool _pendingLenderOnboarding = false;
  bool _pendingStyleQuestionnaire = false;

  AuthFlowState get flowState => _flowState;
  User? get firebaseUser => _firebaseUser;
  UserProfile? get userProfile => _userProfile;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  String? get infoMessage => _infoMessage;
  int get resendCooldownSeconds => _resendCooldownSeconds;
  bool get canResendVerification => _resendCooldownSeconds == 0 && !_isLoading;
  bool get pendingLenderOnboarding => _pendingLenderOnboarding;
  bool get pendingStyleQuestionnaire => _pendingStyleQuestionnaire;

  void consumePendingLenderOnboarding() {
    _pendingLenderOnboarding = false;
  }

  void consumePendingStyleQuestionnaire() {
    _pendingStyleQuestionnaire = false;
  }

  void _init() {
    if (!firebaseReady) {
      _flowState = AuthFlowState.unauthenticated;
      notifyListeners();
      return;
    }

    _authSub = _authRepository.authStateChanges.listen(
      (user) {
        _handleAuthStateChanged(user);
      },
      onError: (Object error) {
        _errorMessage = ErrorMapper.mapAuthError(error);
        _flowState = AuthFlowState.unauthenticated;
        notifyListeners();
      },
    );
  }

  Future<void> _handleAuthStateChanged(User? user) async {
    _firebaseUser = user;
    if (user == null) {
      _userProfile = null;
      _flowState = AuthFlowState.unauthenticated;
      notifyListeners();
      return;
    }

    await _syncUserState(user);
  }

  Future<void> _syncUserState(
    User user, {
    bool promptModeAfterProfile = false,
  }) async {
    if (!user.emailVerified) {
      _flowState = AuthFlowState.needsEmailVerification;
      notifyListeners();
      return;
    }

    try {
      var profile = await _userRepository.fetchProfile(user.uid);
      if (profile == null) {
        // Recover gracefully if registration was interrupted before Firestore doc creation.
        await _userRepository.createInitialProfile(
          uid: user.uid,
          fullName: user.displayName ?? '',
          email: user.email ?? '',
          termsAcceptedAt: DateTime.now(),
        );
        profile = await _userRepository.fetchProfile(user.uid);
      }

      _userProfile = profile;
      if (profile == null || !profile.profileCompleted) {
        _flowState = AuthFlowState.needsProfileCompletion;
      } else {
        final modeAlreadySelected = await _localStorage.isModeSelectedForUser(
          user.uid,
        );
        if (promptModeAfterProfile || !modeAlreadySelected) {
          _flowState = AuthFlowState.needsModeSelection;
        } else {
          _flowState = AuthFlowState.authenticated;
        }
      }
    } catch (e) {
      _errorMessage = ErrorMapper.mapAuthError(e);
      // Keep user in profile completion if Firestore fetch failed so they can retry.
      _flowState = AuthFlowState.needsProfileCompletion;
    }
    notifyListeners();
  }

  void clearMessages() {
    if (_errorMessage != null || _infoMessage != null) {
      _errorMessage = null;
      _infoMessage = null;
      notifyListeners();
    }
  }

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  void _startResendCooldown() {
    _cooldownTimer?.cancel();
    _resendCooldownSeconds = AppConstants.verificationResendCooldownSeconds;
    notifyListeners();

    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_resendCooldownSeconds <= 1) {
        timer.cancel();
        _resendCooldownSeconds = 0;
      } else {
        _resendCooldownSeconds--;
      }
      notifyListeners();
    });
  }

  Future<bool> register({
    required String fullName,
    required String email,
    required String password,
    required String paymentPlatform,
    required String paymentNumber,
  }) async {
    if (!firebaseReady) {
      _errorMessage = 'Firebase is not configured yet. Run flutterfire configure to connect project mehru-c8794.';
      notifyListeners();
      return false;
    }

    clearMessages();
    _setLoading(true);
    try {
      final credential = await _authRepository.register(
        email: email,
        password: password,
        fullName: fullName,
      );
      final user = credential.user;
      if (user != null) {
        await _userRepository.createInitialProfile(
          uid: user.uid,
          fullName: fullName,
          email: email,
          termsAcceptedAt: DateTime.now(),
          paymentAccount: (platform: paymentPlatform, number: paymentNumber),
        );
        _firebaseUser = user;
        _startResendCooldown();
        _flowState = AuthFlowState.needsEmailVerification;
      }
      return true;
    } catch (e) {
      _errorMessage = ErrorMapper.mapAuthError(e);
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> signIn({required String email, required String password}) async {
    if (!firebaseReady) {
      _errorMessage = 'Firebase is not configured yet. Run flutterfire configure to connect project mehru-c8794.';
      notifyListeners();
      return false;
    }

    clearMessages();
    _setLoading(true);
    try {
      final credential = await _authRepository.signIn(
        email: email,
        password: password,
      );
      final user = credential.user;
      if (user != null) {
        _firebaseUser = user;
        await _syncUserState(user);
      }
      return true;
    } catch (e) {
      _errorMessage = ErrorMapper.mapAuthError(e);
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> sendPasswordReset(String email) async {
    if (!firebaseReady) {
      _errorMessage = 'Firebase is not configured yet. Run flutterfire configure to connect project mehru-c8794.';
      notifyListeners();
      return false;
    }

    clearMessages();
    _setLoading(true);
    try {
      await _authRepository.sendPasswordResetEmail(email);
      _infoMessage =
          'Password reset link sent to ${email.trim()}. Check your inbox and spam folder.';
      return true;
    } catch (e) {
      _errorMessage = ErrorMapper.mapAuthError(e);
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<void> resendVerificationEmail() async {
    if (!firebaseReady || !canResendVerification) return;
    clearMessages();
    _setLoading(true);
    try {
      await _authRepository.resendVerificationEmail();
      _infoMessage = 'Verification email sent. Please check your inbox.';
      _startResendCooldown();
    } catch (e) {
      _errorMessage = ErrorMapper.mapAuthError(e);
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> checkVerificationStatus() async {
    if (!firebaseReady) return false;
    clearMessages();
    _setLoading(true);
    try {
      final verified = await _authRepository.checkEmailVerified();
      final user = _authRepository.currentUser;
      _firebaseUser = user;
      if (verified && user != null) {
        await _syncUserState(user);
        return true;
      } else {
        _infoMessage = 'Email is not verified yet. Open the verification link in your inbox, then tap Check status again.';
        return false;
      }
    } catch (e) {
      _errorMessage = ErrorMapper.mapAuthError(e);
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> completeProfile({
    required String fullName,
    required String phoneNumber,
    required String city,
  }) async {
    final user = _firebaseUser ?? _authRepository.currentUser;
    if (user == null) {
      _errorMessage = 'Your session expired. Please sign in again.';
      notifyListeners();
      return false;
    }

    clearMessages();
    _setLoading(true);
    try {
      await _userRepository.completeProfile(
        uid: user.uid,
        fullName: fullName,
        phoneNumber: phoneNumber,
        city: city,
      );
      _userProfile = await _userRepository.fetchProfile(user.uid);
      _flowState = AuthFlowState.needsModeSelection;
      return true;
    } catch (e) {
      _errorMessage = ErrorMapper.mapAuthError(e);
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> selectAccountMode(AccountMode mode) async {
    final user = _firebaseUser ?? _authRepository.currentUser;
    if (user == null) {
      _errorMessage = 'Your session expired. Please sign in again.';
      notifyListeners();
      return false;
    }

    clearMessages();
    _setLoading(true);
    try {
      // Never persist activeMode='lender' before lender registration is complete.
      final effectiveMode =
          (mode == AccountMode.lender &&
              !(_userProfile?.lenderEnabled ?? false))
          ? AccountMode.customer
          : mode;
      _pendingLenderOnboarding =
          mode == AccountMode.lender && !(_userProfile?.lenderEnabled ?? false);
      _pendingStyleQuestionnaire = !_pendingLenderOnboarding;

      await _userRepository.setAccountMode(uid: user.uid, mode: effectiveMode);
      await _localStorage.setModeSelectedForUser(user.uid, true);
      _userProfile = await _userRepository.fetchProfile(user.uid);
      _flowState = AuthFlowState.authenticated;
      return true;
    } catch (e) {
      _errorMessage = ErrorMapper.mapAuthError(e);
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> updatePersonalProfile({
    required String fullName,
    required String phoneNumber,
    required String city,
    String? profilePhotoUrl,
  }) async {
    final user = _firebaseUser ?? _authRepository.currentUser;
    if (user == null) {
      _errorMessage = 'Your session expired. Please sign in again.';
      notifyListeners();
      return false;
    }

    clearMessages();
    _setLoading(true);
    try {
      await _userRepository.updatePersonalProfile(
        uid: user.uid,
        fullName: fullName,
        phoneNumber: phoneNumber,
        city: city,
        profilePhotoUrl: profilePhotoUrl,
      );
      await user.updateDisplayName(fullName.trim());
      _userProfile = await _userRepository.fetchProfile(user.uid);
      _infoMessage = 'Profile updated.';
      return true;
    } catch (e) {
      _errorMessage = ErrorMapper.mapAuthError(e);
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    if (!firebaseReady) {
      _errorMessage = 'Firebase is not configured yet.';
      notifyListeners();
      return false;
    }

    clearMessages();
    _setLoading(true);
    try {
      await _authRepository.changePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
      _infoMessage = 'Password updated successfully.';
      return true;
    } catch (e) {
      _errorMessage = ErrorMapper.mapAuthError(e);
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> switchActiveMode(AccountMode targetMode) async {
    final user = _firebaseUser ?? _authRepository.currentUser;
    if (user == null) return false;

    if (targetMode == AccountMode.lender &&
        !(_userProfile?.lenderEnabled ?? false)) {
      return false;
    }

    clearMessages();
    _setLoading(true);
    try {
      await _userRepository.setAccountMode(uid: user.uid, mode: targetMode);
      _userProfile = await _userRepository.fetchProfile(user.uid);
      return true;
    } catch (e) {
      _errorMessage = ErrorMapper.mapAuthError(e);
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<void> refreshUserProfile() async {
    final user = _firebaseUser ?? _authRepository.currentUser;
    if (user == null || !firebaseReady) return;
    try {
      _userProfile = await _userRepository.fetchProfile(user.uid);
      notifyListeners();
    } catch (e) {
      _errorMessage = ErrorMapper.mapAuthError(e);
      notifyListeners();
    }
  }

  Future<void> signOut() async {
    clearMessages();
    if (!firebaseReady) {
      _flowState = AuthFlowState.unauthenticated;
      notifyListeners();
      return;
    }
    _setLoading(true);
    try {
      await _authRepository.signOut();
      _userProfile = null;
      _firebaseUser = null;
      _flowState = AuthFlowState.unauthenticated;
    } catch (e) {
      _errorMessage = ErrorMapper.mapAuthError(e);
    } finally {
      _setLoading(false);
    }
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _cooldownTimer?.cancel();
    super.dispose();
  }
}
