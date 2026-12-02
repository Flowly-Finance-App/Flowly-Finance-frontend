import 'dart:math' as math;
import '../../../../core/utils/json_utils.dart';

enum EmiState { paid, overdue, partiallyPaid, upcoming }

class EmiInstallmentEntity {
  final int installmentNo;
  final DateTime? dueDate;
  final double emiAmount;
  final double principal;
  final double interest;
  final double lateFee;
  final double paidAmount;
  final int daysOverdue;
  final double outstandingBalance;
  final String status;
  final DateTime? paidOn;
  final String gatewayProvider;
  final String gatewayTransactionId;
  final String gatewayPaymentMethod;
  final String gatewayStatus;
  final String gatewayReceiptNumber;

  const EmiInstallmentEntity({
    required this.installmentNo,
    required this.dueDate,
    required this.emiAmount,
    required this.principal,
    required this.interest,
    required this.lateFee,
    this.paidAmount = 0,
    this.daysOverdue = 0,
    this.outstandingBalance = 0,
    required this.status,
    required this.paidOn,
    this.gatewayProvider = '',
    this.gatewayTransactionId = '',
    this.gatewayPaymentMethod = '',
    this.gatewayStatus = '',
    this.gatewayReceiptNumber = '',
  });

  bool get isPartiallyPaid {
    final s = status.toLowerCase().trim();
    if (s.contains('partial')) return true;
    return !isPaid && paidAmount > 0;
  }

  bool get isPaid {
    final s = status.toLowerCase().trim();
    // "partially_paid", "unpaid", "not_paid" contain "paid" but are not settled.
    final notSettled = s.contains('partial') ||
        s.contains('unpaid') ||
        s.contains('not_paid') ||
        s.contains('not paid');
    if (notSettled) return false;
    if (s == 'paid' ||
        s == 'completed' ||
        s == 'success' ||
        s == 'succeeded' ||
        s == 'settled') {
      return true;
    }
    return paidOn != null && s != 'pending' && s != 'overdue';
  }

  bool isOverdue([DateTime? now]) {
    if (isPaid) return false;
    final s = status.toLowerCase();
    if (s.contains('overdue') ||
        s.contains('late') ||
        s.contains('missed') ||
        s.contains('default')) {
      return true;
    }
    final due = dueDate;
    if (due == null) return false;
    final today = now ?? DateTime.now();
    return DateTime(due.year, due.month, due.day)
        .isBefore(DateTime(today.year, today.month, today.day));
  }

  EmiState state([DateTime? now]) {
    if (isPaid) return EmiState.paid;
    if (isOverdue(now)) return EmiState.overdue;
    if (isPartiallyPaid) return EmiState.partiallyPaid;
    return EmiState.upcoming;
  }

  /// What the customer has to pay for this EMI today (matches backend round2).
  double get payable {
    if (isPaid) return 0;
    final due = emiAmount + lateFee - paidAmount;
    if (due <= 0) return 0;
    return (due * 100).round() / 100;
  }

  /// Base penalty portion: max(₹500, 2% of EMI), capped at [lateFee].
  double get baseLateFee {
    if (lateFee <= 0) return 0;
    final base = math.max(500.0, (emiAmount * 0.02 * 100).round() / 100);
    return math.min(lateFee, base);
  }

  /// Daily delay surcharge portion beyond the 3-day grace period.
  double get delaySurcharge {
    if (lateFee <= 0) return 0;
    final diff = ((lateFee - baseLateFee) * 100).round() / 100;
    return diff > 0 ? diff : 0;
  }

  factory EmiInstallmentEntity.fromJson(Map<String, dynamic> json) {
    final gateway = asMap(json['gateway']);
    final rawResp = asMap(gateway['rawResponse']);

    return EmiInstallmentEntity(
      installmentNo: toInt(
        pickFirst(
          json,
          const ['installmentNo', 'installmentNumber', 'emiNo', 'no', 'number', 'month'],
        ),
      ),
      dueDate: toDate(pickFirst(json, const ['dueDate', 'due_date', 'date'])),
      emiAmount: toDouble(
        pickFirst(
          json,
          const ['emiAmount', 'emi', 'amount', 'totalAmount', 'installmentAmount'],
        ),
      ),
      principal: toDouble(
        pickFirst(json, const ['principalComponent', 'principal', 'principalAmount']),
      ),
      interest: toDouble(
        pickFirst(json, const ['interestComponent', 'interest', 'interestAmount']),
      ),
      lateFee: toDouble(
        pickFirst(json, const ['lateFee', 'penalty', 'lateFeeAmount']),
      ),
      paidAmount: toDouble(
        pickFirst(json, const ['paidAmount', 'amountPaid']),
      ),
      daysOverdue: toInt(pickFirst(json, const ['daysOverdue', 'overdueDays'])),
      outstandingBalance: toDouble(
        pickFirst(json, const ['outstandingBalance', 'remainingBalance']),
      ),
      status: toStr(pickFirst(json, const ['status', 'paymentStatus']), 'pending'),
      paidOn: toDate(
        pickFirst(json, const ['paidDate', 'paidOn', 'paidAt', 'paymentDate']),
      ),
      gatewayProvider: toStr(gateway['provider']),
      gatewayTransactionId: toStr(gateway['transactionId']),
      gatewayPaymentMethod: toStr(gateway['paymentMethod']),
      gatewayStatus: toStr(gateway['status']),
      gatewayReceiptNumber: toStr(
        pickFirst(gateway, const ['receiptNumber']) ??
            pickFirst(rawResp, const ['receiptNumber']),
      ),
    );
  }
}