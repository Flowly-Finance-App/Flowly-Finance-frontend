class RecentActivityItemEntity {
  final String id;
  final String title;
  final String date;
  final double amount;
  final bool isCredit;
  final String receiptNumber;
  final String status;
  final String category;
  final String transactionType;
  final String refType;
  final String refId;
  final double? balanceAfter;

  const RecentActivityItemEntity({
    this.id = '',
    required this.title,
    required this.date,
    required this.amount,
    required this.isCredit,
    this.receiptNumber = '',
    this.status = 'completed',
    this.category = 'transfer',
    this.transactionType = '',
    this.refType = '',
    this.refId = '',
    this.balanceAfter,
  });

  factory RecentActivityItemEntity.fromJson(Map<String, dynamic> json) {
    final type = (json['type'] ?? json['transactionType'] ?? '').toString().toLowerCase();
    final isCred = json['isCredit'] == true ||
        type == 'credit' ||
        type == 'deposit' ||
        type == 'topup' ||
        type.contains('receive');

    final rawAmount = json['amount'] is num
        ? (json['amount'] as num).toDouble()
        : double.tryParse(json['amount']?.toString() ?? '0') ?? 0.0;

    final meta = json['meta'] is Map ? Map<String, dynamic>.from(json['meta'] as Map) : const <String, dynamic>{};

    final rawReceipt = json['receiptNumber'] ?? meta['receiptNumber'];
    final receipt = rawReceipt == null ? '' : rawReceipt.toString().trim();

    final rawBalanceAfter = json['balanceAfter'] ?? meta['balanceAfter'];
    final parsedBalanceAfter = rawBalanceAfter is num
        ? rawBalanceAfter.toDouble()
        : double.tryParse(rawBalanceAfter?.toString() ?? '');

    final String desc = json['title']?.toString() ??
        json['description']?.toString() ??
        json['narration']?.toString() ??
        json['type']?.toString() ??
        'Transaction';

    final String d = json['date']?.toString() ?? json['createdAt']?.toString() ?? '';

    return RecentActivityItemEntity(
      id: (json['_id'] ?? json['id'] ?? '').toString(),
      title: desc,
      date: d,
      amount: rawAmount,
      isCredit: isCred,
      receiptNumber: receipt == 'null' ? '' : receipt,
      status: (json['status'] ?? 'completed').toString(),
      category: (json['category'] ?? meta['category'] ?? type).toString(),
      transactionType: (json['transactionType'] ?? meta['transactionType'] ?? type).toString(),
      refType: (json['refType'] ?? '').toString(),
      refId: (json['refId'] ?? '').toString(),
      balanceAfter: parsedBalanceAfter,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'date': date,
      'amount': amount,
      'isCredit': isCredit,
      'receiptNumber': receiptNumber,
      'status': status,
      'category': category,
      'transactionType': transactionType,
      'refType': refType,
      'refId': refId,
      if (balanceAfter != null) 'balanceAfter': balanceAfter,
    };
  }
}

class ActiveLoanSummaryEntity {
  final String id;
  final String productName;
  final String status;
  final double principal;
  final int tenureMonths;
  final double monthlyEMI;
  final double outstandingAmount;
  final double nextEmiAmount;
  final String nextDueDate;

  const ActiveLoanSummaryEntity({
    this.id = '',
    required this.productName,
    required this.status,
    required this.principal,
    required this.tenureMonths,
    required this.monthlyEMI,
    required this.outstandingAmount,
    required this.nextEmiAmount,
    required this.nextDueDate,
  });

  factory ActiveLoanSummaryEntity.fromJson(Map<String, dynamic> json) {
    return ActiveLoanSummaryEntity(
      id: (json['id'] ?? json['_id'] ?? json['loanId'] ?? '').toString(),
      productName: json['productName']?.toString() ?? 'Flowly Loan',
      status: json['status']?.toString() ?? 'active',
      principal: (json['principal'] is num)
          ? (json['principal'] as num).toDouble()
          : (json['loanAmount'] is num)
              ? (json['loanAmount'] as num).toDouble()
              : 0.0,
      tenureMonths: (json['tenureMonths'] is num)
          ? (json['tenureMonths'] as num).toInt()
          : (json['tenure'] is num)
              ? (json['tenure'] as num).toInt()
              : 12,
      monthlyEMI: (json['monthlyEMI'] is num)
          ? (json['monthlyEMI'] as num).toDouble()
          : (json['emiAmount'] is num)
              ? (json['emiAmount'] as num).toDouble()
              : 0.0,
      outstandingAmount: (json['outstandingAmount'] is num) ? (json['outstandingAmount'] as num).toDouble() : 0.0,
      nextEmiAmount: (json['nextEmiAmount'] is num) ? (json['nextEmiAmount'] as num).toDouble() : 0.0,
      nextDueDate: (json['nextDueDate'] ?? json['nextEmiDate'] ?? '').toString(),
    );
  }
}

class DashboardEntity {
  final String userName;
  final double loanAmount;
  final double accountBalance;
  final String accountNumber;
  final String ifscCode;
  final String branch;
  final String accountStatus;
  final String kycStatus;
  final bool isMpinSet;
  final double activeFdTotal;
  final int activeFdCount;
  final ActiveLoanSummaryEntity? activeLoan;
  final List<RecentActivityItemEntity> recentActivity;

  const DashboardEntity({
    required this.userName,
    required this.loanAmount,
    required this.accountBalance,
    required this.accountNumber,
    this.ifscCode = 'FLOW0001001',
    this.branch = 'Kochi Main',
    this.accountStatus = 'active',
    this.kycStatus = 'pending',
    this.isMpinSet = false,
    this.activeFdTotal = 0.0,
    this.activeFdCount = 0,
    this.activeLoan,
    this.recentActivity = const [],
  });

  factory DashboardEntity.fromJson(Map<String, dynamic> json) {
    final account = json['account'] is Map ? json['account'] as Map : {};
    final user = json['user'] is Map ? json['user'] as Map : {};
    final loan = json['activeLoan'] is Map ? json['activeLoan'] as Map : {};
    final fds = json['fds'] is Map ? json['fds'] as Map : {};
    final overview = json['financialOverview'] is Map ? json['financialOverview'] as Map : {};
    final accountSummary = json['accountSummary'] is Map ? json['accountSummary'] as Map : {};
    final accountList = accountSummary['accounts'] is List ? accountSummary['accounts'] as List : [];
    final firstAccount = accountList.isNotEmpty && accountList.first is Map ? accountList.first as Map : {};

    // Compute FD total and count
    double fdTotal = 0.0;
    int fdCount = 0;
    if (fds['totalFdPrincipal'] is num) {
      fdTotal = (fds['totalFdPrincipal'] as num).toDouble();
      fdCount = (fds['activeCount'] as num?)?.toInt() ?? 0;
    } else if (overview['totalFDAmount'] is num) {
      fdTotal = (overview['totalFDAmount'] as num).toDouble();
      fdCount = (overview['activeFDCount'] as num?)?.toInt() ?? 0;
    }

    // Account Balance
    double balance = 0.0;
    if (json['totalBalance'] is num) {
      balance = (json['totalBalance'] as num).toDouble();
    } else if (accountSummary['totalBalance'] is num) {
      balance = (accountSummary['totalBalance'] as num).toDouble();
    } else if (firstAccount['balance'] is num) {
      balance = (firstAccount['balance'] as num).toDouble();
    } else if (account['balance'] is num) {
      balance = (account['balance'] as num).toDouble();
    } else if (json['accountBalance'] is num) {
      balance = (json['accountBalance'] as num).toDouble();
    }

    // Outstanding Loan
    double outstandingLoan = 0.0;
    if (loan['outstandingAmount'] is num) {
      outstandingLoan = (loan['outstandingAmount'] as num).toDouble();
    } else if (json['loanAmount'] is num) {
      outstandingLoan = (json['loanAmount'] as num).toDouble();
    }

    // Transactions / recent activity
    List<RecentActivityItemEntity> items = [];
    final rawTxns = json['recentTransactions'] ?? json['recentActivity'];
    if (rawTxns is List) {
      items = rawTxns
          .whereType<Map>()
          .map((e) => RecentActivityItemEntity.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    }

    final rawAccNum = (firstAccount['accountNumber'] ?? account['accountNumber'] ?? json['accountNumber'] ?? '').toString();
    final kyc = (user['kycStatus'] ?? json['kycStatus'] ?? 'pending').toString();
    final accNum = rawAccNum.isNotEmpty ? rawAccNum : (kyc == 'verified' ? 'Active' : 'Pending KYC');

    return DashboardEntity(
      userName: json['userName']?.toString() ?? user['name']?.toString() ?? 'Customer',
      loanAmount: outstandingLoan,
      accountBalance: balance,
      accountNumber: accNum,
      ifscCode: (firstAccount['ifscCode'] ?? account['ifscCode'] ?? json['ifscCode'] ?? 'FLOW0001001').toString(),
      branch: (firstAccount['branch'] ?? account['branch'] ?? json['branch'] ?? 'Kochi Main').toString(),
      accountStatus: (firstAccount['status'] ?? account['status'] ?? user['status'] ?? 'active').toString(),
      kycStatus: kyc,
      isMpinSet: user['isMpinSet'] == true || json['isMpinSet'] == true,
      activeFdTotal: fdTotal,
      activeFdCount: fdCount,
      activeLoan: loan.isNotEmpty ? ActiveLoanSummaryEntity.fromJson(Map<String, dynamic>.from(loan)) : null,
      recentActivity: items,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'userName': userName,
      'loanAmount': loanAmount,
      'accountBalance': accountBalance,
      'accountNumber': accountNumber,
      'ifscCode': ifscCode,
      'branch': branch,
      'accountStatus': accountStatus,
      'kycStatus': kycStatus,
      'isMpinSet': isMpinSet,
      'activeFdTotal': activeFdTotal,
      'activeFdCount': activeFdCount,
      'recentActivity': recentActivity.map((e) => e.toJson()).toList(),
    };
  }
}

typedef DashboardModel = DashboardEntity;
typedef RecentActivityItem = RecentActivityItemEntity;
