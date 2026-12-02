import '../entities/payment_entity.dart';

abstract class PaymentsRepository {
  Future<List<PaymentEntity>> fetchPaymentHistory({String? loanId});

  /// Fetches all money-related transactions (EMI payments, loan repayments,
  /// money transfers, wallet top-ups, withdrawals, and account ledger entries).
  Future<List<PaymentEntity>> fetchAllTransactions();
}
