import 'dart:math';

/// Result of an EMI calculation (reducing-balance formula, same as the
/// existing Loan Calculator screen).
class EmiBreakdown {
  final double emi;
  final double totalInterest;
  final double totalPayable;

  const EmiBreakdown({
    required this.emi,
    required this.totalInterest,
    required this.totalPayable,
  });

  static const zero = EmiBreakdown(emi: 0, totalInterest: 0, totalPayable: 0);

  factory EmiBreakdown.calculate({
    required double principal,
    required double annualRatePercent,
    required int months,
  }) {
    if (principal <= 0 || months <= 0) return zero;

    final monthlyRate = annualRatePercent / 12 / 100;
    final double emi;
    if (monthlyRate <= 0) {
      emi = principal / months;
    } else {
      final factor = pow(1 + monthlyRate, months).toDouble();
      emi = (principal * monthlyRate * factor) / (factor - 1);
    }
    final totalPayable = emi * months;
    return EmiBreakdown(
      emi: emi,
      totalInterest: totalPayable - principal,
      totalPayable: totalPayable,
    );
  }
}