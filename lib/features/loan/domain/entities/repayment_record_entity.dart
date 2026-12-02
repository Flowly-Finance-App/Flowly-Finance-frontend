import '../../../../core/utils/json_utils.dart';

/// One completed (or attempted) EMI payment from GET /repayments/history/:loanId.
class RepaymentRecordEntity {
  final String id;
  final int installmentNo;
  final double amount;
  final double principal;
  final double interest;
  final double lateFee;
  final DateTime? dueDate;
  final DateTime? paidOn;
  final String method;
  final String provider;
  final String status;
  final String reference;
  final String transactionId;

  const RepaymentRecordEntity({
    required this.id,
    required this.installmentNo,
    required this.amount,
    this.principal = 0,
    this.interest = 0,
    this.lateFee = 0,
    this.dueDate,
    required this.paidOn,
    required this.method,
    this.provider = '',
    required this.status,
    required this.reference,
    this.transactionId = '',
  });

  String get methodLabel {
    final m = method.toLowerCase();
    final p = provider.toLowerCase();
    if (m.contains('card') || m.contains('stripe') || p.contains('stripe')) {
      return 'Card (Stripe)';
    }
    if (m.contains('auto') || m.contains('balance') || p.contains('bank_account')) {
      return 'Auto-Debit';
    }
    if (m == '-' || m.isEmpty) return 'Account';
    return method;
  }

  factory RepaymentRecordEntity.fromJson(Map<String, dynamic> json) {
    final gateway = asMap(json['gateway']);
    final rawResp = asMap(gateway['rawResponse']);

    final txId = toStr(
      pickFirst(json, const ['transactionId']) ??
          pickFirst(gateway, const ['transactionId']),
    );

    final receipt = toStr(
      pickFirst(json, const ['receiptNumber', 'receipt', 'reference']) ??
          pickFirst(gateway, const ['receiptNumber']) ??
          pickFirst(rawResp, const ['receiptNumber']),
    );

    final methodStr = toStr(
      pickFirst(json, const ['method', 'paymentMethod', 'mode']) ??
          pickFirst(gateway, const ['paymentMethod', 'provider']),
      '-',
    );

    return RepaymentRecordEntity(
      id: toStr(pickFirst(json, const ['_id', 'id'])),
      installmentNo: toInt(
        pickFirst(json, const ['installmentNo', 'installmentNumber', 'emiNo']),
      ),
      amount: toDouble(
        pickFirst(json, const ['paidAmount', 'amountPaid', 'amount', 'emiAmount', 'totalAmount']),
      ),
      principal: toDouble(
        pickFirst(json, const ['principalComponent', 'principal']),
      ),
      interest: toDouble(
        pickFirst(json, const ['interestComponent', 'interest']),
      ),
      lateFee: toDouble(pickFirst(json, const ['lateFee', 'penalty'])),
      dueDate: toDate(pickFirst(json, const ['dueDate', 'due_date'])),
      paidOn: toDate(
        pickFirst(json, const ['paidOn', 'paidAt', 'paidDate', 'paymentDate', 'createdAt', 'date']),
      ),
      method: methodStr,
      provider: toStr(gateway['provider']),
      status: toStr(pickFirst(json, const ['status']), 'paid'),
      reference: receipt.isNotEmpty ? receipt : txId,
      transactionId: txId,
    );
  }
}