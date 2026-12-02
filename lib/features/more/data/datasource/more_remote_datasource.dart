import 'package:dio/dio.dart';
import 'package:flowly_finance_app/core/network/dio/api_client_provider.dart';
import 'package:flowly_finance_app/core/network/dio/request_options.dart';
import 'package:flowly_finance_app/core/utils/json_utils.dart';
import 'package:flowly_finance_app/core/utils/multipart_utils.dart';
import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Raw calls behind the More page:
///   Profile  GET /auth/me, PUT /auth/profile,
///            POST|DELETE /auth/profile/avatar
///   Support  GET|POST /support-tickets, GET /support-tickets/my/:id,
///            POST /support-tickets/my/:id/reply
///
/// Request bodies are built ONLY in this file.
class MoreRemoteDataSource {
  final Dio _dio;

  MoreRemoteDataSource(this._dio);

  String _enc(String value) => Uri.encodeComponent(value);

  Future<void> logout() async {
    await _dio.post('/auth/logout');
  }

  // ---------- Profile ----------

  Future<Map<String, dynamic>> fetchProfile() async {
    final response = await _dio.get('/auth/me');
    return asMap(response.data);
  }

  Future<String> updateProfile({
    required String name,
    required String phone,
  }) async {
    final response = await _dio.put(
      '/auth/profile',
      data: {'name': name, 'fullName': name, 'phone': phone},
    );
    return _message(response.data, 'Profile updated.');
  }

  /// The photo goes up as multipart field "avatar" (the route is
  /// /auth/profile/avatar). If the backend names the field differently, this
  /// is the one line to change.
  Future<String> uploadAvatar(String filePath) async {
    final file = await toMultipartFile(filePath, label: 'avatar');
    final response = await _dio.post(
      '/auth/profile/avatar',
      data: FormData.fromMap({'avatar': file}),
      options: noReplayOptions(),
    );
    return _message(response.data, 'Profile photo updated.');
  }

  Future<String> deleteAvatar() async {
    final response = await _dio.delete('/auth/profile/avatar');
    return _message(response.data, 'Profile photo removed.');
  }

  // ---------- Support tickets ----------

  Future<List<dynamic>> fetchMyTickets() async {
    final response = await _dio.get('/support-tickets/my');
    return extractList(response.data, const ['tickets', 'data']);
  }

  Future<Map<String, dynamic>> fetchMyTicket(String id) async {
    final response = await _dio.get('/support-tickets/my/${_enc(id)}');
    final map = asMap(response.data);
    for (final key in const ['ticket', 'data']) {
      final inner = map[key];
      if (inner is Map) return Map<String, dynamic>.from(inner);
    }
    return map;
  }

  Future<String> createTicket({
    required String subject,
    required String message,
  }) async {
    // The text goes under both names a ticket API usually reads.
    final body = {'subject': subject, 'message': message, 'description': message};
    if (kDebugMode) debugPrint('[Support] POST /support-tickets body=$body');
    try {
      final response = await _dio.post(
        '/support-tickets',
        data: body,
        options: noReplayOptions(),
      );
      if (kDebugMode) debugPrint('[Support] <- ${response.statusCode} ${response.data}');
      return _message(response.data, 'Your ticket has been created.');
    } on DioException catch (e) {
      if (kDebugMode) {
        debugPrint('[Support] <- ${e.response?.statusCode} ${e.response?.data}');
      }
      rethrow;
    }
  }

  Future<String> replyTicket({
    required String id,
    required String message,
  }) async {
    final body = {'message': message};
    if (kDebugMode) debugPrint('[Support] POST reply $id body=$body');
    try {
      final response = await _dio.post(
        '/support-tickets/my/${_enc(id)}/reply',
        data: body,
        options: noReplayOptions(),
      );
      if (kDebugMode) debugPrint('[Support] <- ${response.statusCode} ${response.data}');
      return _message(response.data, 'Reply sent.');
    } on DioException catch (e) {
      if (kDebugMode) {
        debugPrint('[Support] <- ${e.response?.statusCode} ${e.response?.data}');
      }
      rethrow;
    }
  }

  String _message(dynamic data, String fallback) {
    if (data is Map) {
      final msg = data['message'];
      if (msg != null && msg.toString().trim().isNotEmpty) return msg.toString();
    }
    return fallback;
  }
}

final moreRemoteDataSourceProvider = Provider<MoreRemoteDataSource>((ref) {
  final dio = ref.watch(dioProvider);
  return MoreRemoteDataSource(dio);
});