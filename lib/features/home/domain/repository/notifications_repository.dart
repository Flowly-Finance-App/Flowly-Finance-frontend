import '../entities/app_notification_entity.dart';

class MarkReadResult {
  final AppNotificationEntity? notification;
  final int? unreadCount;

  const MarkReadResult({this.notification, this.unreadCount});
}

abstract class NotificationsRepository {
  Future<NotificationsPage> fetchMy({
    int page = 1,
    int limit = 20,
    bool unreadOnly = false,
    String? type,
  });

  Future<MarkReadResult> markRead(String id);

  Future<int> markAllRead();

  Future<int?> delete(String id);

  Future<String> reportNotification({
    required String notificationId,
    required String reason,
  });
}