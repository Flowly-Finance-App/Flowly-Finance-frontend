 import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/repository/kyc_repository_impl.dart';
import '../../domain/entities/kyc_status_entity.dart';

class KycStatusController extends AsyncNotifier<KycStatusEntity> {
  @override
  FutureOr<KycStatusEntity> build() => _fetch();

  Future<KycStatusEntity> _fetch() {
    return ref.read(kycRepositoryProvider).fetchKycDetails();
  }

  /// [silent] keeps the current data on screen while reloading, and keeps it
  /// if the reload fails (used by the auto-refresh timer).
  Future<void> refresh({bool silent = true}) async {
    if (!silent) state = const AsyncLoading();
    final next = await AsyncValue.guard(_fetch);
    if (next.hasError && state.hasValue) return;
    state = next;
  }
}
