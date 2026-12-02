import 'package:flowly_finance_app/core/utils/json_utils.dart';

/// One Flowly savings account from GET /api/wallet/accounts.
class SavingsAccountEntity {
  final String id;
  final String accountNumber;
  final String type;
  final String ifsc;
  final String branch;
  final String status;
  final double balance;

  const SavingsAccountEntity({
    required this.id,
    required this.accountNumber,
    required this.balance,
    this.type = 'Savings',
    this.ifsc = '',
    this.branch = '',
    this.status = '',
  });

  bool get isActive {
    final s = status.toLowerCase();
    return s.isEmpty || s == 'active';
  }

  factory SavingsAccountEntity.fromJson(Map<String, dynamic> json) {
    return SavingsAccountEntity(
      id: toStr(pickFirst(json, const ['id', '_id'])),
      accountNumber: toStr(
        pickFirst(json, const ['accountNumber', 'accountNo', 'number']),
      ),
      balance: toDouble(
        pickFirst(json, const ['balance', 'availableBalance', 'currentBalance']),
      ),
      type: toStr(pickFirst(json, const ['accountType', 'type']), 'Savings'),
      ifsc: toStr(pickFirst(json, const ['ifscCode', 'ifsc'])),
      branch: toStr(json['branch']),
      status: toStr(json['status']),
    );
  }
}

/// One Add Money (Stripe top-up) record from GET /api/wallet/topups.
class TopUpEntity {
  final String id;
  final double amount;
  final String status;
  final DateTime? createdAt;

  const TopUpEntity({
    required this.id,
    required this.amount,
    required this.status,
    this.createdAt,
  });

  bool get isSuccess {
    final s = status.toLowerCase();
    return s.contains('succe') || s.contains('paid') || s.contains('complet');
  }

  bool get isFailed {
    final s = status.toLowerCase();
    return s.contains('fail') || s.contains('cancel') || s.contains('declin');
  }

  factory TopUpEntity.fromJson(Map<String, dynamic> json) {
    return TopUpEntity(
      id: toStr(pickFirst(json, const ['paymentIntentId', 'id', '_id'])),
      amount: toDouble(pickFirst(json, const ['amount', 'amountPaid'])),
      status: toStr(pickFirst(json, const ['status', 'paymentStatus'])),
      createdAt: toDate(pickFirst(json, const ['createdAt', 'date'])),
    );
  }
}