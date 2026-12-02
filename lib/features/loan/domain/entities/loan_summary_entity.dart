class LoanSummaryEntity {
  final String loanId;
  final double loanAmount;
  final double outstandingAmount;
  final double emiAmount;
  final double interestRate;
  final int tenureMonths;
  final String nextEmiDate;

  const LoanSummaryEntity({
    required this.loanId,
    required this.loanAmount,
    required this.outstandingAmount,
    required this.emiAmount,
    required this.interestRate,
    required this.tenureMonths,
    required this.nextEmiDate,
  });

  factory LoanSummaryEntity.fromJson(Map<String, dynamic> json) {
    // The backend names these differently in different endpoints
    // (e.g. dashboard uses principal / monthlyEMI / nextDueDate), so accept both.
    return LoanSummaryEntity(
      loanId: _pick(json, ['loanId', 'id', 'applicationId'])?.toString() ?? '',
      loanAmount: _toDouble(_pick(json, ['loanAmount', 'principal', 'amount'])),
      outstandingAmount: _toDouble(_pick(json, ['outstandingAmount', 'outstanding'])),
      emiAmount: _toDouble(_pick(json, ['emiAmount', 'monthlyEMI', 'monthlyEmi', 'emi'])),
      interestRate: _toDouble(_pick(json, ['interestRate', 'rate'])),
      tenureMonths: _toInt(_pick(json, ['tenureMonths', 'tenure'])),
      nextEmiDate:
          _pick(json, ['nextEmiDate', 'nextDueDate'])?.toString() ?? '',
    );
  }

  /// First non-null value among [keys], or null.
  static dynamic _pick(Map<String, dynamic> json, List<String> keys) {
    for (final key in keys) {
      final value = json[key];
      if (value != null) return value;
    }
    return null;
  }

  static double _toDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0.0;
  }

  static int _toInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  Map<String, dynamic> toJson() {
    return {
      'loanId': loanId,
      'loanAmount': loanAmount,
      'outstandingAmount': outstandingAmount,
      'emiAmount': emiAmount,
      'interestRate': interestRate,
      'tenureMonths': tenureMonths,
      'nextEmiDate': nextEmiDate,
    };
  }
}

typedef LoanSummary = LoanSummaryEntity;