import 'package:flutter_test/flutter_test.dart';
import 'package:mehru/core/utils/validators.dart';
import 'package:mehru/models/account_mode.dart';

void main() {
  group('Validators - Pakistani phone', () {
    test('accepts standard 03XX and +923XX formats', () {
      expect(Validators.validatePakistaniPhone('03001234567'), isNull);
      expect(Validators.validatePakistaniPhone('0300-1234567'), isNull);
      expect(Validators.validatePakistaniPhone('+92 300 1234567'), isNull);
      expect(Validators.validatePakistaniPhone('923211234567'), isNull);
      expect(Validators.validatePakistaniPhone('00923331234567'), isNull);
    });

    test('rejects invalid phone numbers', () {
      expect(Validators.validatePakistaniPhone(''), isNotNull);
      expect(Validators.validatePakistaniPhone('0211234567'), isNotNull);
      expect(Validators.validatePakistaniPhone('0300123'), isNotNull);
    });

    test('normalizes valid formats to +923XXXXXXXXX', () {
      expect(
        Validators.normalizePakistaniPhone('0300 123-4567'),
        '+923001234567',
      );
      expect(
        Validators.normalizePakistaniPhone('00923211234567'),
        '+923211234567',
      );
      expect(
        Validators.normalizePakistaniPhone('923331234567'),
        '+923331234567',
      );
    });
  });

  group('Validators - Email & Password', () {
    test('validates emails', () {
      expect(Validators.validateEmail('areeba@mehru.pk'), isNull);
      expect(Validators.validateEmail('invalid-email'), isNotNull);
      expect(Validators.validateEmail(''), isNotNull);
    });

    test('enforces password length and letter+number mix', () {
      expect(Validators.validatePassword('Mehru2026'), isNull);
      expect(Validators.validatePassword('short1'), isNotNull);
      expect(Validators.validatePassword('onlyletters'), isNotNull);
      expect(Validators.validatePassword('12345678'), isNotNull);
    });

    test('confirms matching passwords', () {
      expect(Validators.validateConfirmPassword('Mehru2026', 'Mehru2026'), isNull);
      expect(Validators.validateConfirmPassword('Other2026', 'Mehru2026'), isNotNull);
    });
  });

  group('AccountMode', () {
    test('defaults to customer for unknown values', () {
      expect(AccountMode.fromString('customer'), AccountMode.customer);
      expect(AccountMode.fromString('lender'), AccountMode.lender);
      expect(AccountMode.fromString(null), AccountMode.customer);
      expect(AccountMode.fromString('unknown'), AccountMode.customer);
    });
  });
}
