import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/repository/loan_management_repository_impl.dart';
import '../../domain/entities/emi_installment_entity.dart';
import '../../domain/entities/loan_application_entity.dart';
import '../../domain/entities/repayment_record_entity.dart';
import '../../domain/repository/loan_management_repository.dart';
import '../controllers/loan_applications_controller.dart';

/// All of the customer's loan applications (under review ... closed).
final loanApplicationsProvider =
    AsyncNotifierProvider<LoanApplicationsController, List<LoanApplicationEntity>>(
  LoanApplicationsController.new,
);

/// Full schedule + loan metadata (NOC, interestType, status) of one loan.
final emiScheduleDetailsProvider = FutureProvider.autoDispose
    .family<LoanScheduleDetails, String>((ref, loanId) {
  return ref.watch(loanManagementRepositoryProvider).fetchScheduleDetails(loanId);
});

/// EMI schedule of one loan.
final emiScheduleProvider = FutureProvider.autoDispose
    .family<List<EmiInstallmentEntity>, String>((ref, loanId) async {
  final details = await ref.watch(emiScheduleDetailsProvider(loanId).future);
  return details.schedule;
});

/// Payment history of one loan (GET /repayments/history/:loanId).
final repaymentHistoryProvider = FutureProvider.autoDispose
    .family<List<RepaymentRecordEntity>, String>((ref, loanId) {
  return ref.watch(loanManagementRepositoryProvider).fetchHistory(loanId);
});

/// Official No Due Certificate (NOC) metadata for one loan (GET /repayments/noc/:loanId).
final nocDetailsProvider = FutureProvider.autoDispose
    .family<NocCertificateEntity, String>((ref, loanId) {
  return ref.watch(loanManagementRepositoryProvider).fetchNocDetails(loanId);
});