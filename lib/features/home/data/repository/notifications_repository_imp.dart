import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/utils/json_utils.dart';
import '../../domain/entities/app_notification_entity.dart';
import '../../domain/repository/notifications_repository.dart';
import '../datasource/notifications_remote_datasource.dart';

class NotificationsRepositoryImpl implements NotificationsRepository {
  final NotificationsRemoteDataSource _remote;
  NotificationsRepositoryImpl(this._remote);

  @override
  Future<NotificationsPage> fetchMy({
    int page = 1,
    int limit = 20,
    bool unreadOnly = false,
    String? type,
  }) async {
    final json = await _remote.fetchMy(
      page: page,
      limit: limit,
      unreadOnly: unreadOnly,
      type: type,
    );

    // { success, data: { notifications: [...], unreadCount: n }, total, page, limit, hasMore }
    final data = json['data'];
    final dataMap = data is Map ? Map<String, dynamic>.from(data) : json;
    final rawList =
        dataMap['notifications'] ?? (data is List ? data : json['notifications']);

    final items = <AppNotificationEntity>[];
    if (rawList is List) {
      for (final item in rawList) {
        if (item is Map) {
          items.add(AppNotificationEntity.fromJson(Map<String, dynamic>.from(item)));
        }
      }
    }

    final unreadRaw = dataMap['unreadCount'] ?? json['unreadCount'];
    final unreadCount = unreadRaw is num
        ? unreadRaw.toInt()
        : items.where((n) => !n.isRead).length;

    final totalRaw = json['total'] ?? dataMap['total'];
    final total = totalRaw is num ? totalRaw.toInt() : items.length;

    final hasMoreRaw = json['hasMore'] ?? dataMap['hasMore'];
    final hasMore = hasMoreRaw is bool ? hasMoreRaw : items.length >= limit;

    return NotificationsPage(
      items: items,
      unreadCount: unreadCount,
      total: total,
      page: page,
      hasMore: hasMore,
      unreadOnly: unreadOnly,
      typeFilter: type,
    );
  }

  @override
  Future<MarkReadResult> markRead(String id) async {
    final json = await _remote.markRead(id);
    final dataMap = asMap(json['data']);
    final unreadRaw = json['unreadCount'] ?? dataMap['unreadCount'];
    return MarkReadResult(
      notification:
          dataMap.isNotEmpty ? AppNotificationEntity.fromJson(dataMap) : null,
      unreadCount: unreadRaw is num ? unreadRaw.toInt() : null,
    );
  }

  @override
  Future<int> markAllRead() async {
    final json = await _remote.markAllRead();
    final unreadRaw = json['unreadCount'];
    return unreadRaw is num ? unreadRaw.toInt() : 0;
  }

  @override
  Future<int?> delete(String id) async {
    final json = await _remote.delete(id);
    final unreadRaw = json['unreadCount'];
    return unreadRaw is num ? unreadRaw.toInt() : null;
  }

  @override
  Future<String> reportNotification({
    required String notificationId,
    required String reason,
  }) async {
    final json = await _remote.reportNotification(
      notificationId: notificationId,
      reason: reason,
    );
    return toStr(
      json['message'],
      'Transaction reported and support ticket created.',
    );
  }
}

final notificationsRepositoryProvider = Provider<NotificationsRepository>((ref) {
  return NotificationsRepositoryImpl(ref.watch(notificationsRemoteDataSourceProvider));
});