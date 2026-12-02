import '../../../loan/domain/entities/repayment_record_entity.dart';
import 'payment_entity.dart';

/// Lets the repayment history of a loan (GET /repayments/history/:loanId) show
/// its Stripe card payments as receipts.
extension CardPaymentRecord on RepaymentRecordEntity {
  /// True for a payment made through the Stripe gateway.
  bool get isCardPayment {
    final m = method.toLowerCase();
    final p = provider.toLowerCase();
    return m.contains('card') ||
        m.contains('stripe') ||
        p.contains('stripe') ||
        reference.startsWith('pi_') ||
        transactionId.startsWith('pi_');
  }

  /// A [PaymentEntity] so the existing receipt sheet and tile can show it.
  /// [dueDate] is the EMI's own due date (from the schedule) when known.
  PaymentEntity toPaymentEntity({
    required String loanId,
    String loanName = '',
    DateTime? dueDate,
  }) {
    return PaymentEntity(
      id: id,
      loanId: loanId,
      amount: amount,
      status: status,
      dueDate: dueDate ?? this.dueDate ?? paidOn ?? DateTime.now(),
      paidDate: paidOn,
      loanName: loanName,
      installmentNo: installmentNo,
      // Make sure the receipt says "Card" even if the backend sent no method.
      method: isCardPayment ? 'card' : method,
      reference: reference,
      stripeReference: transactionId,
      lateFee: lateFee,
    );
  }
}