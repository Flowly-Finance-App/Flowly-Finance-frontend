import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/utils/api_error.dart';
import '../../../home/presentation/providers/dashboard_provider.dart';
import '../../data/repository/savings_fd_repository_impl.dart';
import '../providers/payments_provider.dart';
import '../providers/savings_fd_provider.dart';

class SavingsFdActionResult {
  final bool ok;
  final String message;
  const SavingsFdActionResult(this.ok, this.message);
}

/// Runs the customer's FD actions (open FD, close FD, send FD info). State is `true` while an action is in flight, so sheets can
/// disable their buttons and show a spinner.
class SavingsFdActionsController extends Notifier<bool> {
  @override
  bool build() => false;

  Future<SavingsFdActionResult> _run(Future<String> Function() action) async {
    if (state) return const SavingsFdActionResult(false, 'Please wait...');
    state = true;
    try {
      final message = await action();
      _refreshData();
      return SavingsFdActionResult(true, message);
    } catch (e) {
      return SavingsFdActionResult(false, apiErrorMessage(e));
    } finally {
      state = false;
    }
  }

  /// After any change, reload everything that shows balances or deposits.
  void _refreshData() {
    ref.invalidate(dashboardProvider);
    ref.invalidate(walletAccountsProvider);
    ref.invalidate(topUpsProvider);
    ref.invalidate(myDepositsProvider);
    ref.invalidate(paymentsProvider);
  }

  Future<SavingsFdActionResult> createFd({
    required String schemeId,
    required double amount,
    required int tenureMonths,
  }) {
    return _run(
      () => ref.read(savingsFdRepositoryProvider).createFd(
            schemeId: schemeId,
            amount: amount,
            tenureMonths: tenureMonths,
          ),
    );
  }

  Future<SavingsFdActionResult> closeFd(String id) {
    return _run(() => ref.read(savingsFdRepositoryProvider).closeFd(id));
  }

  Future<SavingsFdActionResult> submitFdInfo({
    required String id,
    required String message,
  }) {
    return _run(
      () => ref.read(savingsFdRepositoryProvider).submitFdInfo(
            id: id,
            message: message,
          ),
    );
  }
}