
import 'package:dio/dio.dart';
import 'package:flowly_finance_app/core/network/dio/api_client_provider.dart';
import 'package:flowly_finance_app/core/network/dio/request_options.dart';
import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/utils/pdf_download_utils.dart';

class TransferRemoteDataSource {
  final Dio _dio;

  TransferRemoteDataSource(this._dio);

  String _enc(String value) => Uri.encodeComponent(value);

  Map<String, dynamic> _map(dynamic data) =>
      data is Map ? Map<String, dynamic>.from(data) : {};

  List<dynamic> _list(dynamic data) {
    if (data is List) return data;
    if (data is Map) {
      for (final source in [
        data,
        if (data['data'] is Map) data['data'] as Map,
      ]) {
        for (final key in [
          'transfers',
          'history',
          'transactions',
          'data',
          'items',
        ]) {
          if (source[key] is List) return source[key];
        }
      }
    }
    return [];
  }

  Map<String, dynamic> _redacted(Map<String, dynamic> body) => {
        for (final e in body.entries)
          e.key: (e.key == 'mpin' || e.key == 'otp')
              ? '***'
              : e.value,
      };

  Future<Response<dynamic>> _post(
    String path,
    Map<String, dynamic> body, {
    Options? options,
  }) async {
    if (kDebugMode) {
      debugPrint('[Transfer] POST $path body=${_redacted(body)}');
    }

    try {
      final response = await _dio.post(
        path,
        data: body,
        options: options,
      );

      if (kDebugMode) {
        debugPrint('[Transfer] Response: ${response.statusCode}');
      }

      return response;
    } on DioException catch (e) {
      if (kDebugMode) {
        debugPrint(
          '[Transfer] Error: ${e.response?.statusCode} '
          '${e.response?.data}',
        );
      }
      rethrow;
    }
  }

  String _message(dynamic data, String fallback) {
    if (data is Map) {
      final message = data['message'];
      if (message != null && message.toString().isNotEmpty) {
        return message.toString();
      }
    }
    return fallback;
  }

  Future<Map<String, dynamic>> fetchConfig() async {
    final response = await _dio.get('/transfers/config');
    return _map(response.data);
  }

  // Validate beneficiary account.
  Future<Map<String, dynamic>> validateBeneficiary(
    String accountNumber,
  ) async {
    final response = await _post(
      '/transfers/validate-beneficiary',
      {
        'destinationAccountNumber': accountNumber.trim(),
      },
    );

    return _map(response.data);
  }

  // Request OTP.
  Future<String> requestOtp({
    required double amount,
    required String toAccountNumber,
  }) async {
    final response = await _post(
      '/transfers/request-otp',
      {
        'amount': amount,
        'destinationAccountNumber': toAccountNumber.trim(),
        'paymentMethod': 'stripe',
      },
    );

    return _message(
      response.data,
      'OTP sent successfully.',
    );
  }

  // Create Stripe transfer intent.
  Future<Map<String, dynamic>> createStripeTransfer({
    required String toAccountNumber,
    required double amount,
    required String mpin,
    String otp = '',
    String remarks = '',
    String toAccountId = '',
  }) async {
    final response = await _post(
      '/transfers/stripe/intent',
      {
        'destinationAccountNumber': toAccountNumber.trim(),
        'amount': amount,
        'mpin': mpin,
        if (otp.isNotEmpty) 'otp': otp,
        if (remarks.isNotEmpty) 'remarks': remarks,
        if (toAccountId.isNotEmpty) 'toAccountId': toAccountId,
        'idempotencyKey':
            'c2c-${DateTime.now().microsecondsSinceEpoch}',
      },
      options: noReplayOptions(),
    );

    return _map(response.data);
  }

  // Check Stripe payment status.
  Future<Map<String, dynamic>> fetchStripeStatus(
    String paymentIntentId,
  ) async {
    final response = await _dio.get(
      '/transfers/stripe/status/${_enc(paymentIntentId)}',
    );

    return _map(response.data);
  }

  // Confirm Stripe transfer.
  Future<Map<String, dynamic>> confirmStripeTransfer(
    String paymentIntentId,
  ) async {
    final response = await _post(
      '/transfers/stripe/confirm',
      {
        'paymentIntentId': paymentIntentId,
      },
      options: noReplayOptions(),
    );

    return _map(response.data);
  }

  // Transfer history.
  Future<List<dynamic>> fetchHistory({
    int page = 1,
    int limit = 20,
  }) async {
    final response = await _dio.get(
      '/transfers/history',
      queryParameters: {
        'page': page,
        'limit': limit,
      },
    );

    return _list(response.data);
  }

  // Receipt details.
  Future<Map<String, dynamic>> fetchReceipt(
    String receiptNumber,
  ) async {
    final response = await _dio.get(
      '/transfers/receipt/${_enc(receiptNumber)}',
    );

    final map = _map(response.data);
    final receipt = map['receipt'];

    return receipt is Map
        ? Map<String, dynamic>.from(receipt)
        : map;
  }

  // Download receipt PDF.
  Future<List<int>> downloadReceiptPdf(
    String receiptNumber,
  ) {
    return downloadPdfBytes(
      _dio,
      '/transfers/receipt/${_enc(receiptNumber)}/pdf',
    );
  }
}

final transferRemoteDataSourceProvider =
    Provider<TransferRemoteDataSource>((ref) {
  return TransferRemoteDataSource(
    ref.watch(dioProvider),
  );
});
