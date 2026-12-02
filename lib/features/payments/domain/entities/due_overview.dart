import '../../../loan/domain/entities/emi_installment_entity.dart';
import '../../../loan/domain/entities/loan_application_entity.dart';

/// Whole days from today until [due] (negative = overdue). Null when unknown.
int? daysUntilDue(DateTime? due, [DateTime? now]) {
  if (due == null) return null;
  final today = now ?? DateTime.now();
  final a = DateTime.utc(due.year, due.month, due.day);
  final b = DateTime.utc(today.year, today.month, today.day);
  return a.difference(b).inDays;
}

/// EMI position of one active or closed loan.
class LoanDue {
  final LoanApplicationEntity loan;
  final List<EmiInstallmentEntity> schedule;

  /// Set when this loan's schedule could not be loaded.
  final String? error;

  const LoanDue({required this.loan, required this.schedule, this.error});

  List<EmiInstallmentEntity> get unpaid =>
      schedule.where((e) => !e.isPaid).toList();

  List<EmiInstallmentEntity> get paid =>
      schedule.where((e) => e.isPaid).toList();

  int get totalCount => schedule.length;
  int get paidCount => schedule.length - unpaid.length;
  bool get allPaid => schedule.isNotEmpty && unpaid.isEmpty;
  bool get isClosed => loan.isClosed || allPaid;

  EmiInstallmentEntity? get nextEmi {
    final list = unpaid;
    return list.isEmpty ? null : list.first;
  }

  List<EmiInstallmentEntity> overdue([DateTime? now]) =>
      unpaid.where((e) => e.isOverdue(now)).toList();

  /// Everything still to pay on this loan (EMIs + late fees - partial payments).
  double get remainingTotal =>
      isClosed ? 0 : unpaid.fold<double>(0, (sum, e) => sum + e.payable);

  /// Overdue EMIs only.
  double overdueAmount([DateTime? now]) =>
      overdue(now).fold<double>(0, (sum, e) => sum + e.payable);

  int? daysToNextDue([DateTime? now]) => daysUntilDue(nextEmi?.dueDate, now);
}

/// EMI position across all of the customer's active & closed loans.
class DueOverview {
  final List<LoanDue> loans;
  const DueOverview(this.loans);

  bool get isEmpty => loans.isEmpty;

  List<LoanDue> get activeLoans => loans.where((l) => !l.isClosed).toList();
  List<LoanDue> get closedLoans => loans.where((l) => l.isClosed).toList();

  int overdueCount([DateTime? now]) =>
      loans.fold<int>(0, (sum, l) => sum + l.overdue(now).length);

  double overdueAmount([DateTime? now]) =>
      loans.fold<double>(0, (sum, l) => sum + l.overdueAmount(now));

  double get remainingTotal =>
      loans.fold<double>(0, (sum, l) => sum + l.remainingTotal);

  /// The loan whose next EMI falls due first.
  LoanDue? get nextDueLoan {
    LoanDue? best;
    for (final loan in loans) {
      final emi = loan.nextEmi;
      if (emi == null || emi.dueDate == null) continue;
      final current = best?.nextEmi?.dueDate;
      if (best == null || (current != null && emi.dueDate!.isBefore(current))) {
        best = loan;
      }
    }
    return best;
  }
}