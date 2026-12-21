import 'package:firebase_auth/firebase_auth.dart';

/// Maps FirebaseAuth and Firestore exceptions to user-friendly messages.
class ErrorMapper {
  ErrorMapper._();

  static String mapAuthError(Object error) {
    if (error is FirebaseAuthException) {
      switch (error.code) {
        case 'email-already-in-use':
          return 'An account with this email already exists. Try signing in instead.';
        case 'invalid-email':
          return 'Please enter a valid email address.';
        case 'weak-password':
          return 'Your password is too weak. Use at least 8 characters with letters and numbers.';
        case 'user-not-found':
        case 'wrong-password':
        case 'invalid-credential':
          return 'Incorrect email or password. Please check your details and try again.';
        case 'user-disabled':
          return 'This account has been disabled. Contact support@mehru.pk for help.';
        case 'too-many-requests':
          return 'Too many attempts. Please wait a moment before trying again.';
        case 'network-request-failed':
          return 'Network error. Please check your internet connection and try again.';
        case 'requires-recent-login':
          return 'For your security, please sign in again to continue.';
        case 'operation-not-allowed':
          return 'Email/password sign-in is not enabled in Firebase Authentication.';
        default:
          return error.message ?? 'Authentication failed. Please try again.';
      }
    }
    if (error is FirebaseException) {
      if (error.code == 'unavailable' || error.code == 'network-request-failed') {
        return 'Unable to reach Mehru servers. Check your connection and try again.';
      }
      if (error.code == 'permission-denied') {
        return 'Permission denied while accessing your profile. Check Firestore security rules.';
      }
      return error.message ?? 'A server error occurred. Please try again.';
    }
    return error.toString().replaceFirst('Exception: ', '');
  }
}
