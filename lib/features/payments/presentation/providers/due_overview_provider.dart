import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/utils/api_error.dart';
import '../../../loan/domain/entities/loan_application_entity.dart';
import '../../../loan/presentation/providers/loan_management_providers.dart';
import '../../domain/entities/due_overview.dart';

/// EMI schedule of every active or closed loan, for the Payments / Repayment Center.
///
/// Mirrors the customer website (/repayments): includes `disbursed`, `active`,
/// `approved` (when a repayment schedule exists), and `closed` (for NOC & receipts).
/// Watching `loanApplicationsProvider` and each loan's schedule refreshes this
/// automatically whenever an EMI is paid or a NOC is requested.
final dueOverviewProvider = FutureProvider.autoDispose<DueOverview>((ref) async {
  final apps = await ref.watch(loanApplicationsProvider.future);
  final eligible = apps
      .where(
        (a) => a.isActive || a.isClosed || a.stage == LoanStage.approved,
      )
      .toList();

  final loans = <LoanDue>[];
  for (final loan in eligible) {
    try {
      final details =
          await ref.watch(emiScheduleDetailsProvider(loan.id).future);
      // Skip legacy `approved` loans that have not had a schedule generated yet.
      if (loan.stage == LoanStage.approved && details.schedule.isEmpty) {
        continue;
      }
      final enrichedLoan = LoanApplicationEntity(
        id: loan.id,
        applicationNumber: loan.applicationNumber,
        productName: loan.productName,
        status: details.status.isNotEmpty ? details.status : loan.status,
        stage: details.status.isNotEmpty
            ? loanStageFromStatus(details.status)
            : loan.stage,
        requestedAmount: loan.requestedAmount,
        sanctionedAmount: loan.sanctionedAmount,
        interestRate: loan.interestRate,
        interestType: details.interestType.isNotEmpty
            ? details.interestType
            : loan.interestType,
        tenureMonths: loan.tenureMonths,
        emiAmount: loan.emiAmount,
        outstandingAmount: loan.outstandingAmount,
        installmentsPaid: loan.installmentsPaid,
        overdueInstallments: loan.overdueInstallments,
        appliedOn: loan.appliedOn,
        nextDueDate: loan.nextDueDate,
        remarks: loan.remarks,
        requestedDocuments: loan.requestedDocuments,
        documents: loan.documents,
        nocCertificate:
            details.nocCertificate.status != NocStatus.notRequested ||
                    details.nocCertificate.certificateNumber.isNotEmpty
                ? details.nocCertificate
                : loan.nocCertificate,
      );
      loans.add(LoanDue(loan: enrichedLoan, schedule: details.schedule));
    } catch (e) {
      if (loan.stage == LoanStage.approved) continue;
      loans.add(LoanDue(loan: loan, schedule: const [], error: apiErrorMessage(e)));
    }
  }
  return DueOverview(loans);
});