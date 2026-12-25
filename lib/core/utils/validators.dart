/// Input validation and Pakistani phone normalization utilities.
class Validators {
  static String? validatePaymentPlatform(String? input) {
    final value = input?.trim() ?? '';
    return RegExp(r'^[A-Za-z][A-Za-z0-9 .-]{1,39}$').hasMatch(value)
        ? null
        : 'Enter the payment platform name.';
  }

  Validators._();

  static final RegExp _emailRegex = RegExp(
    r'^[a-zA-Z0-9._%+\-]+@[a-zA-Z0-9.\-]+\.[a-zA-Z]{2,}$',
  );

  /// Supports Pakistani mobile formats:
  /// - 03XXXXXXXXX (11 digits)
  /// - +923XXXXXXXXX (13 chars)
  /// - 923XXXXXXXXX (12 digits)
  /// - 00923XXXXXXXXX (14 digits)
  /// Allows spaces or hyphens during input.
  static final RegExp _pkPhoneRegex = RegExp(r'^(?:\+92|0092|92|0)?3[0-9]{9}$');

  static String? validateFullName(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Please enter your full name.';
    }
    if (trimmed.length < 2) {
      return 'Name must be at least 2 characters.';
    }
    if (trimmed.length > 80) {
      return 'Name must be under 80 characters.';
    }
    return null;
  }

  static String? validateEmail(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Please enter your email address.';
    }
    if (!_emailRegex.hasMatch(trimmed)) {
      return 'Please enter a valid email address.';
    }
    return null;
  }

  static String? validatePassword(String? value) {
    final raw = value ?? '';
    if (raw.isEmpty) {
      return 'Please enter a password.';
    }
    if (raw.length < 8) {
      return 'Password must be at least 8 characters.';
    }
    if (!RegExp(r'[A-Za-z]').hasMatch(raw) || !RegExp(r'[0-9]').hasMatch(raw)) {
      return 'Include at least one letter and one number.';
    }
    return null;
  }

  static String? validateLoginPassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Please enter your password.';
    }
    return null;
  }

  static String? validateConfirmPassword(String? value, String password) {
    if (value == null || value.isEmpty) {
      return 'Please confirm your password.';
    }
    if (value != password) {
      return 'Passwords do not match.';
    }
    return null;
  }

  static String? validatePakistaniPhone(String? value) {
    final cleaned = _stripPhoneFormatting(value ?? '');
    if (cleaned.isEmpty) {
      return 'Please enter your Pakistani mobile number.';
    }
    if (!_pkPhoneRegex.hasMatch(cleaned)) {
      return 'Enter a valid Pakistani mobile number (e.g. 0300 1234567 or +92 300 1234567).';
    }
    return null;
  }

  /// Normalizes a valid Pakistani mobile number to E.164 (`+923XXXXXXXXX`).
  static String normalizePakistaniPhone(String input) {
    final cleaned = _stripPhoneFormatting(input);
    if (cleaned.startsWith('+92')) {
      return cleaned;
    }
    if (cleaned.startsWith('0092')) {
      return '+${cleaned.substring(2)}';
    }
    if (cleaned.startsWith('92') && cleaned.length == 12) {
      return '+$cleaned';
    }
    if (cleaned.startsWith('0') && cleaned.length == 11) {
      return '+92${cleaned.substring(1)}';
    }
    if (cleaned.startsWith('3') && cleaned.length == 10) {
      return '+92$cleaned';
    }
    return cleaned;
  }

  static String _stripPhoneFormatting(String input) {
    return input.replaceAll(RegExp(r'[\s\-\(\)]'), '');
  }
}
