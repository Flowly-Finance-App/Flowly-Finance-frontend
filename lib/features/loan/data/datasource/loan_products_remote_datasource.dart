import 'package:dio/dio.dart';
import 'package:flowly_finance_app/core/network/dio/api_client_provider.dart';
import 'package:flowly_finance_app/core/utils/json_utils.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// GET /api/loans/products - active loan products (no login needed).
class LoanProductsRemoteDataSource {
  final Dio _dio;
  LoanProductsRemoteDataSource(this._dio);

  Future<List<Map<String, dynamic>>> fetchProducts() async {
    final response = await _dio.get('/loans/products');
    final list = extractList(
      response.data,
      const ['products', 'loanProducts', 'data'],
    );
    return list
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }
}

final loanProductsRemoteDataSourceProvider =
    Provider<LoanProductsRemoteDataSource>((ref) {
  return LoanProductsRemoteDataSource(ref.watch(dioProvider));
});