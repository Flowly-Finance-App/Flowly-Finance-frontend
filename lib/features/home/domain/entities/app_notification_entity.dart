import '../../../../core/utils/json_utils.dart';

/// One item of GET /notifications/my.
class AppNotificationEntity {
  final String id;
  final String type;
  final String title;
  final String message;
  final String status;
  final DateTime? createdAt;
  final DateTime? readAt;
  final bool isRead;
  final Map<String, dynamic> meta;

  const AppNotificationEntity({
    required this.id,
    required this.type,
    required this.title,
    required this.message,
    this.status = 'unread',
    required this.createdAt,
    this.readAt,
    required this.isRead,
    this.meta = const {},
  });

  factory AppNotificationEntity.fromJson(Map<String, dynamic> json) {
    final meta = json['meta'];
    final created = json['createdAt'] ?? json['date'];
    final readAtRaw = json['readAt'];
    final rawStatus = toStr(json['status']).toLowerCase().trim();
    final read = rawStatus == 'read' ||
        json['read'] == true ||
        json['isRead'] == true;

    return AppNotificationEntity(
      id: (json['_id'] ?? json['id'] ?? '').toString(),
      type: (json['type'] ?? 'system').toString(),
      title: (json['title'] ?? '').toString(),
      message: (json['message'] ?? '').toString(),
      status: read ? 'read' : (rawStatus.isNotEmpty ? rawStatus : 'unread'),
      createdAt: created != null ? DateTime.tryParse(created.toString())?.toLocal() : null,
      readAt: readAtRaw != null ? DateTime.tryParse(readAtRaw.toString())?.toLocal() : null,
      isRead: read,
      meta: meta is Map ? Map<String, dynamic>.from(meta) : const {},
    );
  }

  AppNotificationEntity copyWith({
    bool? isRead,
    String? status,
    DateTime? readAt,
    Map<String, dynamic>? meta,
  }) {
    final nextRead = isRead ?? this.isRead;
    return AppNotificationEntity(
      id: id,
      type: type,
      title: title,
      message: message,
      status: status ?? (nextRead ? 'read' : 'unread'),
      createdAt: createdAt,
      readAt: readAt ?? this.readAt,
      isRead: nextRead,
      meta: meta ?? this.meta,
    );
  }

  String get _t => type.toLowerCase().trim();
  String get _titleLower => title.toLowerCase();
  String get _msgLower => message.toLowerCase();
  String get _text => '$_t $_titleLower';

  bool get isKyc => _text.contains('kyc');
  bool get isVideoKyc => _titleLower.contains('video kyc');
  bool get isVideoCancelled => isVideoKyc && _titleLower.contains('cancel');
  bool get isRejection => _titleLower.contains('rejected');

  bool get isEmi => _t == 'emi' || _titleLower.contains('emi');
  bool get isLoan =>
      _t == 'loan' ||
      _titleLower.contains('loan') ||
      _titleLower.contains('sanction') ||
      _titleLower.contains('noc');
  bool get isDeposit =>
      _t == 'deposit' ||
      _titleLower.contains('fixed deposit') ||
      _titleLower.contains(' fd');
  bool get isTransfer => _t == 'transfer' || _titleLower.contains('transfer');
  bool get isWithdrawal => _t == 'withdrawal' || _titleLower.contains('withdraw');
  bool get isPayment => _t == 'payment' || _titleLower.contains('payment');
  bool get isSupport => _t == 'support' || _titleLower.contains('ticket');

  String get receiptNumber => toStr(meta['receiptNumber']);
  String get loanId => toStr(meta['loanId']);
  bool get isReported => meta['reported'] == true;
  String get reportReason => toStr(meta['reportReason']);

  /// Matches the customer website's debit-vs-credit classification for
  /// suspicious transaction reporting.
  bool get isDebitLike {
    if (isWithdrawal || isEmi) return true;
    final combined = '$_titleLower $_msgLower';
    const debitKeywords = [
      'transfer sent',
      'cash withdrawal',
      'payment sent',
      'emi paid',
      'emi payment',
      'debited',
      'withdrawn',
      'deducted',
      'sent to',
    ];
    return debitKeywords.any(combined.contains);
  }

  bool get canReportTransaction {
    if (isReported) return false;
    return isTransfer ||
        isWithdrawal ||
        isPayment ||
        isDeposit ||
        receiptNumber.isNotEmpty;
  }
}

/// The notifications loaded so far (page by page).
class NotificationsPage {
  final List<AppNotificationEntity> items;
  final int unreadCount;
  final int total;
  final int page;
  final bool hasMore;
  final bool loadingMore;
  final bool unreadOnly;
  final String? typeFilter;

  const NotificationsPage({
    this.items = const [],
    this.unreadCount = 0,
    this.total = 0,
    this.page = 1,
    this.hasMore = false,
    this.loadingMore = false,
    this.unreadOnly = false,
    this.typeFilter,
  });

  NotificationsPage copyWith({
    List<AppNotificationEntity>? items,
    int? unreadCount,
    int? total,
    int? page,
    bool? hasMore,
    bool? loadingMore,
    bool? unreadOnly,
    String? typeFilter,
    bool clearTypeFilter = false,
  }) {
    return NotificationsPage(
      items: items ?? this.items,
      unreadCount: unreadCount ?? this.unreadCount,
      total: total ?? this.total,
      page: page ?? this.page,
      hasMore: hasMore ?? this.hasMore,
      loadingMore: loadingMore ?? this.loadingMore,
      unreadOnly: unreadOnly ?? this.unreadOnly,
      typeFilter: clearTypeFilter ? null : (typeFilter ?? this.typeFilter),
    );
  }
}