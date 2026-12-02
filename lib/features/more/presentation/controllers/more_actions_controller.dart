import 'package:flowly_finance_app/core/network/dio/secure_file_loader.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/utils/api_error.dart';
import '../../../auth/presentation/controllers/login_controller.dart';
import '../../data/repository/more_repository_impl.dart';
import '../providers/more_data_providers.dart';

class MoreActionResult {
  final bool ok;
  final String message;
  const MoreActionResult(this.ok, this.message);
}

/// Runs the More page actions (edit profile, profile photo, support tickets).
/// State is `true` while an action is running, so screens can disable buttons
/// and show a spinner.
class MoreActionsController extends Notifier<bool> {
  @override
  bool build() => false;

  Future<MoreActionResult> _run(
    Future<String> Function() action, {
    void Function()? onSuccess,
  }) async {
    if (state) return const MoreActionResult(false, 'Please wait...');
    state = true;
    try {
      final message = await action();
      onSuccess?.call();
      return MoreActionResult(true, message);
    } catch (e) {
      return MoreActionResult(false, apiErrorMessage(e));
    } finally {
      state = false;
    }
  }

  Future<MoreActionResult> updateProfile({
    required String name,
    required String phone,
  }) {
    return _run(
      () => ref.read(moreRepositoryProvider).updateProfile(name: name, phone: phone),
      onSuccess: () {
        ref.invalidate(profileProvider);
        // Keep the name on the More page card (and everywhere else) in step.
        final user = ref.read(currentUserProvider);
        if (user != null) {
          ref.read(currentUserProvider.notifier).setUser(
                user.copyWith(name: name, phone: phone),
              );
        }
      },
    );
  }

  Future<MoreActionResult> uploadAvatar(String filePath) {
    return _run(
      () => ref.read(moreRepositoryProvider).uploadAvatar(filePath),
      onSuccess: () {
        SecureFileLoader.clearCache();
        ref.read(avatarVersionProvider.notifier).bump();
        ref.invalidate(profileProvider);
      },
    );
  }

  Future<MoreActionResult> removeAvatar() {
    return _run(
      () => ref.read(moreRepositoryProvider).deleteAvatar(),
      onSuccess: () {
        SecureFileLoader.clearCache();
        ref.read(avatarVersionProvider.notifier).bump();
        ref.invalidate(profileProvider);
      },
    );
  }

  Future<MoreActionResult> createTicket({
    required String subject,
    required String message,
  }) {
    return _run(
      () => ref.read(moreRepositoryProvider).createTicket(subject: subject, message: message),
      onSuccess: () => ref.invalidate(supportTicketsProvider),
    );
  }

  Future<MoreActionResult> replyTicket({
    required String id,
    required String message,
  }) {
    return _run(
      () => ref.read(moreRepositoryProvider).replyTicket(id: id, message: message),
      onSuccess: () {
        ref.invalidate(supportTicketProvider(id));
        ref.invalidate(supportTicketsProvider);
      },
    );
  }
}