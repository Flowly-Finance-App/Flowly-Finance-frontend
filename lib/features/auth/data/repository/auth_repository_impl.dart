import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/auth_session_entity.dart';
import '../../domain/entities/user_entity.dart';
import '../../domain/repository/auth_repository.dart';
import '../datasource/auth_remote_datasource.dart';

class AuthRepositoryImpl implements AuthRepository {
  final AuthRemoteDataSource _remote;

  AuthRepositoryImpl(this._remote);

  @override
  Future<void> sendEmailOtp({
    required String email,
    String purpose = 'registration',
  }) {
    return _remote.sendEmailOtp(email: email, purpose: purpose);
  }

  @override
  Future<void> verifyEmailOtp({
    required String email,
    required String otp,
    String purpose = 'registration',
  }) {
    return _remote.verifyEmailOtp(email: email, otp: otp, purpose: purpose);
  }

  @override
  Future<AuthSessionEntity> login({
    required String email,
    String? password,
    String? mpin,
  }) async {
    final json = await _remote.login(email: email, password: password, mpin: mpin);
    return AuthSessionEntity.fromJson(json);
  }

  @override
  Future<AuthSessionEntity> loginWithPassword({
    required String email,
    required String password,
  }) async {
    final json = await _remote.loginWithPassword(email: email, password: password);
    return AuthSessionEntity.fromJson(json);
  }

  @override
  Future<AuthSessionEntity> loginWithMpin({
    String? email,
    String? phone,
    required String mpin,
  }) async {
    final json = await _remote.loginWithMpin(email: email, phone: phone, mpin: mpin);
    return AuthSessionEntity.fromJson(json);
  }

  @override
  Future<AuthSessionEntity> register({
    required String name,
    required String email,
    required String phone,
    required String password,
    required String otp,
  }) async {
    final json = await _remote.register(
      name: name,
      email: email,
      phone: phone,
      password: password,
      otp: otp,
    );
    return AuthSessionEntity.fromJson(json);
  }

  @override
  Future<AuthSessionEntity> generateMpin({
    required String email,
    String? phone,
    required String otp,
    required String mpin,
  }) async {
    final json = await _remote.generateMpin(
      email: email,
      phone: phone,
      otp: otp,
      mpin: mpin,
    );
    return AuthSessionEntity.fromJson(json);
  }

  @override
  Future<void> resetMpin({
    required String email,
    required String otp,
    required String newMpin,
  }) async {
    await _remote.resetMpin(email: email, otp: otp, newMpin: newMpin);
  }

  @override
  Future<void> resetPassword({
    required String email,
    required String otp,
    required String newPassword,
  }) async {
    await _remote.resetPassword(email: email, otp: otp, newPassword: newPassword);
  }

  @override
  Future<AuthSessionEntity> googleLogin({
    required String idToken,
    String? email,
    String? name,
    String? googleId,
    String? phone,
  }) async {
    final json = await _remote.googleLogin(
      idToken: idToken,
      email: email,
      name: name,
      googleId: googleId,
      phone: phone,
    );
    return AuthSessionEntity.fromJson(json);
  }

  @override
  Future<UserEntity> getMe({bool skipSessionExpiry = false}) async {
    final json = await _remote.getMe(skipSessionExpiry: skipSessionExpiry);
    final userJson = json['user'];
    final accountJson = json['account'] is Map ? Map<String, dynamic>.from(json['account']) : null;
    return UserEntity.fromJson(
      userJson is Map ? Map<String, dynamic>.from(userJson) : json,
      accountJson,
    );
  }
}

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final remote = ref.watch(authRemoteDataSourceProvider);
  return AuthRepositoryImpl(remote);
});
