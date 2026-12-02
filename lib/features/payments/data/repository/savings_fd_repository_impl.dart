import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/fixed_deposit_entity.dart';
import '../../domain/entities/savings_account_entity.dart';
import '../../domain/repository/savings_fd_repository.dart';
import '../datasource/savings_fd_remote_datasource.dart';

class SavingsFdRepositoryImpl implements SavingsFdRepository {
  final SavingsFdRemoteDataSource _remote;
  SavingsFdRepositoryImpl(this._remote);

  Iterable<Map<String, dynamic>> _maps(List<dynamic> raw) {
    return raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e));
  }

  @override
  Future<List<SavingsAccountEntity>> fetchAccounts() async {
    final raw = await _remote.fetchAccounts();
    return _maps(raw).map(SavingsAccountEntity.fromJson).toList();
  }

  @override
  Future<List<TopUpEntity>> fetchTopUps() async {
    final raw = await _remote.fetchTopUps();
    return _maps(raw).map(TopUpEntity.fromJson).toList();
  }

  @override
  Future<List<FdSchemeEntity>> fetchSchemes() async {
    final raw = await _remote.fetchSchemes();
    return _maps(raw)
        .map(FdSchemeEntity.fromJson)
        .where((s) => s.isActive && s.id.isNotEmpty)
        .toList();
  }

  @override
  Future<FdCalculationEntity> calculateFd({
    required String schemeId,
    required double amount,
    required int tenureMonths,
  }) async {
    final json = await _remote.calculateFd(
      schemeId: schemeId,
      amount: amount,
      tenureMonths: tenureMonths,
    );
    return FdCalculationEntity.fromJson(
      json,
      principal: amount,
      tenureMonths: tenureMonths,
    );
  }

  @override
  Future<String> createFd({
    required String schemeId,
    required double amount,
    required int tenureMonths,
  }) {
    return _remote.createFd(
      schemeId: schemeId,
      amount: amount,
      tenureMonths: tenureMonths,
    );
  }

  @override
  Future<List<FixedDepositEntity>> fetchDeposits() async {
    final raw = await _remote.fetchDeposits();
    return _maps(raw).map(FixedDepositEntity.fromJson).toList();
  }

  @override
  Future<String> closeFd(String id) => _remote.closeFd(id);

  @override
  Future<String> submitFdInfo({required String id, required String message}) {
    return _remote.submitFdInfo(id: id, message: message);
  }
}

final savingsFdRepositoryProvider = Provider<SavingsFdRepository>((ref) {
  return SavingsFdRepositoryImpl(ref.watch(savingsFdRemoteDataSourceProvider));
});