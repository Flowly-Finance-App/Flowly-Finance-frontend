import '../entities/kyc_notification_entity.dart';

abstract class KycNotificationRepository {
  Future<KycNotificationsPage> fetchMy({bool unreadOnly = false});

  Future<void> markRead(String id);

  Future<void> markAllRead();
}
