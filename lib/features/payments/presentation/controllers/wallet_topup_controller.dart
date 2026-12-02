import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/utils/api_error.dart';
import '../../../home/presentation/providers/dashboard_provider.dart';
import '../../data/repository/wallet_topup_repository_impl.dart';
import '../../data/services/stripe_payment_service.dart';
import '../../domain/entities/topup_entities.dart';
import '../providers/savings_fd_provider.dart';

/// Where the Add Money flow currently is.
enum TopUpPhase {
  idle,
  creatingIntent, // POST /wallet/topup/intent
  awaitingPayment, // Stripe PaymentSheet is open
  verifying, // waiting for the backend to credit the account
  succeeded,
  pendingConfirmation, // paid, but the credit has not shown up yet
  failed,
  cancelled,
}

class TopUpFlowState {
  final TopUpPhase phase;
  final double amount;
  final String? message;

  const TopUpFlowState({
    this.phase = TopUpPhase.idle,
    this.amount = 0,
    this.message,
  });

  /// The card step is in progress; the screen must not start another one.
  bool get isBusy =>
      phase == TopUpPhase.creatingIntent || phase == TopUpPhase.awaitingPayment;

  /// Anything still running, including the final credit check.
  bool get isWorking => isBusy || phase == TopUpPhase.verifying;
}

/// Runs a wallet top-up:
///   1. POST /wallet/topup/intent               -> PaymentIntent client secret
///   2. Stripe PaymentSheet                     -> customer pays by card
///   3. GET  /wallet/topups/:paymentIntentId/status, until it is credited
///
/// The card being charged and the balance being credited are two different
/// moments (the backend credits via Stripe's webhook), so step 3 polls for a
/// short while instead of assuming success.
class WalletTopUpController extends Notifier<TopUpFlowState> {
  static const Duration _pollInterval = Duration(seconds: 2);
  static const int _maxPolls = 10;

  @override
  TopUpFlowState build() => const TopUpFlowState();

  /// Clears a finished attempt so the sheet starts fresh.
  void reset() {
    if (state.isWorking) return;
    state = const TopUpFlowState();
  }

  Future<void> start(double amount) async {
    if (state.isWorking) return;

    final repo = ref.read(walletTopUpRepositoryProvider);
    state = TopUpFlowState(phase: TopUpPhase.creatingIntent, amount: amount);

    // 1. Ask the backend for a PaymentIntent.
    final TopUpIntentEntity intent;
    try {
      intent = await repo.createIntent(amount: amount);
    } catch (e) {
      state = TopUpFlowState(
        phase: TopUpPhase.failed,
        amount: amount,
        message: apiErrorMessage(e),
      );
      return;
    }

    // Only look in the wallet config when neither the intent nor the build
    // supplied a publishable key.
    var fallbackKey = '';
    if (StripePaymentService.resolveKey(fromBackend: intent.publishableKey).isEmpty) {
      try {
        fallbackKey = await repo.fetchPublishableKey();
      } catch (_) {
        // Handled below: the service reports that card payments are not set up.
      }
    }

    // 2. Let the customer pay in the Stripe PaymentSheet.
    state = TopUpFlowState(phase: TopUpPhase.awaitingPayment, amount: amount);
    final TopUpSheetResult sheetResult;
    try {
      sheetResult = await ref.read(stripePaymentServiceProvider).pay(
            intent: intent,
            fallbackPublishableKey: fallbackKey,
          );
    } on TopUpPaymentException catch (e) {
      _refreshData();
      state = TopUpFlowState(
        phase: TopUpPhase.failed,
        amount: amount,
        message: e.message,
      );
      return;
    }

    if (sheetResult == TopUpSheetResult.cancelled) {
      _refreshData(); // the abandoned attempt may show up in the history
      state = TopUpFlowState(phase: TopUpPhase.cancelled, amount: amount);
      return;
    }

    // 3. The card was charged; wait for the backend to credit the account.
    state = TopUpFlowState(phase: TopUpPhase.verifying, amount: amount);
    final outcome = await _waitForCredit(intent.paymentIntentId);
    _refreshData();

    switch (outcome) {
      case TopUpOutcome.succeeded:
        state = TopUpFlowState(phase: TopUpPhase.succeeded, amount: amount);
      case TopUpOutcome.failed:
        state = TopUpFlowState(
          phase: TopUpPhase.failed,
          amount: amount,
          message: 'We could not confirm this payment. If you were charged and '
              'your balance does not update, please contact support.',
        );
      case TopUpOutcome.pending:
        state = TopUpFlowState(phase: TopUpPhase.pendingConfirmation, amount: amount);
    }
  }

  /// Polls the status endpoint until the top-up is settled or time runs out.
  /// A failed poll (e.g. a brief network drop) is not a failed payment, so it
  /// is simply retried.
  Future<TopUpOutcome> _waitForCredit(String paymentIntentId) async {
    if (paymentIntentId.isEmpty) return TopUpOutcome.pending;
    final repo = ref.read(walletTopUpRepositoryProvider);

    for (var attempt = 0; attempt < _maxPolls; attempt++) {
      try {
        final status = await repo.fetchStatus(paymentIntentId);
        if (status.outcome != TopUpOutcome.pending) return status.outcome;
      } catch (_) {
        // Keep polling.
      }
      if (attempt < _maxPolls - 1) await Future<void>.delayed(_pollInterval);
    }
    return TopUpOutcome.pending;
  }

  /// Reload everything that shows the balance or the top-up history.
  void _refreshData() {
    ref.invalidate(dashboardProvider);
    ref.invalidate(walletAccountsProvider);
    ref.invalidate(topUpsProvider);
  }
}