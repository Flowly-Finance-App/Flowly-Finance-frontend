import 'dart:math' as math;
import 'due_overview.dart';

/// Early-foreclosure fee shown on the "close loan" card ("Zero Penalty").
///
/// This is display policy only. The amount that is actually charged is decided
/// by the backend when it creates the Stripe PaymentIntent, and the Stripe
/// PaymentSheet shows that final amount before the customer confirms.
const double kEarlyForeclosureFee = 0;

/// What it takes to close a loan in one payment: every unpaid EMI (late fees
/// included) plus the foreclosure fee.
class ForeclosureQuote {
  final int pendingCount;
  final int firstInstallmentNo;
  final int lastInstallmentNo;

  /// Sum of all unpaid EMIs including late fees.
  final double installmentsTotal;

  /// Late fees already inside [installmentsTotal].
  final double lateFees;
  final double foreclosureFee;

  const ForeclosureQuote({
    required this.pendingCount,
    required this.firstInstallmentNo,
    required this.lastInstallmentNo,
    required this.installmentsTotal,
    required this.lateFees,
    this.foreclosureFee = kEarlyForeclosureFee,
  });

  double get total => installmentsTotal + foreclosureFee;

  /// "#1 to #12", or "#12" when only one EMI is left.
  String get coveredLabel => firstInstallmentNo == lastInstallmentNo
      ? '#$firstInstallmentNo'
      : '#$firstInstallmentNo to #$lastInstallmentNo';

  /// Null when nothing is left to pay.
  static ForeclosureQuote? of(LoanDue due) {
    final unpaid = due.unpaid;
    if (unpaid.isEmpty) return null;
    final numbers = unpaid.map((e) => e.installmentNo);
    return ForeclosureQuote(
      pendingCount: unpaid.length,
      firstInstallmentNo: numbers.reduce(math.min),
      lastInstallmentNo: numbers.reduce(math.max),
      installmentsTotal: due.remainingTotal,
      lateFees: unpaid.fold<double>(0, (sum, e) => sum + e.lateFee),
    );
  }
}