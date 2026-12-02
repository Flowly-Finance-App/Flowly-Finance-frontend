import 'dart:async';
import 'package:flowly_finance_app/features/home/presentation/providers/transfer_data_providers.dart';
import 'package:flowly_finance_app/features/home/presentation/widgets/transfer_json.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/utils/api_error.dart';
import '../../../home/presentation/providers/dashboard_provider.dart';
import '../../../payments/data/services/stripe_payment_service.dart';
import '../../../payments/domain/entities/topup_entities.dart';
import '../../../payments/presentation/providers/account_transactions_provider.dart';
import '../../../payments/presentation/providers/savings_fd_provider.dart';
import '../../data/repository/transfer_repository_impl.dart';
import '../../domain/entities/transfer_entities.dart';

/// Where the transfer currently is.
enum TransferPhase {
  idle,
  creating, // POST /transfers/stripe/intent
  awaitingPayment, // Stripe PaymentSheet is open
  verifying, // waiting for the backend to settle the transfer
  succeeded,
  pending, // sent, but not confirmed yet
  failed,
  cancelled,
}

class TransferFlowState {
  final TransferPhase phase;
  final double amount;
  final String receiptNumber;
  final String message;

  /// The server said a one-time code is needed (so the screen shows the OTP
  /// field even if the amount looked small).
  final bool otpRequired;

  const TransferFlowState({
    this.phase = TransferPhase.idle,
    this.amount = 0,
    this.receiptNumber = '',
    this.message = '',
    this.otpRequired = false,
  });

  bool get isWorking =>
      phase == TransferPhase.creating ||
      phase == TransferPhase.awaitingPayment ||
      phase == TransferPhase.verifying;
}

/// Runs a transfer:
///   1. POST /transfers/stripe/intent               (MPIN, OTP above Rs. 2,000)
///   2. Stripe PaymentSheet, when the backend asks for a payment
///   3. GET  /transfers/stripe/status/:paymentIntentId  until it is settled,
///      then POST /transfers/stripe/confirm if the backend has not settled it
///      by itself.
///
/// The money moving and this app hearing about it are different moments, so
/// step 3 checks for a short while instead of assuming success.
class TransferController extends Notifier<TransferFlowState> {
  static const Duration _pollInterval = Duration(seconds: 2);
  static const int _pollsBeforeConfirm = 5;
  static const int _pollsAfterConfirm = 3;

  @override
  TransferFlowState build() => const TransferFlowState();

  void reset() {
    if (state.isWorking) return;
    state = const TransferFlowState();
  }

  Future<void> start({
    required String toAccountNumber,
    required double amount,
    required String mpin,
    String otp = '',
    String remarks = '',
    String toAccountId = '',
  }) async {
    if (state.isWorking) return;
    final repo = ref.read(transferRepositoryProvider);

    state = TransferFlowState(phase: TransferPhase.creating, amount: amount);

    // 1. Ask the backend to start the transfer.
    final Map<String, dynamic> response;
    try {
      response = await repo.createStripeTransfer(
        toAccountNumber: toAccountNumber,
        amount: amount,
        mpin: mpin,
        otp: otp,
        remarks: remarks,
        toAccountId: toAccountId,
      );
    } catch (e) {
      final message = apiErrorMessage(e);
      state = TransferFlowState(
        phase: TransferPhase.failed,
        amount: amount,
        message: message,
        otpRequired: message.toLowerCase().contains('otp'),
      );
      return;
    }

    final intent = TopUpIntentEntity.fromJson(response);
    final direct = TransferStatusEntity.fromJson(response);
    var receipt = receiptFrom(response);

    // The backend finished the transfer without a card step.
    if (intent.clientSecret.isEmpty) {
      if (direct.outcome == TransferOutcome.succeeded || receipt.isNotEmpty) {
        _finish(TransferPhase.succeeded, amount, receipt);
        return;
      }
      if (direct.outcome == TransferOutcome.failed) {
        state = TransferFlowState(
          phase: TransferPhase.failed,
          amount: amount,
          message: direct.message.isNotEmpty ? direct.message : 'The transfer could not be completed.',
        );
        return;
      }
      if (intent.paymentIntentId.isEmpty) {
        _finish(TransferPhase.pending, amount, receipt);
        return;
      }
    }

    // 2. Payment in the Stripe PaymentSheet.
    if (intent.clientSecret.isNotEmpty) {
      state = TransferFlowState(phase: TransferPhase.awaitingPayment, amount: amount);
      final TopUpSheetResult sheet;
      try {
        sheet = await ref.read(stripePaymentServiceProvider).pay(intent: intent);
      } on TopUpPaymentException catch (e) {
        _refreshData();
        state = TransferFlowState(
          phase: TransferPhase.failed,
          amount: amount,
          message: e.message,
        );
        return;
      }
      if (sheet == TopUpSheetResult.cancelled) {
        _refreshData();
        state = TransferFlowState(phase: TransferPhase.cancelled, amount: amount);
        return;
      }
    }

    // 3. Wait until the backend has settled the transfer.
    state = TransferFlowState(phase: TransferPhase.verifying, amount: amount);
    final id = intent.paymentIntentId;
    var status = await _poll(id, _pollsBeforeConfirm);

    if (status != null && status.outcome == TransferOutcome.pending && id.isNotEmpty) {
      try {
        // Not settled yet: ask the backend to confirm it now.
        final confirmed = await repo.confirmStripeTransfer(id);
        if (confirmed.receiptNumber.isNotEmpty) receipt = confirmed.receiptNumber;
        if (confirmed.outcome != TransferOutcome.pending) status = confirmed;
      } catch (_) {
        // Keep checking below.
      }
      if (status!.outcome == TransferOutcome.pending) {
        status = await _poll(id, _pollsAfterConfirm) ?? status;
      }
    }

    if (status != null && status.receiptNumber.isNotEmpty) receipt = status.receiptNumber;
    switch (status?.outcome ?? TransferOutcome.pending) {
      case TransferOutcome.succeeded:
        _finish(TransferPhase.succeeded, amount, receipt);
      case TransferOutcome.failed:
        _refreshData();
        state = TransferFlowState(
          phase: TransferPhase.failed,
          amount: amount,
          message: 'The transfer could not be confirmed. If money was taken from '
              'you and it does not come back, please contact support.',
        );
      case TransferOutcome.pending:
        _finish(TransferPhase.pending, amount, receipt);
    }
  }

  /// Checks the status a few times. A failed check (a brief network drop) is
  /// not a failed transfer, so it is simply tried again.
  Future<TransferStatusEntity?> _poll(String paymentIntentId, int attempts) async {
    if (paymentIntentId.isEmpty) return null;
    final repo = ref.read(transferRepositoryProvider);
    TransferStatusEntity? last;

    for (var i = 0; i < attempts; i++) {
      try {
        last = await repo.fetchStripeStatus(paymentIntentId);
        if (last.outcome != TransferOutcome.pending) return last;
      } catch (_) {
        // Keep polling.
      }
      if (i < attempts - 1) await Future<void>.delayed(_pollInterval);
    }
    return last;
  }

  void _finish(TransferPhase phase, double amount, String receipt) {
    _refreshData();
    state = TransferFlowState(phase: phase, amount: amount, receiptNumber: receipt);
  }

  /// Reload everything that shows the balance or the transfers.
  void _refreshData() {
    ref.invalidate(dashboardProvider);
    ref.invalidate(walletAccountsProvider);
    ref.invalidate(accountTransactionsProvider);
    ref.invalidate(transferHistoryProvider);
  }
}