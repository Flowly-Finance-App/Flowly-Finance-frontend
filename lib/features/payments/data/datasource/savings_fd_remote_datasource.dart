import 'package:dio/dio.dart';
import 'package:flowly_finance_app/core/network/dio/api_client_provider.dart';
import 'package:flowly_finance_app/core/utils/json_utils.dart';
import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Raw calls for the customer's Savings and Fixed Deposit features:
///   /wallet/{accounts,topups}
///   /deposits/fd/{schemes,calculate,create,:id/close,:id/submit-info}
///   /deposits/my-deposits
///
/// Request bodies are built ONLY in this file, so if the backend names a field
/// differently, this is the single place to change.
class SavingsFdRemoteDataSource {
  final Dio _dio;
  SavingsFdRemoteDataSource(this._dio);

  String _enc(String value) => Uri.encodeComponent(value);

  // ---------- Savings (wallet) ----------

  Future<List<dynamic>> fetchAccounts() async {
    final response = await _dio.get('/wallet/accounts');
    return extractList(response.data, const ['accounts', 'data']);
  }

  Future<List<dynamic>> fetchTopUps() async {
    final response = await _dio.get('/wallet/topups');
    return extractList(response.data, const ['topups', 'topUps', 'data']);
  }

  // ---------- Fixed deposits ----------

  Future<List<dynamic>> fetchSchemes() async {
    final response = await _dio.get('/deposits/fd/schemes');
    return extractList(response.data, const ['schemes', 'data']);
  }

  /// Whole rupees go out as integers (100000, not 100000.0).
  num _money(double value) =>
      value == value.roundToDouble() ? value.round() : double.parse(value.toStringAsFixed(2));

  /// The FD request body, shared by "calculate" and "create".
  ///
  /// The backend answered a correct amount with "Please provide a valid
  /// deposit amount greater than 0", i.e. it did not find the amount under the
  /// field name the app used. The amount is therefore sent under every name
  /// this kind of API normally uses (all carry the same value, so it is safe).
  /// Once the exact field name is confirmed, the extra names can be removed
  /// here - this is the only place that builds the body.
  Map<String, dynamic> _fdBody({
    required String schemeId,
    required double amount,
    required int tenureMonths,
  }) {
    final money = _money(amount);
    return {
      'schemeId': schemeId,
      'scheme': schemeId,
      'amount': money,
      'depositAmount': money,
      'principal': money,
      'principalAmount': money,
      'tenureMonths': tenureMonths,
    };
  }

  Future<Response<dynamic>> _postFd(
    String path,
    Map<String, dynamic> body, {
    Options? options,
  }) async {
    if (kDebugMode) debugPrint('[FD] POST $path body=$body');
    try {
      final response = await _dio.post(path, data: body, options: options);
      if (kDebugMode) debugPrint('[FD] <- ${response.statusCode} ${response.data}');
      return response;
    } on DioException catch (e) {
      if (kDebugMode) {
        debugPrint('[FD] <- ${e.response?.statusCode} ${e.response?.data}');
      }
      rethrow;
    }
  }

  Future<Map<String, dynamic>> calculateFd({
    required String schemeId,
    required double amount,
    required int tenureMonths,
  }) async {
    final response = await _postFd(
      '/deposits/fd/calculate',
      _fdBody(schemeId: schemeId, amount: amount, tenureMonths: tenureMonths),
    );
    return _unwrap(response.data);
  }

  Future<String> createFd({
    required String schemeId,
    required double amount,
    required int tenureMonths,
  }) async {
    final response = await _postFd(
      '/deposits/fd/create',
      _fdBody(schemeId: schemeId, amount: amount, tenureMonths: tenureMonths),
      // Creating a deposit must never be sent twice by the multi-server
      // fallback after a slow answer.
      options: Options(extra: const {'retried_fallback': true}),
    );
    return _message(response.data, 'Fixed deposit request submitted.');
  }

  Future<List<dynamic>> fetchDeposits() async {
    final response = await _dio.get('/deposits/my-deposits');
    return extractList(
      response.data,
      const ['deposits', 'fixedDeposits', 'fds', 'data'],
    );
  }

  Future<String> closeFd(String id) async {
    final response = await _dio.post('/deposits/fd/${_enc(id)}/close');
    return _message(response.data, 'Fixed deposit closed.');
  }

  Future<String> submitFdInfo({
    required String id,
    required String message,
  }) async {
    final response = await _dio.post(
      '/deposits/fd/${_enc(id)}/submit-info',
      data: {'message': message},
    );
    return _message(response.data, 'Information sent for review.');
  }

  // ---------- helpers ----------

  /// Digs the useful object out of `{ data: {...} }`-style wrappers.
  Map<String, dynamic> _unwrap(dynamic data) {
    var map = asMap(data);
    for (var depth = 0; depth < 2; depth++) {
      Map<String, dynamic>? inner;
      for (final key in const ['data', 'calculation', 'result', 'config']) {
        final value = map[key];
        if (value is Map) {
          inner = Map<String, dynamic>.from(value);
          break;
        }
      }
      if (inner == null) break;
      map = inner;
    }
    return map;
  }

  String _message(dynamic data, String fallback) {
    if (data is Map) {
      final msg = data['message'];
      if (msg != null && msg.toString().trim().isNotEmpty) return msg.toString();
    }
    return fallback;
  }
}

final savingsFdRemoteDataSourceProvider =
    Provider<SavingsFdRemoteDataSource>((ref) {
  return SavingsFdRemoteDataSource(ref.watch(dioProvider));
});