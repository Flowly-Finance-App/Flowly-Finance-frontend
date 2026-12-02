import 'dart:async';
import 'package:flowly_finance_app/core/utils/api_error.dart';
import 'package:flowly_finance_app/features/home/data/repository/notifications_repository_imp.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../auth/presentation/controllers/login_controller.dart';
import '../../../kyc/presentation/providers/kyc_notifications_provider.dart';
import '../../domain/entities/app_notification_entity.dart';
import '../providers/dashboard_provider.dart';

typedef NotificationActionResult = ({bool ok, String? message});

/// The signed-in customer's notifications (Home bell and the Notifications
/// screen). Supports backend pagination, unread/type filtering, optimistic
/// mark-read / mark-all-read / delete with server reconciliation, suspicious
/// transaction reporting, and real-time Socket.IO updates.
class NotificationsController extends AsyncNotifier<NotificationsPage> {
  static const int pageSize = 20;

  bool _unreadOnly = false;
  String? _typeFilter;

  bool get unreadOnly => _unreadOnly;
  String? get typeFilter => _typeFilter;

  @override
  FutureOr<NotificationsPage> build() {
    // Reload whenever the signed-in user changes.
    ref.watch(currentUserProvider.select((user) => user?.id));
    _unreadOnly = false;
    _typeFilter = null;
    return _fetch(1);
  }

  Future<NotificationsPage> _fetch(int page) {
    return ref.read(notificationsRepositoryProvider).fetchMy(
          page: page,
          limit: pageSize,
          unreadOnly: _unreadOnly,
          type: _typeFilter,
        );
  }

  /// Reload from the first page. [silent] keeps the current list on screen
  /// while loading (and keeps it if the reload fails).
  Future<void> refresh({bool silent = true}) async {
    if (!silent) state = const AsyncLoading();
    final next = await AsyncValue.guard(() => _fetch(1));
    if (next.hasError && state.hasValue && silent) return;
    state = next;
  }

  Future<void> setUnreadOnly(bool value) async {
    if (_unreadOnly == value && state.hasValue) return;
    _unreadOnly = value;
    await refresh(silent: false);
  }

  Future<void> setTypeFilter(String? type) async {
    final normalized = (type == null || type.trim().isEmpty) ? null : type.trim();
    if (_typeFilter == normalized && state.hasValue) return;
    _typeFilter = normalized;
    await refresh(silent: false);
  }

  Future<void> loadMore() async {
    final current = state.value;
    if (current == null || !current.hasMore || current.loadingMore) return;

    state = AsyncData(current.copyWith(loadingMore: true));
    try {
      final next = await _fetch(current.page + 1);
      final seen = current.items.map((n) => n.id).toSet();
      final fresh = next.items.where((n) => !seen.contains(n.id)).toList();
      state = AsyncData(
        current.copyWith(
          items: [...current.items, ...fresh],
          unreadCount: next.unreadCount,
          total: next.total,
          page: next.page,
          hasMore: next.hasMore && fresh.isNotEmpty,
          loadingMore: false,
        ),
      );
    } catch (_) {
      state = AsyncData(current.copyWith(loadingMore: false));
    }
  }

  Future<NotificationActionResult> markRead(String id) async {
    final current = state.value;
    if (current == null) return (ok: true, message: null);

    final target = current.items.where((n) => n.id == id);
    if (target.isEmpty || target.first.isRead) {
      return (ok: true, message: null);
    }

    final previous = current;
    final now = DateTime.now();
    final nextItems = _unreadOnly
        ? current.items.where((n) => n.id != id).toList()
        : current.items
            .map((n) => n.id == id ? n.copyWith(isRead: true, readAt: now) : n)
            .toList();

    state = AsyncData(
      current.copyWith(
        items: nextItems,
        unreadCount: current.unreadCount > 0 ? current.unreadCount - 1 : 0,
      ),
    );

    try {
      final result = await ref.read(notificationsRepositoryProvider).markRead(id);
      final latest = state.value;
      if (latest != null) {
        final serverItem = result.notification;
        final reconciledItems = serverItem != null && !_unreadOnly
            ? latest.items
                .map((n) => n.id == id ? serverItem : n)
                .toList()
            : latest.items;
        state = AsyncData(
          latest.copyWith(
            items: reconciledItems,
            unreadCount: result.unreadCount ?? latest.unreadCount,
          ),
        );
      }
      if (target.first.isKyc) {
        ref.invalidate(kycNotificationsProvider);
      }
      return (ok: true, message: null);
    } catch (e) {
      state = AsyncData(previous);
      return (ok: false, message: apiErrorMessage(e));
    }
  }

  Future<NotificationActionResult> markAllRead() async {
    final current = state.value;
    if (current == null) return (ok: true, message: null);

    final previous = current;
    final now = DateTime.now();
    state = AsyncData(
      current.copyWith(
        items: _unreadOnly
            ? const []
            : current.items
                .map((n) => n.copyWith(isRead: true, readAt: n.readAt ?? now))
                .toList(),
        unreadCount: 0,
        hasMore: _unreadOnly ? false : current.hasMore,
      ),
    );

    try {
      final unread = await ref.read(notificationsRepositoryProvider).markAllRead();
      final latest = state.value;
      if (latest != null) {
        state = AsyncData(latest.copyWith(unreadCount: unread));
      }
      ref.invalidate(kycNotificationsProvider);
      return (ok: true, message: 'All notifications marked as read.');
    } catch (e) {
      state = AsyncData(previous);
      return (ok: false, message: apiErrorMessage(e));
    }
  }

  Future<NotificationActionResult> delete(String id) async {
    final current = state.value;
    if (current == null) return (ok: true, message: null);

    final target = current.items.where((n) => n.id == id);
    if (target.isEmpty) return (ok: true, message: null);
    final previous = current;
    final wasUnread = !target.first.isRead;

    state = AsyncData(
      current.copyWith(
        items: current.items.where((n) => n.id != id).toList(),
        unreadCount: wasUnread && current.unreadCount > 0
            ? current.unreadCount - 1
            : current.unreadCount,
        total: current.total > 0 ? current.total - 1 : 0,
      ),
    );

    try {
      final serverUnread =
          await ref.read(notificationsRepositoryProvider).delete(id);
      final latest = state.value;
      if (latest != null && serverUnread != null) {
        state = AsyncData(latest.copyWith(unreadCount: serverUnread));
      }
      if (target.first.isKyc) {
        ref.invalidate(kycNotificationsProvider);
      }
      return (ok: true, message: 'Notification removed.');
    } catch (e) {
      state = AsyncData(previous);
      return (ok: false, message: apiErrorMessage(e));
    }
  }

  Future<NotificationActionResult> reportTransaction({
    required String notificationId,
    required String reason,
  }) async {
    try {
      final msg = await ref
          .read(notificationsRepositoryProvider)
          .reportNotification(notificationId: notificationId, reason: reason);

      final current = state.value;
      if (current != null) {
        state = AsyncData(
          current.copyWith(
            items: current.items.map((n) {
              if (n.id != notificationId) return n;
              return n.copyWith(
                isRead: true,
                meta: {
                  ...n.meta,
                  'reported': true,
                  'reportReason': reason,
                },
              );
            }).toList(),
          ),
        );
      }

      ref.invalidate(dashboardProvider);
      return (ok: true, message: msg);
    } catch (e) {
      return (ok: false, message: apiErrorMessage(e));
    }
  }

  // ---------- Real-time Socket.IO event handlers ----------

  void applySocketNewNotification(Map<String, dynamic> payload) {
    final incoming = AppNotificationEntity.fromJson(payload);
    if (incoming.id.isEmpty) {
      unawaited(refresh());
      return;
    }

    if (incoming.isKyc) {
      ref.invalidate(kycNotificationsProvider);
    }

    final current = state.value;
    if (current == null) {
      unawaited(refresh());
      return;
    }

    // Respect active type filter if set.
    if (_typeFilter != null &&
        _typeFilter!.isNotEmpty &&
        incoming.type.toLowerCase() != _typeFilter!.toLowerCase()) {
      state = AsyncData(
        current.copyWith(
          unreadCount: incoming.isRead ? current.unreadCount : current.unreadCount + 1,
        ),
      );
      return;
    }

    final alreadyExists = current.items.any((n) => n.id == incoming.id);
    if (alreadyExists) return;

    state = AsyncData(
      current.copyWith(
        items: [incoming, ...current.items],
        unreadCount: incoming.isRead ? current.unreadCount : current.unreadCount + 1,
        total: current.total + 1,
      ),
    );
  }

  void applySocketUnreadCount(int count) {
    final current = state.value;
    if (current == null) return;
    if (current.unreadCount == count) return;
    state = AsyncData(current.copyWith(unreadCount: count));
  }

  void applySocketNotificationRead(String id, {int? unreadCount}) {
    final current = state.value;
    if (current == null) return;
    final nextItems = _unreadOnly
        ? current.items.where((n) => n.id != id).toList()
        : current.items
            .map((n) => n.id == id ? n.copyWith(isRead: true) : n)
            .toList();
    state = AsyncData(
      current.copyWith(
        items: nextItems,
        unreadCount: unreadCount ?? current.unreadCount,
      ),
    );
  }

  void applySocketAllRead() {
    final current = state.value;
    if (current == null) return;
    state = AsyncData(
      current.copyWith(
        items: _unreadOnly
            ? const []
            : current.items.map((n) => n.copyWith(isRead: true)).toList(),
        unreadCount: 0,
      ),
    );
  }
}