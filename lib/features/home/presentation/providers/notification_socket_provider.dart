import 'dart:async';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;
import '../../../../core/network/dio/api_client_provider.dart';
import '../../../../core/storage/secure_session_storage.dart';
import '../../../../core/utils/json_utils.dart';
import '../../../auth/presentation/controllers/login_controller.dart';
import 'notifications_provider.dart';

/// Maintains a real-time Socket.IO connection for the signed-in user so
/// incoming notifications (`new_notification`) and badge updates
/// (`unread_count`, `notification_read`, `notifications_all_read`) update
/// [notificationsProvider] immediately without manual refresh.
final notificationSocketProvider = Provider.autoDispose<void>((ref) {
  final userId = ref.watch(currentUserProvider.select((u) => u?.id));
  if (userId == null || userId.isEmpty) return;

  final client = _NotificationSocketClient(ref);
  unawaited(client.connect());
  ref.onDispose(client.dispose);
});

class _NotificationSocketClient {
  final Ref _ref;
  io.Socket? _socket;
  bool _disposed = false;

  _NotificationSocketClient(this._ref);

  Future<void> connect() async {
    try {
      final token = (await _ref.read(secureSessionStorageProvider).readToken())?.trim();
      if (_disposed || token == null || token.isEmpty) return;

      final apiBase = _ref.read(dioProvider).options.baseUrl;
      final serverRoot = apiBase.replaceFirst(RegExp(r'/api/?$'), '');

      final socket = io.io(
        serverRoot,
        io.OptionBuilder()
            .setTransports(['websocket', 'polling'])
            .setAuth({'token': token})
            .setExtraHeaders({'Authorization': 'Bearer $token'})
            .disableAutoConnect()
            .enableReconnection()
            .build(),
      );
      _socket = socket;

      socket.onConnect((_) {
        socket.emit('get_unread_count');
      });

      socket.on('new_notification', (data) {
        if (_disposed) return;
        final map = asMap(data);
        if (map.isNotEmpty) {
          _ref.read(notificationsProvider.notifier).applySocketNewNotification(map);
        }
      });

      socket.on('unread_count', (data) {
        if (_disposed) return;
        final map = asMap(data);
        final count = map['unreadCount'];
        if (count is num) {
          _ref.read(notificationsProvider.notifier).applySocketUnreadCount(count.toInt());
        }
      });

      socket.on('notification_read', (data) {
        if (_disposed) return;
        final map = asMap(data);
        final id = toStr(map['id'] ?? asMap(map['notification'])['_id']);
        final count = map['unreadCount'];
        if (id.isNotEmpty) {
          _ref.read(notificationsProvider.notifier).applySocketNotificationRead(
                id,
                unreadCount: count is num ? count.toInt() : null,
              );
        }
      });

      socket.on('notifications_all_read', (_) {
        if (_disposed) return;
        _ref.read(notificationsProvider.notifier).applySocketAllRead();
      });

      socket.connect();
    } catch (e) {
      debugPrint('[NotificationSocket] Failed to connect: $e');
    }
  }

  void dispose() {
    _disposed = true;
    final s = _socket;
    _socket = null;
    if (s != null) {
      try {
        s.dispose();
      } catch (_) {}
    }
  }
}
