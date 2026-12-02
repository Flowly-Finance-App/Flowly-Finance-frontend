import 'package:dio/dio.dart';
import 'package:flowly_finance_app/core/network/dio/api_client_provider.dart';
import 'package:flowly_finance_app/core/utils/json_utils.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Raw calls for the customer's notifications:
///   GET    /notifications/my?page=&limit=&unreadOnly=&type=
///   PUT    /notifications/:id/read
///   PUT    /notifications/mark-all-read
///   DELETE /notifications/:id
///   POST   /notifications/:id/report
class NotificationsRemoteDataSource {
  final Dio _dio;
  NotificationsRemoteDataSource(this._dio);

  String _enc(String value) => Uri.encodeComponent(value);

  Future<Map<String, dynamic>> fetchMy({
    int page = 1,
    int limit = 20,
    bool unreadOnly = false,
    String? type,
  }) async {
    final query = <String, dynamic>{
      'page': page,
      'limit': limit,
      if (unreadOnly) 'unreadOnly': 'true',
      if (type != null && type.trim().isNotEmpty) 'type': type.trim(),
    };
    final response = await _dio.get(
      '/notifications/my',
      queryParameters: query,
    );
    final data = response.data;
    if (data is Map) return Map<String, dynamic>.from(data);
    if (data is List) return {'notifications': data};
    return <String, dynamic>{};
  }

  Future<Map<String, dynamic>> markRead(String id) async {
    final response = await _dio.put('/notifications/${_enc(id)}/read');
    return asMap(response.data);
  }

  Future<Map<String, dynamic>> markAllRead() async {
    final response = await _dio.put('/notifications/mark-all-read');
    return asMap(response.data);
  }

  Future<Map<String, dynamic>> delete(String id) async {
    final response = await _dio.delete('/notifications/${_enc(id)}');
    return asMap(response.data);
  }

  Future<Map<String, dynamic>> reportNotification({
    required String notificationId,
    required String reason,
  }) async {
    final response = await _dio.post(
      '/notifications/${_enc(notificationId)}/report',
      data: {'reason': reason},
    );
    return asMap(response.data);
  }
}

final notificationsRemoteDataSourceProvider =
    Provider<NotificationsRemoteDataSource>((ref) {
  return NotificationsRemoteDataSource(ref.watch(dioProvider));
});