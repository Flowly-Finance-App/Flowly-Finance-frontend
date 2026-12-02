import 'package:flowly_finance_app/core/utils/json_utils.dart';
import 'package:flowly_finance_app/features/home/presentation/widgets/transfer_json.dart';

/// Transfer limits from GET /transfers/config. A value the backend does not
/// send stays 0 (not shown / not checked). OTP is needed above [otpThreshold].
class TransferConfigEntity {
  final double minAmount;
  final double maxAmount;
  final double dailyLimit;
  final double otpThreshold;

  const TransferConfigEntity({
    this.minAmount = 0,
    this.maxAmount = 0,
    this.dailyLimit = 0,
    this.otpThreshold = 2000,
  });

  bool get hasLimits => minAmount > 0 || maxAmount > 0 || dailyLimit > 0;

  factory TransferConfigEntity.fromJson(Map<String, dynamic> json) {
    final lookup = flattenOneLevel(json);
    final otp = toDouble(pickFirst(lookup, const [
      'otpThreshold', 'otpRequiredAbove', 'otpLimit', 'otpAbove', 'otpRequiredAboveAmount',
    ]));
    return TransferConfigEntity(
      minAmount: toDouble(pickFirst(lookup, const [
        'minAmount', 'minTransfer', 'minTransferAmount', 'minimumAmount',
      ])),
      maxAmount: toDouble(pickFirst(lookup, const [
        'maxAmount', 'maxTransfer', 'maxTransferAmount', 'perTransactionLimit',
        'perTransferLimit', 'maxPerTransaction',
      ])),
      dailyLimit: toDouble(pickFirst(lookup, const ['dailyLimit', 'dailyTransferLimit'])),
      otpThreshold: otp > 0 ? otp : 2000,
    );
  }
}

/// The account a transfer goes to, from POST /transfers/validate-beneficiary.
class BeneficiaryEntity {
  final String name;
  final String accountNumber;
  final String ifsc;
  final String branch;

  /// "INTRA-BRANCH" or "INTER-BRANCH" when the backend says which, otherwise ''.
  final String transferType;

  /// The bank's own id of the account, when the validation answer has one
  /// (sent along with the transfer).
  final String accountId;

  const BeneficiaryEntity({
    required this.name,
    required this.accountNumber,
    this.ifsc = '',
    this.branch = '',
    this.transferType = '',
    this.accountId = '',
  });

  /// Reads the answer of POST /transfers/validate-beneficiary and ONLY returns
  /// a beneficiary when the bank really confirmed the account. A "no" that
  /// arrives inside a normal 200 answer (`success: false`, `valid: false`,
  /// `exists: false`...) is turned into an error with the bank's message, so
  /// the screen can never treat an unconfirmed account as validated.
  factory BeneficiaryEntity.fromResponse(Map<String, dynamic> json, String typedAccount) {
    final lookup = flattenOneLevel(json);

    var denied = false;
    for (final key in const ['success', 'valid', 'isValid', 'exists', 'found', 'verified']) {
      if (lookup[key] == false) denied = true;
    }
    final status = toStr(lookup['status']).toLowerCase();
    if (status.contains('fail') ||
        status.contains('error') ||
        status.contains('invalid') ||
        status.contains('not_found') ||
        status.contains('not found')) {
      denied = true;
    }
    if (denied) {
      throw Exception(toStr(lookup['message'], 'This account could not be validated.'));
    }

    final beneficiary = BeneficiaryEntity.fromJson(json, typedAccount);

    // Money must never go to a different account than the one that was typed.
    final digits = RegExp(r'^\d+$');
    if (digits.hasMatch(beneficiary.accountNumber) &&
        digits.hasMatch(typedAccount) &&
        beneficiary.accountNumber != typedAccount) {
      throw Exception(
        'The bank validated a different account (${beneficiary.accountNumber}). '
        'Please check the account number and validate again.',
      );
    }
    return beneficiary;
  }

  static String _typeFrom(Map<String, dynamic> lookup) {
    for (final key in const ['isIntraBranch', 'intraBranch', 'sameBranch']) {
      final value = lookup[key];
      if (value is bool) return value ? 'INTRA-BRANCH' : 'INTER-BRANCH';
    }
    final raw = toStr(pickFirst(lookup, const [
      'transferType', 'routingType', 'branchType', 'transferMode', 'type',
    ])).toLowerCase();
    if (raw.contains('intra')) return 'INTRA-BRANCH';
    if (raw.contains('inter')) return 'INTER-BRANCH';
    return '';
  }

  factory BeneficiaryEntity.fromJson(Map<String, dynamic> json, String typedAccount) {
    final lookup = flattenOneLevel(json);
    final account = toStr(pickFirst(lookup, const ['accountNumber', 'accountNo']));
    return BeneficiaryEntity(
      name: toStr(pickFirst(lookup, const [
        'accountHolderName', 'holderName', 'beneficiaryName', 'fullName', 'customerName', 'name',
      ])),
      accountNumber: account.isNotEmpty ? account : typedAccount,
      ifsc: toStr(pickFirst(lookup, const ['ifscCode', 'ifsc'])),
      branch: toStr(pickFirst(lookup, const ['branchName', 'branch'])),
      transferType: _typeFrom(lookup),
      accountId: toStr(pickFirst(lookup, const ['accountId', 'toAccountId', 'beneficiaryAccountId'])),
    );
  }
}

/// How a transfer payment stands: result of polling / confirming.
enum TransferOutcome { succeeded, pending, failed }

class TransferStatusEntity {
  final String status;
  final String receiptNumber;
  final String message;

  const TransferStatusEntity({
    this.status = '',
    this.receiptNumber = '',
    this.message = '',
  });

  TransferOutcome get outcome {
    final s = status.toLowerCase();
    if (s.contains('succe') || s.contains('paid') || s.contains('complet') || s.contains('success')) {
      return TransferOutcome.succeeded;
    }
    if (s.contains('fail') ||
        s.contains('cancel') ||
        s.contains('declin') ||
        s.contains('reject') ||
        s.contains('expire') ||
        s.contains('requires_payment_method')) {
      return TransferOutcome.failed;
    }
    return TransferOutcome.pending;
  }

  factory TransferStatusEntity.fromJson(Map<String, dynamic> json) {
    final lookup = flattenOneLevel(json);
    return TransferStatusEntity(
      status: toStr(pickFirst(lookup, const ['status', 'paymentStatus', 'state'])),
      receiptNumber: receiptFrom(lookup),
      message: toStr(lookup['message']),
    );
  }
}

/// One row of GET /transfers/history.
class TransferRecordEntity {
  final String id;
  final String receiptNumber;
  final double amount;
  final String status;
  final String counterparty;
  final String counterpartyAccount;
  final bool isCredit;
  final DateTime? createdAt;

  const TransferRecordEntity({
    required this.id,
    required this.receiptNumber,
    required this.amount,
    required this.status,
    required this.counterparty,
    required this.counterpartyAccount,
    required this.isCredit,
    required this.createdAt,
  });

  bool get isFailed {
    final s = status.toLowerCase();
    return s.contains('fail') || s.contains('cancel') || s.contains('reject') || s.contains('declin');
  }

  bool get isPending {
    final s = status.toLowerCase();
    return s.contains('pend') || s.contains('process') || s.contains('initiat');
  }

  static String _accountNo(dynamic value) {
    if (value is Map) {
      return toStr(pickFirst(Map<String, dynamic>.from(value), const ['accountNumber', 'accountNo']));
    }
    return '';
  }

  static String _name(dynamic value) {
    if (value is Map) {
      return toStr(pickFirst(Map<String, dynamic>.from(value), const [
        'accountHolderName', 'holderName', 'name', 'fullName',
      ]));
    }
    return value == null ? '' : value.toString().trim();
  }

  factory TransferRecordEntity.fromJson(Map<String, dynamic> json) {
    final direction = toStr(pickFirst(json, const ['direction', 'transactionType', 'type'])).toLowerCase();
    final credit = direction.contains('credit') || direction.contains('received') || direction.contains('incoming');

    var party = toStr(pickFirst(json, const [
      'beneficiaryName', 'toName', 'receiverName', 'recipientName', 'counterpartyName',
    ]));
    if (party.isEmpty) {
      party = _name(credit
          ? pickFirst(json, const ['fromAccount', 'sender', 'from'])
          : pickFirst(json, const ['toAccount', 'beneficiary', 'receiver', 'to']));
    }

    return TransferRecordEntity(
      id: toStr(pickFirst(json, const ['_id', 'id'])),
      receiptNumber: receiptFrom(json),
      amount: toDouble(pickFirst(json, const ['amount', 'transferAmount'])),
      status: toStr(pickFirst(json, const ['status', 'paymentStatus'])),
      counterparty: party,
      // The OTHER party's account: the sender for money received, the
      // beneficiary for money sent. (A plain "accountNumber" is not used: it is
      // usually the customer's own account.)
      counterpartyAccount: () {
        final direct = toStr(pickFirst(
          json,
          credit
              ? const ['fromAccountNumber', 'senderAccountNumber', 'sourceAccountNumber', 'counterpartyAccount']
              : const ['toAccountNumber', 'beneficiaryAccountNumber', 'recipientAccountNumber', 'counterpartyAccount'],
        ));
        if (direct.isNotEmpty) return direct;
        return _accountNo(credit
            ? pickFirst(json, const ['fromAccount', 'sender', 'from'])
            : pickFirst(json, const ['toAccount', 'beneficiary', 'receiver', 'to']));
      }(),
      isCredit: credit,
      createdAt: toDate(pickFirst(json, const ['createdAt', 'date', 'timestamp'])),
    );
  }
}