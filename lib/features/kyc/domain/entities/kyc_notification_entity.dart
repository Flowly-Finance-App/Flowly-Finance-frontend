/// One item of GET /notifications/my?type=kyc
class KycNotificationEntity {
  final String id;
  final String type;
  final String title;
  final String message;
  final DateTime? createdAt;
  final bool isRead;
  final Map<String, dynamic> meta;

  const KycNotificationEntity({
    required this.id,
    required this.type,
    required this.title,
    required this.message,
    required this.createdAt,
    required this.isRead,
    this.meta = const {},
  });

  factory KycNotificationEntity.fromJson(Map<String, dynamic> json) {
    final meta = json['meta'];
    return KycNotificationEntity(
      id: (json['_id'] ?? json['id'] ?? '').toString(),
      type: (json['type'] ?? 'system').toString(),
      title: (json['title'] ?? '').toString(),
      message: (json['message'] ?? '').toString(),
      createdAt: (json['createdAt'] ?? json['date']) != null
          ? DateTime.tryParse((json['createdAt'] ?? json['date']).toString())
              ?.toLocal()
          : null,
      isRead: json['status'] == 'read' || json['read'] == true,
      meta: meta is Map ? Map<String, dynamic>.from(meta) : const {},
    );
  }

  KycNotificationEntity copyWith({bool? isRead}) {
    return KycNotificationEntity(
      id: id,
      type: type,
      title: title,
      message: message,
      createdAt: createdAt,
      isRead: isRead ?? this.isRead,
      meta: meta,
    );
  }

  String get _t => title.toLowerCase();

  bool get isVideoKyc => _t.contains('video kyc');
  bool get isVideoCancelled => isVideoKyc && _t.contains('cancel');
  bool get isVideoCompleted => isVideoKyc && _t.contains('completed');
  bool get isRejection => _t.contains('rejected');
  bool get isApproval => _t.contains('approved') || _t.contains('verified');
}

class KycNotificationsPage {
  final List<KycNotificationEntity> items;
  final int unreadCount;

  const KycNotificationsPage({this.items = const [], this.unreadCount = 0});
}
