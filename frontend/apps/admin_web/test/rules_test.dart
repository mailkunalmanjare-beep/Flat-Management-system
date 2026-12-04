import 'package:admin_web/router.dart';
import 'package:admin_web/validators.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Rules', () {
    test('password: ≥ 8 chars with a letter and a number', () {
      expect(Rules.password('abc12345'), isTrue);
      expect(Rules.password('abcdefgh'), isFalse);
      expect(Rules.password('12345678'), isFalse);
      expect(Rules.password('ab1'), isFalse);
    });

    test('Indian mobile is normalised to +91', () {
      expect(Rules.indianMobile('98765 43210'), '+919876543210');
      expect(Rules.indianMobile('+91 98765-43210'), '+919876543210');
      expect(Rules.indianMobile('09876543210'), '+919876543210');
      expect(Rules.indianMobile('12345 67890'), isNull);
      expect(Rules.indianMobile('98765'), isNull);
    });

    test('due day 1–28, prefixes, UPI', () {
      expect(Rules.dueDay('28'), isTrue);
      expect(Rules.dueDay('29'), isFalse);
      expect(Rules.dueDay('0'), isFalse);
      expect(Rules.prefix('INV-26'), isTrue);
      expect(Rules.prefix('inv'), isFalse);
      expect(Rules.upi(''), isTrue);
      expect(Rules.upi('asha@okaxis'), isTrue);
      expect(Rules.upi('asha'), isFalse);
    });
  });

  group('redirectFor', () {
    test('signed out users only see public pages', () {
      expect(redirectFor(SessionStatus.signedOut, false, '/'), '/login');
      expect(redirectFor(SessionStatus.signedOut, false, '/signup'), isNull);
      expect(redirectFor(SessionStatus.signedOut, false, '/onboarding'), '/login');
    });

    test('not onboarded users are held on onboarding', () {
      expect(redirectFor(SessionStatus.needsOnboarding, false, '/'), '/onboarding');
      expect(redirectFor(SessionStatus.needsMfa, false, '/'), '/mfa');
      expect(redirectFor(SessionStatus.needsMfa, false, '/mfa'), isNull);
      expect(redirectFor(SessionStatus.ready, false, '/mfa'), '/');
      expect(redirectFor(SessionStatus.needsOnboarding, false, '/onboarding'), isNull);
    });

    test('ready users leave auth pages', () {
      expect(redirectFor(SessionStatus.ready, false, '/login'), '/');
      expect(redirectFor(SessionStatus.ready, false, '/onboarding'), '/');
      expect(redirectFor(SessionStatus.ready, false, '/'), isNull);
    });

    test('password recovery wins', () {
      expect(redirectFor(SessionStatus.ready, true, '/'), '/reset-password');
      expect(redirectFor(SessionStatus.ready, true, '/reset-password'), isNull);
    });
  });
}
