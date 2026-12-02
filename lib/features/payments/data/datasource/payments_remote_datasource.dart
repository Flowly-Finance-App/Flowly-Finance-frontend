import 'package:dio/dio.dart';
import 'package:flowly_finance_app/core/network/dio/api_client_provider.dart';
import 'package:flowly_finance_app/core/utils/json_utils.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class PaymentsRemoteDataSource {
  final Dio _dio;

  PaymentsRemoteDataSource(this._dio);

  /// Customer's EMI / digital payment history (GET /api/repayments/payments).
  /// Filters to `purpose=loan_repayment` by default when [loanId] / single-loan
  /// receipts are requested; pass `purpose: null` to fetch all payment purposes.
  Future<List<Map<String, dynamic>>> fetchPaymentHistory({
    String? loanId,
    String? purpose = 'loan_repayment',
  }) async {
    final query = <String, dynamic>{
      if (purpose != null && purpose.isNotEmpty) 'purpose': purpose,
      if (loanId != null && loanId.isNotEmpty) 'loanId': loanId,
    };
    final response = await _dio.get(
      '/repayments/payments',
      queryParameters: query.isEmpty ? null : query,
    );
    final list = extractList(
      response.data,
      const ['payments', 'history', 'data'],
    );
    return list
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  /// Customer's money transfers (GET /api/transfers/history).
  Future<List<Map<String, dynamic>>> fetchTransferHistory({
    int page = 1,
    int limit = 50,
  }) async {
    final response = await _dio.get(
      '/transfers/history',
      queryParameters: {'page': page, 'limit': limit},
    );
    final list = extractList(
      response.data,
      const ['transfers', 'history', 'transactions', 'data'],
    );
    return list
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  /// Customer's Add Money top-ups (GET /api/wallet/topups).
  Future<List<Map<String, dynamic>>> fetchTopUpHistory({
    int page = 1,
    int limit = 50,
  }) async {
    final response = await _dio.get(
      '/wallet/topups',
      queryParameters: {'page': page, 'limit': limit},
    );
    final list = extractList(
      response.data,
      const ['topups', 'payments', 'data'],
    );
    return list
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  /// Full account ledger transactions (withdrawals, cash deposits, loan closures,
  /// auto-debit EMIs, FD entries) from GET /api/customer/dashboard/recent-transactions.
  Future<List<Map<String, dynamic>>> fetchLedgerTransactions({
    int page = 1,
    int limit = 50,
  }) async {
    final response = await _dio.get(
      '/customer/dashboard/recent-transactions',
      queryParameters: {'page': page, 'limit': limit},
    );
    final list = extractList(
      response.data,
      const ['transactions', 'data'],
    );
    return list
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  /// Customer's loans (GET /api/loans/my-applications) for repayment history lookup.
  Future<List<Map<String, dynamic>>> fetchMyLoans() async {
    final response = await _dio.get('/loans/my-applications');
    final list = extractList(
      response.data,
      const ['applications', 'loans', 'data'],
    );
    return list
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  /// Repayment history of one loan (GET /api/repayments/history/:loanId).
  Future<List<Map<String, dynamic>>> fetchLoanRepaymentHistory(String loanId) async {
    final response = await _dio.get('/repayments/history/${Uri.encodeComponent(loanId)}');
    final list = extractList(
      response.data,
      const ['repayments', 'history', 'data'],
    );
    return list
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }
}

final paymentsRemoteDataSourceProvider =
    Provider<PaymentsRemoteDataSource>((ref) {
  final dio = ref.watch(dioProvider);
  return PaymentsRemoteDataSource(dio);
});