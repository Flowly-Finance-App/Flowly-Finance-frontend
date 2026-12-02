import 'package:dio/dio.dart';
import 'package:flowly_finance_app/core/network/dio/api_client_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../kyc_api_error.dart';

class VideoKycRemoteDataSource {
  final Dio _dio;

  VideoKycRemoteDataSource(this._dio);

  /// GET /api/video-kyc/my-session -> { success, data: {...} | null }
  Future<Map<String, dynamic>> getMySession() {
    return guardKycApi(() async {
      final response = await _dio.get('/video-kyc/my-session');
      return _toMap(response.data);
    });
  }

  /// GET /api/video-kyc/sessions/:id -> { success, data: {...} }
  Future<Map<String, dynamic>> getSession(String sessionId) {
    return guardKycApi(() async {
      final response = await _dio.get(
        '/video-kyc/sessions/${_validateId(sessionId)}',
      );
      return _toMap(response.data);
    });
  }

  /// POST /api/video-kyc/sessions/:id/join -> { role, iceServers, session }
  /// Returns HTTP 409 (with a message) when the call window is not open yet.
  Future<Map<String, dynamic>> joinSession(String sessionId) {
    return guardKycApi(() async {
      final response = await _dio.post(
        '/video-kyc/sessions/${_validateId(sessionId)}/join',
      );
      return _toMap(response.data);
    });
  }

  /// POST /api/video-kyc/sessions/:id/consent  body { given }
  Future<Map<String, dynamic>> submitConsent({
    required String sessionId,
    required bool given,
  }) {
    return guardKycApi(() async {
      final response = await _dio.post(
        '/video-kyc/sessions/${_validateId(sessionId)}/consent',
        data: {'given': given},
      );
      return _toMap(response.data);
    });
  }

  Map<String, dynamic> _toMap(dynamic data) {
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return Map<String, dynamic>.from(data);
    throw const FormatException('Invalid Video KYC API response');
  }

  String _validateId(String id) {
    final value = id.trim();
    if (value.isEmpty || value.contains('/')) {
      throw ArgumentError('Invalid Video KYC session ID');
    }
    return value;
  }
}

final videoKycRemoteDataSourceProvider =
    Provider<VideoKycRemoteDataSource>((ref) {
  final dio = ref.watch(dioProvider);
  return VideoKycRemoteDataSource(dio);
});
