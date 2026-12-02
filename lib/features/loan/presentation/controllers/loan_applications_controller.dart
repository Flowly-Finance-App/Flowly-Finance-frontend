import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/repository/loan_management_repository_impl.dart';
import '../../domain/entities/loan_application_entity.dart';

/// The customer's loan applications (all stages), newest first.
class LoanApplicationsController
    extends AsyncNotifier<List<LoanApplicationEntity>> {
  @override
  FutureOr<List<LoanApplicationEntity>> build() {
    return ref.watch(loanManagementRepositoryProvider).fetchMyApplications();
  }

  /// Re-fetches without flashing the loading spinner.
  Future<void> refresh() async {
    final repo = ref.read(loanManagementRepositoryProvider);
    state = await AsyncValue.guard(repo.fetchMyApplications);
  }
}