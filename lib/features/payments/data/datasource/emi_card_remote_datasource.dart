
import 'package:dio/dio.dart';
import 'package:flowly_finance_app/core/network/dio/api_client_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class EmiCardRemoteDataSource {
  final Dio _dio;

  EmiCardRemoteDataSource(this._dio);

  String _enc(String value) => Uri.encodeComponent(value);

  static final Options _noFallback =
      Options(extra: const {'retried_fallback': true});

  Future<Map<String, dynamic>> initiate({
    required String loanId,
    required int installmentNo,
  }) async {
    final response = await _dio.post(
      '/repayments/initiate/${_enc(loanId)}/$installmentNo',
      data: const <String, dynamic>{},
      options: _noFallback,
    );
    return _asMap(response.data);
  }

  Future<Map<String, dynamic>> confirm({
    required String loanId,
    required int installmentNo,
    required String transactionId,
  }) async {
    final response = await _dio.post(
      '/repayments/confirm/${_enc(loanId)}/$installmentNo',
      data: {'transactionId': transactionId},
      options: _noFallback,
    );
    return _asMap(response.data);
  }

  Future<Map<String, dynamic>> initiateAll(String loanId) async {
    final response = await _dio.post(
      '/repayments/initiate-all/${_enc(loanId)}',
      data: const <String, dynamic>{},
      options: _noFallback,
    );
    return _asMap(response.data);
  }

  Future<Map<String, dynamic>> confirmAll({
    required String loanId,
    required double amount,
    required String transactionId,
  }) async {
    final response = await _dio.post(
      '/repayments/confirm-all-card/${_enc(loanId)}',
      data: {
        'amount': amount,
        'transactionId': transactionId,
      },
      options: _noFallback,
    );
    return _asMap(response.data);
  }

  Map<String, dynamic> _asMap(dynamic data) {
    if (data is Map) {
      return Map<String, dynamic>.from(data);
    }
    throw Exception('Unexpected response from the server.');
  }
}

final emiCardRemoteDataSourceProvider =
    Provider<EmiCardRemoteDataSource>((ref) {
  return EmiCardRemoteDataSource(ref.watch(dioProvider));
});
