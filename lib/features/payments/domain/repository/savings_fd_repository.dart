import '../entities/fixed_deposit_entity.dart';
import '../entities/savings_account_entity.dart';

abstract class SavingsFdRepository {
  // ---- Savings (wallet) ----
  Future<List<SavingsAccountEntity>> fetchAccounts();
  Future<List<TopUpEntity>> fetchTopUps();

  // ---- Fixed deposits ----
  Future<List<FdSchemeEntity>> fetchSchemes();
  Future<FdCalculationEntity> calculateFd({
    required String schemeId,
    required double amount,
    required int tenureMonths,
  });
  Future<String> createFd({
    required String schemeId,
    required double amount,
    required int tenureMonths,
  });
  Future<List<FixedDepositEntity>> fetchDeposits();
  Future<String> closeFd(String id);
  Future<String> submitFdInfo({required String id, required String message});
}