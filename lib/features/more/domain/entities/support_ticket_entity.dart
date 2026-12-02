import 'package:flowly_finance_app/core/utils/json_utils.dart';

/// One message in a support ticket conversation.
class TicketReplyEntity {
  final String message;
  final String sender;
  final bool fromStaff;
  final DateTime? createdAt;

  const TicketReplyEntity({
    required this.message,
    required this.sender,
    required this.fromStaff,
    required this.createdAt,
  });

  static bool _isStaffRole(String role) {
    final r = role.toLowerCase();
    return r.contains('worker') ||
        r.contains('admin') ||
        r.contains('staff') ||
        r.contains('support') ||
        r.contains('agent');
  }

  factory TicketReplyEntity.fromJson(Map<String, dynamic> json) {
    final senderRaw = pickFirst(
      json,
      const ['sender', 'user', 'author', 'from', 'repliedBy', 'createdBy'],
    );

    var senderName = '';
    var role = toStr(pickFirst(json, const ['role', 'senderRole', 'senderType', 'type']));
    if (senderRaw is Map) {
      final sender = Map<String, dynamic>.from(senderRaw);
      senderName = toStr(pickFirst(sender, const ['name', 'fullName']));
      if (role.isEmpty) role = toStr(sender['role']);
    } else if (senderRaw != null) {
      senderName = toStr(senderRaw);
    }

    final flagged = [
      json['isStaff'], json['fromStaff'], json['isAdmin'], json['isWorker'],
    ].any((v) => v == true);

    return TicketReplyEntity(
      message: toStr(pickFirst(json, const ['message', 'text', 'content', 'reply', 'body'])),
      sender: senderName,
      fromStaff: flagged || _isStaffRole(role),
      createdAt: toDate(pickFirst(json, const ['createdAt', 'date', 'timestamp'])),
    );
  }
}

/// A support ticket from /support-tickets/my.
class SupportTicketEntity {
  final String id;
  final String ticketNumber;
  final String subject;
  final String message;
  final String status;
  final String priority;
  final String category;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final List<TicketReplyEntity> replies;

  const SupportTicketEntity({
    required this.id,
    required this.ticketNumber,
    required this.subject,
    required this.message,
    required this.status,
    required this.priority,
    required this.category,
    required this.createdAt,
    required this.updatedAt,
    required this.replies,
  });

  String get _s => status.toLowerCase().replaceAll(RegExp(r'[\s\-]+'), '_');

  bool get isClosed => _s == 'closed';
  bool get isResolved => _s.contains('resolv');
  bool get isInProgress => _s.contains('progress') || _s.contains('assign');

  /// A closed ticket cannot take new replies.
  bool get canReply => !isClosed;

  String get statusLabel {
    if (isClosed) return 'Closed';
    if (isResolved) return 'Resolved';
    if (isInProgress) return 'In progress';
    if (_s.isEmpty || _s == 'open' || _s == 'new' || _s == 'pending') return 'Open';
    final text = status.replaceAll('_', ' ');
    return '${text[0].toUpperCase()}${text.substring(1)}';
  }

  factory SupportTicketEntity.fromJson(Map<String, dynamic> json) {
    final id = toStr(pickFirst(json, const ['_id', 'id']));
    final number = toStr(
      pickFirst(json, const ['ticketNumber', 'ticketId', 'ticketNo', 'number', 'reference']),
    );

    var replies = const <TicketReplyEntity>[];
    for (final key in const ['replies', 'messages', 'responses', 'conversation', 'thread']) {
      final raw = json[key];
      if (raw is List && raw.isNotEmpty) {
        replies = raw
            .whereType<Map>()
            .map((e) => TicketReplyEntity.fromJson(Map<String, dynamic>.from(e)))
            .where((r) => r.message.isNotEmpty)
            .toList();
        break;
      }
    }

    return SupportTicketEntity(
      id: id,
      ticketNumber: number.isNotEmpty
          ? number
          : (id.length > 6 ? '#${id.substring(id.length - 6).toUpperCase()}' : '#$id'),
      subject: toStr(pickFirst(json, const ['subject', 'title']), 'Support request'),
      message: toStr(pickFirst(json, const ['message', 'description', 'body', 'issue'])),
      status: toStr(json['status'], 'open'),
      priority: toStr(json['priority']),
      category: toStr(json['category']),
      createdAt: toDate(json['createdAt']),
      updatedAt: toDate(json['updatedAt']),
      replies: replies,
    );
  }
}