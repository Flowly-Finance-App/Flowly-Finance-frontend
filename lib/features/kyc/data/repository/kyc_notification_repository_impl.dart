import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/kyc_notification_entity.dart';
import '../../domain/repository/kyc_notification_repository.dart';
import '../datasource/kyc_notification_remote_datasource.dart';

class KycNotificationRepositoryImpl implements KycNotificationRepository {
  final KycNotificationRemoteDataSource _remote;
  KycNotificationRepositoryImpl(this._remote);

  @override
  Future<KycNotificationsPage> fetchMy({bool unreadOnly = false}) async {
    final json = await _remote.fetchMy(unreadOnly: unreadOnly);

    final data = json['data'];
    final dataMap = data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};

    final list = dataMap['notifications'];
    final items = <KycNotificationEntity>[];
    if (list is List) {
      for (final item in list) {
        if (item is Map) {
          items.add(
            KycNotificationEntity.fromJson(Map<String, dynamic>.from(item)),
          );
        }
      }
    }

    final unread = dataMap['unreadCount'];
    return KycNotificationsPage(
      items: items,
      unreadCount: unread is num
          ? unread.toInt()
          : items.where((n) => !n.isRead).length,
    );
  }

  @override
  Future<void> markRead(String id) => _remote.markRead(id);

  @override
  Future<void> markAllRead() => _remote.markAllRead();
}

final kycNotificationRepositoryProvider =
    Provider<KycNotificationRepository>((ref) {
  final remote = ref.watch(kycNotificationRemoteDataSourceProvider);
  return KycNotificationRepositoryImpl(remote);
});
