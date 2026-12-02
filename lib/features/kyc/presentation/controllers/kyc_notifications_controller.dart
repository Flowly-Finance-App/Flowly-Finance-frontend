import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../home/presentation/providers/notifications_provider.dart';
import '../../data/repository/kyc_notification_repository_impl.dart';
import '../../domain/entities/kyc_notification_entity.dart';

/// KYC notifications (worker rejected / video call scheduled / approved ...).
class KycNotificationsController extends AsyncNotifier<KycNotificationsPage> {
  @override
  FutureOr<KycNotificationsPage> build() => _fetch();

  Future<KycNotificationsPage> _fetch() {
    return ref.read(kycNotificationRepositoryProvider).fetchMy();
  }

  Future<void> refresh({bool silent = true}) async {
    if (!silent) state = const AsyncLoading();
    final next = await AsyncValue.guard(_fetch);
    if (next.hasError && state.hasValue) return;
    state = next;
  }

  Future<void> markRead(String id) async {
    final current = state.value;
    if (current == null) return;

    final target = current.items.where((n) => n.id == id);
    if (target.isEmpty || target.first.isRead) return;

    // Optimistic update
    state = AsyncData(
      KycNotificationsPage(
        items: current.items
            .map((n) => n.id == id ? n.copyWith(isRead: true) : n)
            .toList(),
        unreadCount: current.unreadCount > 0 ? current.unreadCount - 1 : 0,
      ),
    );

    try {
      await ref.read(kycNotificationRepositoryProvider).markRead(id);
      ref.invalidate(notificationsProvider);
    } catch (_) {
      await refresh();
    }
  }

  Future<void> markAllRead() async {
    final current = state.value;
    if (current == null) return;

    state = AsyncData(
      KycNotificationsPage(
        items: current.items.map((n) => n.copyWith(isRead: true)).toList(),
        unreadCount: 0,
      ),
    );

    try {
      await ref.read(kycNotificationRepositoryProvider).markAllRead();
      ref.invalidate(notificationsProvider);
    } catch (_) {
      await refresh();
    }
  }
}
