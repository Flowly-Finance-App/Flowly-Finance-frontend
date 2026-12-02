
import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/api_error.dart';
import '../../../home/presentation/providers/dashboard_provider.dart';
import '../../../payments/data/services/emi_card_payment_service.dart';
import '../../../payments/presentation/providers/account_transactions_provider.dart';
import '../../../payments/presentation/providers/due_overview_provider.dart';
import '../../../payments/presentation/providers/payments_provider.dart';
import '../../../payments/presentation/providers/savings_fd_provider.dart';
import '../../data/repository/loan_management_repository_impl.dart';
import '../../domain/entities/loan_document_upload.dart';
import '../../domain/repository/loan_management_repository.dart';
import '../providers/loan_management_providers.dart';
import '../providers/loan_summary_provider.dart';

class LoanActionResult {
  final bool ok;
  final String message;
  final LoanRepaymentOutcome? outcome;

  const LoanActionResult(this.ok, this.message, {this.outcome});
}

class LoanActionsController extends Notifier<bool> {
  @override
  bool build() => false;

  Future<LoanActionResult> _run(
    Future<String> Function() action, {
    String? loanId,
  }) async {
    if (state) {
      return const LoanActionResult(false, 'Please wait...');
    }

    state = true;

    try {
      final message = await action();
      _refreshData(loanId);

      return LoanActionResult(true, message);
    } catch (e) {
      unawaited(
        ref.read(loanApplicationsProvider.notifier).refresh(),
      );

      return LoanActionResult(false, apiErrorMessage(e));
    } finally {
      state = false;
    }
  }

  Future<LoanActionResult> _runRepayment(
    Future<LoanRepaymentOutcome> Function() action, {
    required String loanId,
  }) async {
    if (state) {
      return const LoanActionResult(false, 'Please wait...');
    }

    state = true;

    try {
      final outcome = await action();
      _refreshData(loanId);

      return LoanActionResult(true, outcome.message, outcome: outcome);
    } catch (e) {
      // Refresh even on failure so any partial / server-verified status change
      // (for example, card charged before confirm failed) stays accurate.
      _refreshData(loanId);

      return LoanActionResult(false, apiErrorMessage(e));
    } finally {
      state = false;
    }
  }

  void _refreshData(String? loanId) {
    unawaited(
      ref.read(loanApplicationsProvider.notifier).refresh(),
    );

    ref.invalidate(loanSummaryProvider);
    ref.invalidate(dashboardProvider);
    ref.invalidate(paymentsProvider);
    ref.invalidate(dueOverviewProvider);
    ref.invalidate(walletAccountsProvider);
    ref.invalidate(accountTransactionsProvider);

    if (loanId != null) {
      ref.invalidate(emiScheduleDetailsProvider(loanId));
      ref.invalidate(emiScheduleProvider(loanId));
      ref.invalidate(repaymentHistoryProvider(loanId));
      ref.invalidate(digitalLoanPaymentsProvider(loanId));
      ref.invalidate(nocDetailsProvider(loanId));
    }
  }

  Future<LoanActionResult> acceptSanction(String applicationId) {
    return _run(
      () => ref
          .read(loanManagementRepositoryProvider)
          .acceptSanction(applicationId),
    );
  }

  Future<LoanActionResult> esign({
    required String applicationId,
    required String signerName,
  }) {
    final stamp = DateTime.now().toUtc().toIso8601String();

    final token = base64Url.encode(
      utf8.encode('$signerName|$applicationId|$stamp'),
    );

    return _run(
      () => ref.read(loanManagementRepositoryProvider).esign(
            applicationId: applicationId,
            signatureHash: token,
          ),
    );
  }

  Future<LoanActionResult> uploadDocuments({
    required String applicationId,
    required List<LoanDocumentUpload> files,
    required bool isResubmission,
  }) {
    return _run(
      () => ref.read(loanManagementRepositoryProvider).uploadDocuments(
            applicationId: applicationId,
            files: files,
            isResubmission: isResubmission,
          ),
    );
  }

  /// Pay one EMI using account balance.
  Future<LoanActionResult> payInstallment({
    required String loanId,
    required int installmentNo,
  }) {
    return _runRepayment(
      () => ref
          .read(loanManagementRepositoryProvider)
          .payInstallmentFromBalance(
            loanId: loanId,
            installmentNo: installmentNo,
          ),
      loanId: loanId,
    );
  }

  /// Pay all EMIs using account balance.
  Future<LoanActionResult> payAllDues(String loanId) {
    return _runRepayment(
      () => ref
          .read(loanManagementRepositoryProvider)
          .payAllDuesFromBalance(loanId),
      loanId: loanId,
    );
  }

  /// Pay one EMI using card.
  Future<LoanActionResult> payInstallmentByCard({
    required String loanId,
    required int installmentNo,
  }) {
    return _runRepayment(
      () => ref.read(emiCardPaymentServiceProvider).payInstallment(
            loanId: loanId,
            installmentNo: installmentNo,
          ),
      loanId: loanId,
    );
  }

  /// Pay all EMIs using card.
  Future<LoanActionResult> payAllDuesByCard({
    required String loanId,
    required double amount,
  }) {
    return _runRepayment(
      () => ref.read(emiCardPaymentServiceProvider).payAllDues(
            loanId: loanId,
            amount: amount,
          ),
      loanId: loanId,
    );
  }

  Future<LoanActionResult> applyForNoc(String loanId, {String? requestNote}) {
    return _run(
      () => ref
          .read(loanManagementRepositoryProvider)
          .applyForNoc(loanId, requestNote: requestNote),
      loanId: loanId,
    );
  }
}
