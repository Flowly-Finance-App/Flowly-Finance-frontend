import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/repository/savings_fd_repository_impl.dart';
import '../../domain/entities/fixed_deposit_entity.dart';
import '../../domain/entities/savings_account_entity.dart';

/// The customer's savings accounts (GET /wallet/accounts).
final walletAccountsProvider =
    FutureProvider.autoDispose<List<SavingsAccountEntity>>((ref) {
  return ref.watch(savingsFdRepositoryProvider).fetchAccounts();
});

/// Add Money history (GET /wallet/topups).
final topUpsProvider = FutureProvider.autoDispose<List<TopUpEntity>>((ref) {
  return ref.watch(savingsFdRepositoryProvider).fetchTopUps();
});

/// Active FD schemes (GET /deposits/fd/schemes).
final fdSchemesProvider = FutureProvider.autoDispose<List<FdSchemeEntity>>((ref) {
  return ref.watch(savingsFdRepositoryProvider).fetchSchemes();
});

/// The customer's own FDs (GET /deposits/my-deposits).
final myDepositsProvider =
    FutureProvider.autoDispose<List<FixedDepositEntity>>((ref) {
  return ref.watch(savingsFdRepositoryProvider).fetchDeposits();
});