import 'package:flowly_finance_app/core/utils/json_utils.dart';

/// How a payment ended, from the customer's point of view.
enum PaymentState { success, pending, failed }

/// High-level category for organizing Payment History across all money flows.
enum PaymentCategory { emi, transfer, topUp, withdrawal, deposit }

extension PaymentCategoryLabel on PaymentCategory {
  String get label {
    switch (this) {
      case PaymentCategory.emi:
        return 'EMI & Loans';
      case PaymentCategory.transfer:
        return 'Transfers';
      case PaymentCategory.topUp:
        return 'Add Money';
      case PaymentCategory.withdrawal:
        return 'Withdrawals';
      case PaymentCategory.deposit:
        return 'Deposits & Other';
    }
  }
}

extension PaymentStateLabel on PaymentState {
  String get label {
    switch (this) {
      case PaymentState.success:
        return 'Paid';
      case PaymentState.pending:
        return 'Pending';
      case PaymentState.failed:
        return 'Failed';
    }
  }
}

/// One money transaction shown in Payment History (EMI payments, loan closures,
/// transfers, wallet top-ups, withdrawals, cash deposits, and account activity).
class PaymentEntity {
  final String id;
  final String loanId;
  final double amount;
  final String status;
  final DateTime dueDate;
  final DateTime? paidDate;

  /// Product name or application number of the loan, when the backend sends it.
  final String loanName;
  final int installmentNo;
  final String method;
  final String cardBrand;
  final String cardLast4;
  final String reference;
  final String stripeReference;
  final String failureReason;
  final String purpose;
  final double lateFee;
  final DateTime? createdAt;
  final PaymentCategory category;
  final String title;
  final String subtitle;
  final bool? isCredit;
  final String accountNumber;
  final String branch;
  final double? balanceAfter;

  const PaymentEntity({
    required this.id,
    required this.loanId,
    required this.amount,
    required this.status,
    required this.dueDate,
    this.paidDate,
    this.loanName = '',
    this.installmentNo = 0,
    this.method = '',
    this.cardBrand = '',
    this.cardLast4 = '',
    this.reference = '',
    this.stripeReference = '',
    this.failureReason = '',
    this.purpose = '',
    this.lateFee = 0,
    this.createdAt,
    this.category = PaymentCategory.emi,
    this.title = '',
    this.subtitle = '',
    this.isCredit,
    this.accountNumber = '',
    this.branch = '',
    this.balanceAfter,
  });

  bool get effectiveIsCredit =>
      isCredit ??
      (category == PaymentCategory.topUp || category == PaymentCategory.deposit);

  String get displayTitle {
    if (title.isNotEmpty) return title;
    switch (category) {
      case PaymentCategory.emi:
        return installmentNo > 0 ? 'EMI #$installmentNo' : 'Loan Repayment';
      case PaymentCategory.transfer:
        return effectiveIsCredit ? 'Money Received' : 'Money Transfer';
      case PaymentCategory.topUp:
        return 'Add Money';
      case PaymentCategory.withdrawal:
        return 'Cash Withdrawal';
      case PaymentCategory.deposit:
        return effectiveIsCredit ? 'Account Deposit' : 'Account Transaction';
    }
  }

  String get displaySubtitle {
    if (subtitle.isNotEmpty) return subtitle;
    if (loanName.isNotEmpty) return loanName;
    if (accountNumber.isNotEmpty) return 'A/C $accountNumber';
    return '';
  }

  String get statusLabel {
    if (state == PaymentState.success && category != PaymentCategory.emi) {
      return 'Completed';
    }
    return state.label;
  }

  PaymentEntity copyWith({
    String? title,
    String? subtitle,
    String? accountNumber,
    String? branch,
    double? balanceAfter,
  }) {
    return PaymentEntity(
      id: id,
      loanId: loanId,
      amount: amount,
      status: status,
      dueDate: dueDate,
      paidDate: paidDate,
      loanName: loanName,
      installmentNo: installmentNo,
      method: method,
      cardBrand: cardBrand,
      cardLast4: cardLast4,
      reference: reference,
      stripeReference: stripeReference,
      failureReason: failureReason,
      purpose: purpose,
      lateFee: lateFee,
      createdAt: createdAt,
      category: category,
      title: title ?? this.title,
      subtitle: subtitle ?? this.subtitle,
      isCredit: isCredit,
      accountNumber: accountNumber ?? this.accountNumber,
      branch: branch ?? this.branch,
      balanceAfter: balanceAfter ?? this.balanceAfter,
    );
  }

  PaymentState get state {
    final s = status.toLowerCase();
    if (s.contains('fail') ||
        s.contains('declin') ||
        s.contains('cancel') ||
        s.contains('error') ||
        s.contains('reject')) {
      return PaymentState.failed;
    }
    if (s.contains('unpaid') || s.contains('not_paid') || s.contains('not paid')) {
      return PaymentState.pending;
    }
    if (s.contains('paid') ||
        s.contains('complet') ||
        s.contains('success') ||
        s.contains('succeed')) {
      return PaymentState.success;
    }
    return PaymentState.pending;
  }

  /// Friendly name of how the customer paid (e.g. "VISA •••• 4242").
  String get methodLabel {
    if (cardBrand.isNotEmpty || cardLast4.isNotEmpty) {
      final brand = cardBrand.isNotEmpty ? cardBrand.toUpperCase() : 'CARD';
      if (cardLast4.isNotEmpty) return '$brand \u2022\u2022\u2022\u2022 $cardLast4';
      return brand;
    }
    final m = method.toLowerCase();
    if (m.isEmpty || m == '-') return 'Account Balance';
    if (m.contains('auto') || m.contains('balance') || m.contains('wallet') || m.contains('account')) {
      return 'Account Balance';
    }
    if (m.contains('card') || m.contains('stripe')) return 'Card (Stripe)';
    if (m.contains('upi')) return 'UPI';
    if (m.contains('cash')) return 'Cash';
    return '${method[0].toUpperCase()}${method.substring(1)}';
  }

  /// The date to show as "when": paid date, else created date, else due date.
  DateTime get displayDate => paidDate ?? createdAt ?? dueDate;

  /// Receipt number shown to the customer.
  String get receiptNumber =>
      reference.isNotEmpty ? reference : (stripeReference.isNotEmpty ? stripeReference : id);

  factory PaymentEntity.fromJson(Map<String, dynamic> json) {
    final loanRaw = pickFirst(json, const ['loanId', 'loan', 'applicationId']);
    String loanId;
    String loanName = '';
    if (loanRaw is Map) {
      final loanMap = Map<String, dynamic>.from(loanRaw);
      loanId = toStr(pickFirst(loanMap, const ['_id', 'id']));
      loanName = toStr(
        pickFirst(loanMap, const ['productName', 'name', 'applicationNumber']),
      );
    } else {
      loanId = toStr(loanRaw);
    }
    if (loanName.isEmpty) {
      loanName = toStr(pickFirst(json, const ['productName', 'loanName']));
    }

    // Backend Payment model stores paymentMethod as { type: "card", brand: "visa", last4: "4242" }
    final methodRaw = pickFirst(json, const ['method', 'paymentMethod', 'mode', 'paymentMode']);
    String method = '';
    String cardBrand = '';
    String cardLast4 = '';
    if (methodRaw is Map) {
      final methodMap = Map<String, dynamic>.from(methodRaw);
      method = toStr(pickFirst(methodMap, const ['type', 'method', 'channel']));
      cardBrand = toStr(methodMap['brand']);
      cardLast4 = toStr(methodMap['last4']);
    } else {
      method = toStr(methodRaw);
    }

    final receipt = toStr(pickFirst(json, const ['receiptNumber', 'receipt']));
    final stripeRef = toStr(
      pickFirst(json, const ['transactionReference', 'transactionId', 'paymentIntentId', 'reference']),
    );
    final purpose = toStr(json['purpose']);
    final pLower = purpose.toLowerCase();
    final PaymentCategory cat;
    String defaultTitle = '';
    bool? creditFlag;
    if (pLower.contains('topup') || pLower.contains('top_up')) {
      cat = PaymentCategory.topUp;
      defaultTitle = 'Add Money';
      creditFlag = true;
    } else if (pLower.contains('transfer')) {
      cat = PaymentCategory.transfer;
      defaultTitle = 'Money Transfer';
      creditFlag = false;
    } else if (pLower.contains('withdraw')) {
      cat = PaymentCategory.withdrawal;
      defaultTitle = 'Cash Withdrawal';
      creditFlag = false;
    } else if (pLower.contains('deposit') || pLower.contains('fd')) {
      cat = PaymentCategory.deposit;
    } else {
      cat = PaymentCategory.emi;
      creditFlag = false;
    }

    final accMap = asMap(json['account']);

    return PaymentEntity(
      id: toStr(pickFirst(json, const ['id', '_id'])),
      loanId: loanId,
      amount: toDouble(
        pickFirst(json, const ['amount', 'amountPaid', 'paidAmount', 'totalAmount']),
      ),
      status: toStr(pickFirst(json, const ['status', 'paymentStatus'])),
      dueDate: toDate(pickFirst(json, const ['dueDate', 'date', 'paymentDate', 'createdAt'])) ??
          DateTime.now(),
      paidDate: toDate(
        pickFirst(json, const ['paidDate', 'paidAt', 'completedAt', 'paymentDate']),
      ),
      loanName: loanName,
      installmentNo: toInt(
        pickFirst(json, const ['installmentNo', 'installmentNumber', 'emiNo']),
      ),
      method: method,
      cardBrand: cardBrand,
      cardLast4: cardLast4,
      reference: receipt.isNotEmpty ? receipt : stripeRef,
      stripeReference: stripeRef,
      failureReason: toStr(json['failureReason']),
      purpose: purpose,
      lateFee: toDouble(pickFirst(json, const ['lateFee', 'penalty'])),
      createdAt: toDate(json['createdAt']),
      category: cat,
      title: toStr(pickFirst(json, const ['title', 'description']), defaultTitle),
      isCredit: creditFlag,
      accountNumber: toStr(pickFirst(accMap, const ['accountNumber'])),
      branch: toStr(pickFirst(accMap, const ['branch'])),
    );
  }

  factory PaymentEntity.fromTransferJson(Map<String, dynamic> json) {
    final type = toStr(json['type']).toLowerCase();
    final isCredit = type == 'credit';
    final receipt = toStr(pickFirst(json, const ['fullReceiptNumber', 'receiptNumber']));
    final remarks = toStr(json['remarks']);
    final branch = toStr(json['branch']);
    final accNo = toStr(json['accountNumber']);
    final ts = toDate(pickFirst(json, const ['timestamp', 'completedAt', 'createdAt'])) ??
        DateTime.now();

    return PaymentEntity(
      id: toStr(pickFirst(json, const ['transactionId', 'id', '_id']), receipt),
      loanId: '',
      amount: toDouble(json['amount']),
      status: toStr(json['status'], 'completed'),
      dueDate: ts,
      paidDate: ts,
      createdAt: ts,
      method: toStr(json['paymentMethod'], 'card'),
      reference: receipt.isNotEmpty ? receipt : toStr(json['receiptNumber']),
      stripeReference: toStr(json['receiptNumber']),
      failureReason: toStr(json['failureReason']),
      purpose: 'c2c_transfer',
      category: PaymentCategory.transfer,
      title: remarks.isNotEmpty
          ? remarks
          : (isCredit ? 'Money Received' : 'Money Transfer'),
      subtitle: [
        if (accNo.isNotEmpty) 'A/C $accNo',
        if (branch.isNotEmpty) branch,
      ].join(' • '),
      isCredit: isCredit,
      accountNumber: accNo,
      branch: branch,
      balanceAfter: json['updatedBalance'] is num
          ? (json['updatedBalance'] as num).toDouble()
          : null,
    );
  }

  factory PaymentEntity.fromTopUpJson(Map<String, dynamic> json) {
    final accMap = asMap(json['account']);
    final pmMap = asMap(json['paymentMethod']);
    final receipt = toStr(json['receiptNumber']);
    final intentId = toStr(pickFirst(json, const ['paymentIntentId', 'id', '_id']));
    final ts = toDate(pickFirst(json, const ['completedAt', 'initiatedAt', 'createdAt', 'date'])) ??
        DateTime.now();

    return PaymentEntity(
      id: intentId.isNotEmpty ? intentId : receipt,
      loanId: '',
      amount: toDouble(pickFirst(json, const ['amount', 'amountPaid'])),
      status: toStr(pickFirst(json, const ['status', 'paymentStatus']), 'pending'),
      dueDate: ts,
      paidDate: toDate(json['completedAt']),
      createdAt: toDate(pickFirst(json, const ['initiatedAt', 'createdAt'])) ?? ts,
      method: toStr(pmMap['type'], 'card'),
      cardBrand: toStr(pmMap['brand']),
      cardLast4: toStr(pmMap['last4']),
      reference: receipt.isNotEmpty ? receipt : intentId,
      stripeReference: intentId,
      failureReason: toStr(json['failureReason']),
      purpose: 'account_topup',
      category: PaymentCategory.topUp,
      title: toStr(json['description'], 'Add Money via Card'),
      subtitle: accMap.isNotEmpty
          ? 'A/C ${toStr(accMap['accountNumber'])} (${toStr(accMap['accountType'], 'savings')})'
          : '',
      isCredit: true,
      accountNumber: toStr(accMap['accountNumber']),
      branch: toStr(accMap['branch']),
      balanceAfter: json['balanceAfter'] is num
          ? (json['balanceAfter'] as num).toDouble()
          : null,
    );
  }

  factory PaymentEntity.fromLedgerJson(Map<String, dynamic> json) {
    final meta = asMap(json['meta']);
    final type = toStr(json['type']).toLowerCase();
    final txnType = toStr(pickFirst(json, const ['transactionType', 'category'])).toLowerCase();
    final rawCat = toStr(meta['category'], txnType).toLowerCase();
    final desc = toStr(pickFirst(json, const ['description', 'title']), 'Account Transaction');
    final receipt = toStr(pickFirst(json, const ['receiptNumber']) ?? meta['receiptNumber']);
    final refType = toStr(json['refType']);
    final ts = toDate(pickFirst(json, const ['date', 'createdAt', 'postedAt'])) ?? DateTime.now();

    final PaymentCategory category;
    bool isCredit = false;
    String method = 'account';
    String defaultTitle = desc;

    if (type == 'withdrawal' || txnType == 'withdrawal' || rawCat == 'withdrawal' || receipt.startsWith('FLWWD')) {
      category = PaymentCategory.withdrawal;
      isCredit = false;
      method = 'cash';
    } else if (type == 'emi' || rawCat == 'emi' || refType == 'LoanApplication' || receipt.startsWith('FLWRP') || receipt.startsWith('FLWEMI') || receipt.startsWith('FLWCLS')) {
      category = PaymentCategory.emi;
      isCredit = type == 'credit' || desc.toLowerCase().contains('disburs');
      final provider = toStr(meta['provider']).toLowerCase();
      method = provider.contains('stripe') ? 'card' : 'account';
    } else if (rawCat.contains('transfer') || receipt.startsWith('FLWTR') || desc.toLowerCase().startsWith('sent to ') || desc.toLowerCase().startsWith('received from ')) {
      category = PaymentCategory.transfer;
      isCredit = type == 'credit' || desc.toLowerCase().startsWith('received');
      method = desc.toLowerCase().contains('stripe') ? 'card' : 'account';
    } else if (rawCat == 'account_topup' || receipt.startsWith('FLWTXN')) {
      category = PaymentCategory.topUp;
      isCredit = true;
      method = 'card';
    } else {
      category = PaymentCategory.deposit;
      isCredit = type == 'credit' || type == 'deposit' || rawCat == 'cash_deposit';
      method = rawCat == 'cash_deposit' ? 'cash' : 'account';
    }

    final id = toStr(pickFirst(json, const ['id', '_id']), receipt);
    final balRaw = json['balanceAfter'] ?? meta['balanceAfter'];
    final bal = balRaw is num ? balRaw.toDouble() : double.tryParse('${balRaw ?? ''}');

    return PaymentEntity(
      id: id,
      loanId: refType == 'LoanApplication' ? toStr(json['refId']) : '',
      amount: toDouble(json['amount']),
      status: toStr(json['status'], 'completed'),
      dueDate: ts,
      paidDate: ts,
      createdAt: ts,
      method: method,
      reference: receipt.isNotEmpty ? receipt : id,
      stripeReference: toStr(meta['transactionId'] ?? meta['gatewayTransactionId']),
      purpose: rawCat,
      category: category,
      title: defaultTitle,
      isCredit: isCredit,
      balanceAfter: bal,
    );
  }

  factory PaymentEntity.fromRepaymentHistoryJson(
    Map<String, dynamic> json, {
    required String loanId,
    String loanName = '',
  }) {
    final gw = asMap(json['gateway']);
    final rawResp = asMap(gw['rawResponse']);
    final receipt = toStr(
      pickFirst(json, const ['receiptNumber', 'receipt', 'reference']) ??
          pickFirst(gw, const ['receiptNumber']) ??
          pickFirst(rawResp, const ['receiptNumber']),
    );
    final txId = toStr(pickFirst(json, const ['transactionId']) ?? gw['transactionId']);
    final instNo = toInt(pickFirst(json, const ['installmentNo', 'installmentNumber', 'emiNo']));
    final paidAt = toDate(pickFirst(json, const ['paidOn', 'paidAt', 'paidDate', 'paymentDate', 'createdAt', 'date']));
    final dueAt = toDate(pickFirst(json, const ['dueDate', 'due_date'])) ?? paidAt ?? DateTime.now();

    return PaymentEntity(
      id: toStr(pickFirst(json, const ['_id', 'id']), '${loanId}_$instNo'),
      loanId: loanId,
      loanName: loanName,
      amount: toDouble(pickFirst(json, const ['paidAmount', 'amountPaid', 'amount', 'emiAmount'])),
      status: toStr(json['status'], 'paid'),
      dueDate: dueAt,
      paidDate: paidAt,
      createdAt: paidAt ?? dueAt,
      installmentNo: instNo,
      method: toStr(pickFirst(json, const ['method', 'paymentMethod', 'mode']) ?? pickFirst(gw, const ['paymentMethod', 'provider']), 'account'),
      reference: receipt.isNotEmpty ? receipt : txId,
      stripeReference: txId,
      purpose: 'loan_repayment',
      lateFee: toDouble(pickFirst(json, const ['lateFee', 'penalty'])),
      category: PaymentCategory.emi,
      title: instNo > 0 ? 'EMI #$instNo' : 'Loan Repayment',
      subtitle: loanName,
      isCredit: false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'loanId': loanId,
      'amount': amount,
      'status': status,
      'dueDate': dueDate.toIso8601String(),
      'paidDate': paidDate?.toIso8601String(),
      'loanName': loanName,
      'installmentNo': installmentNo,
      'method': method,
      'cardBrand': cardBrand,
      'cardLast4': cardLast4,
      'reference': reference,
      'stripeReference': stripeReference,
      'failureReason': failureReason,
      'purpose': purpose,
      'lateFee': lateFee,
      'createdAt': createdAt?.toIso8601String(),
    };
  }
}