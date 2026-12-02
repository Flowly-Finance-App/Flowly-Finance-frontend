import 'package:dio/dio.dart';
import 'package:flowly_finance_app/core/network/dio/api_client_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../kyc_api_error.dart';

class KycNotificationRemoteDataSource {
  final Dio _dio;

  KycNotificationRemoteDataSource(this._dio);

  Future<Map<String, dynamic>> fetchMy({
    int page = 1,
    int limit = 30,
    String? type = 'kyc',
    bool unreadOnly = false,
  }) {
    return guardKycApi(() async {
      final response = await _dio.get(
        '/notifications/my',
        queryParameters: {
          'page': page,
          'limit': limit,
          'type': ?type,
          if (unreadOnly) 'unreadOnly': true,
        },
      );
      final data = response.data;
      if (data is Map) return Map<String, dynamic>.from(data);
      return <String, dynamic>{};
    });
  }

  Future<void> markRead(String id) {
    return guardKycApi(() async {
      await _dio.put('/notifications/${Uri.encodeComponent(id)}/read');
    });
  }

  Future<void> markAllRead() {
    return guardKycApi(() async {
      await _dio.put('/notifications/mark-all-read');
    });
  }
}

final kycNotificationRemoteDataSourceProvider =
    Provider<KycNotificationRemoteDataSource>((ref) {
  final dio = ref.watch(dioProvider);
  return KycNotificationRemoteDataSource(dio);
});
