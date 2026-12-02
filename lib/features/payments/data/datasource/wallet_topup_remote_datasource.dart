import 'package:dio/dio.dart';
import 'package:flowly_finance_app/core/network/dio/api_client_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Raw calls for the Stripe wallet top-up:
///   POST /wallet/topup/intent
///   GET  /wallet/topups/:paymentIntentId/status
///   GET  /wallet/config            (only to look for a publishable key)
///
/// Request bodies are built ONLY in this file.
class WalletTopUpRemoteDataSource {
  final Dio _dio;
  WalletTopUpRemoteDataSource(this._dio);

  String _enc(String value) => Uri.encodeComponent(value);

  /// POST /wallet/topup/intent
  ///
  /// `amount` is sent in rupees (the backend converts to Stripe's smallest
  /// unit). The client's multi-server fallback is switched off for this call
  /// so a slow response can never create a second PaymentIntent elsewhere.
  Future<Map<String, dynamic>> createIntent({required double amount}) async {
    final response = await _dio.post(
      '/wallet/topup/intent',
      data: {'amount': amount},
      options: Options(extra: const {'retried_fallback': true}),
    );
    return _asJsonMap(response.data);
  }

  /// GET /wallet/topups/:paymentIntentId/status
  Future<Map<String, dynamic>> fetchStatus(String paymentIntentId) async {
    final response =
        await _dio.get('/wallet/topups/${_enc(paymentIntentId)}/status');
    return _asJsonMap(response.data);
  }

  /// GET /wallet/config
  Future<Map<String, dynamic>> fetchConfig() async {
    final response = await _dio.get('/wallet/config');
    return _asJsonMap(response.data);
  }

  Map<String, dynamic> _asJsonMap(dynamic data) {
    if (data is Map) return Map<String, dynamic>.from(data);
    throw Exception('Unexpected response from the server.');
  }
}

final walletTopUpRemoteDataSourceProvider =
    Provider<WalletTopUpRemoteDataSource>((ref) {
  return WalletTopUpRemoteDataSource(ref.watch(dioProvider));
});