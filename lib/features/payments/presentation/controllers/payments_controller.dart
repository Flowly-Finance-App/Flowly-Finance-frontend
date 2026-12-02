import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../home/presentation/providers/dashboard_provider.dart';
import '../../domain/entities/payment_entity.dart';
import '../../data/repository/payments_repository_impl.dart';

class PaymentsController extends AsyncNotifier<List<PaymentEntity>> {
  @override
  FutureOr<List<PaymentEntity>> build() async {
    ref.watch(dashboardProvider.select((s) => s.value?.accountBalance));
    return _fetch();
  }

  Future<List<PaymentEntity>> _fetch() async {
    final repo = ref.read(paymentsRepositoryProvider);
    return repo.fetchAllTransactions();
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(_fetch);
  }
}
