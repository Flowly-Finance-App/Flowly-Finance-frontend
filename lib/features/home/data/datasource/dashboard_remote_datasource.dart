import 'package:dio/dio.dart';
import '../../../../core/network/dio/api_client_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class DashboardRemoteDataSource {
  final Dio _dio;
  DashboardRemoteDataSource(this._dio);

  Future<Map<String, dynamic>> fetchDashboard() async {
    final response = await _dio.get('/customer/dashboard');
    final data = response.data;
    if (data is Map && data['data'] is Map) {
      return Map<String, dynamic>.from(data['data']);
    }
    if (data is Map) {
      return Map<String, dynamic>.from(data);
    }
    return {};
  }

  Future<List<Map<String, dynamic>>> fetchRecentTransactions({int page = 1, int limit = 10}) async {
    final response = await _dio.get('/customer/dashboard/recent-transactions', queryParameters: {
      'page': page,
      'limit': limit,
    });
    final data = response.data;
    if (data is Map && data['data'] is List) {
      return (data['data'] as List).map((e) => Map<String, dynamic>.from(e)).toList();
    }
    if (data is Map && data['transactions'] is List) {
      return (data['transactions'] as List).map((e) => Map<String, dynamic>.from(e)).toList();
    }
    if (data is List) {
      return data.map((e) => Map<String, dynamic>.from(e)).toList();
    }
    return [];
  }

  Future<Map<String, dynamic>> fetchReceipt(String receiptNumber) async {
    final encoded = Uri.encodeComponent(receiptNumber.trim());
    Response response;
    if (receiptNumber.startsWith('FLWWD')) {
      response = await _dio.get('/cash-withdrawals/$encoded');
    } else if (receiptNumber.startsWith('FLWTR')) {
      response = await _dio.get('/transfers/receipt/$encoded');
    } else if (receiptNumber.startsWith('FLWDP')) {
      response = await _dio.get('/cash-deposits/$encoded');
    } else {
      response = await _dio.get('/wallet/transactions/$encoded');
    }
    final data = response.data;
    if (data is Map && data['receipt'] is Map) {
      return Map<String, dynamic>.from(data['receipt']);
    }
    if (data is Map) return Map<String, dynamic>.from(data);
    return {};
  }
}

final dashboardRemoteDataSourceProvider = Provider<DashboardRemoteDataSource>((ref) {
  final dio = ref.watch(dioProvider);
  return DashboardRemoteDataSource(dio);
});
