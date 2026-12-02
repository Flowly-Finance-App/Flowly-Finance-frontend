import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/repository/payments_repository_impl.dart';
import '../../domain/entities/payment_entity.dart';
import '../controllers/payments_controller.dart';

final paymentsProvider =
    AsyncNotifierProvider<PaymentsController, List<PaymentEntity>>(
  PaymentsController.new,
);

/// Digital Stripe payments & receipts for a single loan
/// (GET /repayments/payments?loanId=...&purpose=loan_repayment).
final digitalLoanPaymentsProvider = FutureProvider.autoDispose
    .family<List<PaymentEntity>, String>((ref, loanId) {
  return ref
      .watch(paymentsRepositoryProvider)
      .fetchPaymentHistory(loanId: loanId);
});
