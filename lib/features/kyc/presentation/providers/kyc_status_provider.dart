import 'package:flowly_finance_app/features/kyc/data/repository/kyc_repository_impl.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/kyc_status_entity.dart';
import '../controllers/kyc_status_controller.dart';

/// Raw backend status string (pending | under_verification | verified | rejected).
final kycStatusProvider = FutureProvider.autoDispose<String>((ref) async {
  final repo = ref.watch(kycRepositoryProvider);
  return repo.fetchKycStatus();
});

/// Full status: rejection reason, video KYC state, bank account.
final kycDetailsProvider =
    AsyncNotifierProvider<KycStatusController, KycStatusEntity>(
  KycStatusController.new,
);
