import 'package:firebase_auth/firebase_auth.dart';
import '../services/auth_service.dart';

class AuthRepository {
  AuthRepository({AuthService? authService})
      : _authService = authService ?? AuthService();

  final AuthService _authService;

  Stream<User?> get authStateChanges => _authService.authStateChanges();

  User? get currentUser => _authService.currentUser;

  Future<UserCredential> register({
    required String email,
    required String password,
    required String fullName,
  }) async {
    final credential = await _authService.registerWithEmail(
      email: email,
      password: password,
      displayName: fullName,
    );
    await _authService.sendEmailVerification();
    return credential;
  }

  Future<UserCredential> signIn({
    required String email,
    required String password,
  }) {
    return _authService.signInWithEmail(email: email, password: password);
  }

  Future<void> sendPasswordResetEmail(String email) {
    return _authService.sendPasswordResetEmail(email);
  }

  Future<void> resendVerificationEmail() {
    return _authService.sendEmailVerification();
  }

  Future<bool> checkEmailVerified() {
    return _authService.refreshEmailVerificationStatus();
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) {
    return _authService.changePassword(
      currentPassword: currentPassword,
      newPassword: newPassword,
    );
  }

  Future<void> signOut() {
    return _authService.signOut();
  }
}
