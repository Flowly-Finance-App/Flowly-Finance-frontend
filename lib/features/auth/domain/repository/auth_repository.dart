import '../entities/auth_session_entity.dart';
import '../entities/user_entity.dart';

abstract class AuthRepository {
  Future<void> sendEmailOtp({
    required String email,
    String purpose = 'registration',
  });

  Future<void> verifyEmailOtp({
    required String email,
    required String otp,
    String purpose = 'registration',
  });

  Future<AuthSessionEntity> login({
    required String email,
    String? password,
    String? mpin,
  });

  Future<AuthSessionEntity> loginWithPassword({
    required String email,
    required String password,
  });

  Future<AuthSessionEntity> loginWithMpin({
    String? email,
    String? phone,
    required String mpin,
  });

  Future<AuthSessionEntity> register({
    required String name,
    required String email,
    required String phone,
    required String password,
    required String otp,
  });

  Future<AuthSessionEntity> generateMpin({
    required String email,
    String? phone,
    required String otp,
    required String mpin,
  });

  Future<void> resetMpin({
    required String email,
    required String otp,
    required String newMpin,
  });

  Future<void> resetPassword({
    required String email,
    required String otp,
    required String newPassword,
  });

  Future<AuthSessionEntity> googleLogin({
    required String idToken,
    String? email,
    String? name,
    String? googleId,
    String? phone,
  });

  Future<UserEntity> getMe({bool skipSessionExpiry = false});
}
