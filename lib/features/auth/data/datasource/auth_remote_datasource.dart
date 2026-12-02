import 'package:dio/dio.dart';
import '../../../../core/network/dio/api_client_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class AuthRemoteDataSource {
  final Dio _dio;

  AuthRemoteDataSource(this._dio);

  Future<void> sendEmailOtp({
    required String email,
    required String purpose,
  }) async {
    final response = await _dio.post(
      '/auth/otp/send',
      data: {
        'email': email.trim().toLowerCase(),
        'purpose': purpose,
      },
    );
    if (response.data is Map) {
      final data = Map<String, dynamic>.from(response.data as Map);
      if (data['emailDelivered'] == false || data['fallback'] == true) {
        final msg = (data['error'] ?? data['message'] ?? 'OTP email could not be delivered.').toString();
        throw Exception(msg);
      }
    }
  }

  Future<void> verifyEmailOtp({
    required String email,
    required String otp,
    required String purpose,
  }) async {
    final response = await _dio.post(
      '/auth/otp/verify',
      data: {
        'email': email.trim().toLowerCase(),
        'otp': otp.trim(),
        'purpose': purpose,
      },
    );
    if (response.data is Map) {
      final data = Map<String, dynamic>.from(response.data as Map);
      if (data['verified'] == false) {
        throw Exception(data['message']?.toString() ?? 'Invalid or expired OTP code.');
      }
    }
  }

  Future<Map<String, dynamic>> loginWithPassword({
    required String email,
    required String password,
  }) async {
    final response = await _dio.post(
      '/auth/user/login',
      data: {
        'email': email.trim().toLowerCase(),
        'password': password,
      },
    );
    return Map<String, dynamic>.from(response.data);
  }

  Future<Map<String, dynamic>> loginWithMpin({
    String? email,
    String? phone,
    required String mpin,
  }) async {
    final response = await _dio.post(
      '/auth/user/login',
      data: {
        if (email != null && email.isNotEmpty) 'email': email.trim().toLowerCase(),
        if (phone != null && phone.isNotEmpty) 'phone': phone.trim(),
        'mpin': mpin.trim(),
      },
    );
    return Map<String, dynamic>.from(response.data);
  }

  // Backward compatible login
  Future<Map<String, dynamic>> login({
    required String email,
    String? password,
    String? mpin,
  }) async {
    if (password != null && password.isNotEmpty) {
      return loginWithPassword(email: email, password: password);
    }
    return loginWithMpin(email: email, mpin: mpin ?? '');
  }

  Future<Map<String, dynamic>> register({
    required String name,
    required String email,
    required String phone,
    required String password,
    required String otp,
  }) async {
    final response = await _dio.post(
      '/auth/user/register',
      data: {
        'name': name.trim(),
        'fullName': name.trim(),
        'email': email.trim().toLowerCase(),
        'phone': phone.trim(),
        'password': password,
        'otp': otp.trim(),
      },
    );
    return Map<String, dynamic>.from(response.data);
  }

  Future<Map<String, dynamic>> generateMpin({
    required String email,
    String? phone,
    required String otp,
    required String mpin,
  }) async {
    final response = await _dio.post(
      '/auth/mpin/generate',
      data: {
        'email': email.trim().toLowerCase(),
        if (phone != null && phone.isNotEmpty) 'phone': phone.trim(),
        'otp': otp.trim(),
        'mpin': mpin.trim(),
      },
    );
    return Map<String, dynamic>.from(response.data);
  }

  Future<void> resetMpin({
    required String email,
    required String otp,
    required String newMpin,
  }) async {
    await _dio.post(
      '/auth/mpin/reset',
      data: {
        'email': email.trim().toLowerCase(),
        'otp': otp.trim(),
        'newMpin': newMpin.trim(),
      },
    );
  }

  Future<void> resetPassword({
    required String email,
    required String otp,
    required String newPassword,
  }) async {
    await _dio.post(
      '/auth/password/reset',
      data: {
        'email': email.trim().toLowerCase(),
        'otp': otp.trim(),
        'newPassword': newPassword,
      },
    );
  }

  Future<Map<String, dynamic>> googleLogin({
    required String idToken,
    String? email,
    String? name,
    String? googleId,
    String? phone,
  }) async {
    final response = await _dio.post(
      '/auth/google',
      data: {
        'idToken': idToken,
        'accessToken': idToken,
        if (email != null && email.isNotEmpty) 'email': email.trim().toLowerCase(),
        if (name != null && name.isNotEmpty) 'name': name.trim(),
        if (googleId != null && googleId.isNotEmpty) 'googleId': googleId.trim(),
        if (phone != null && phone.isNotEmpty) 'phone': phone.trim(),
      },
    );
    return Map<String, dynamic>.from(response.data);
  }

  Future<Map<String, dynamic>> getMe({bool skipSessionExpiry = false}) async {
    final response = await _dio.get(
      '/auth/me',
      options: skipSessionExpiry ? Options(extra: {'skipSessionExpiry': true}) : null,
    );
    return Map<String, dynamic>.from(response.data);
  }
}

final authRemoteDataSourceProvider = Provider<AuthRemoteDataSource>((ref) {
  final dio = ref.watch(dioProvider);
  return AuthRemoteDataSource(dio);
});
