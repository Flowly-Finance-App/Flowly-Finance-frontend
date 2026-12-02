import 'package:flutter_test/flutter_test.dart';
import 'package:flowly_finance_app/features/auth/domain/entities/user_entity.dart';
import 'package:flowly_finance_app/features/auth/domain/entities/auth_session_entity.dart';

void main() {
  group('Auth Entities and Validation Tests', () {
    test('UserEntity fromJson parses user and account data correctly', () {
      final json = {
        'id': 'usr_123',
        'name': 'Ajith Rajesh',
        'email': 'ajith@example.com',
        'phone': '9876543210',
        'role': 'customer',
        'kycStatus': 'verified',
        'isEmailVerified': true,
        'isMpinSet': true,
      };

      final user = UserEntity.fromJson(json);

      expect(user.id, 'usr_123');
      expect(user.name, 'Ajith Rajesh');
      expect(user.email, 'ajith@example.com');
      expect(user.phone, '9876543210');
      expect(user.role, 'customer');
      expect(user.kycStatus, 'verified');
      expect(user.isEmailVerified, true);
      expect(user.isMpinSet, true);
    });

    test('AuthSessionEntity parses authentication token and user', () {
      final json = {
        'token': 'jwt_mock_token_abc',
        'user': {
          'id': 'usr_456',
          'name': 'Jane Doe',
          'email': 'jane@example.com',
          'role': 'customer',
          'kycStatus': 'pending',
          'isMpinSet': false,
        },
      };

      final session = AuthSessionEntity.fromJson(json);

      expect(session.token, 'jwt_mock_token_abc');
      expect(session.user?.name, 'Jane Doe');
      expect(session.user?.kycStatus, 'pending');
      expect(session.user?.isMpinSet, false);
    });

    test('MPIN format validator enforces 4 to 6 numerical digits', () {
      final validMpins = ['1234', '56789', '999999', '0000'];
      final invalidMpins = ['123', '1234567', 'abcd', '12a4', ''];

      final mpinRegex = RegExp(r'^\d{4,6}$');

      for (final mpin in validMpins) {
        expect(mpinRegex.hasMatch(mpin), isTrue, reason: 'Expected $mpin to be valid MPIN');
      }

      for (final mpin in invalidMpins) {
        expect(mpinRegex.hasMatch(mpin), isFalse, reason: 'Expected $mpin to be invalid MPIN');
      }
    });

    test('Registration OTP validator enforces 6 numeric digits', () {
      final validOtps = ['123456', '998877', '000111'];
      final invalidOtps = ['12345', '1234567', 'abcdef', ''];

      final otpRegex = RegExp(r'^\d{6}$');

      for (final otp in validOtps) {
        expect(otpRegex.hasMatch(otp), isTrue, reason: 'Expected $otp to be valid OTP');
      }

      for (final otp in invalidOtps) {
        expect(otpRegex.hasMatch(otp), isFalse, reason: 'Expected $otp to be invalid OTP');
      }
    });
  });
}
