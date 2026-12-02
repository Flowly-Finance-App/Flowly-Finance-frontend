/// Customer view of a worker-assigned Video KYC session.
/// Parsed from GET /video-kyc/my-session  ->  { success, data: {...} }
class VideoKycSessionEntity {
  static const scheduled = 'scheduled';
  static const inProgress = 'in_progress';
  static const completed = 'completed';
  static const cancelled = 'cancelled';
  static const missed = 'missed';

  final String id;
  final String status;
  final DateTime? scheduledAt;
  final int durationMinutes;
  final DateTime? opensAt;
  final DateTime? closesAt;
  final bool canJoinNow;
  final String joinBlockedReason;
  final bool recordingConsentGiven;
  final String officerName;

  const VideoKycSessionEntity({
    required this.id,
    required this.status,
    this.scheduledAt,
    this.durationMinutes = 30,
    this.opensAt,
    this.closesAt,
    this.canJoinNow = false,
    this.joinBlockedReason = '',
    this.recordingConsentGiven = false,
    this.officerName = '',
  });

  bool get isActive => status == scheduled || status == inProgress;
  bool get isCompleted => status == completed;
  bool get isCancelled => status == cancelled;
  bool get isMissed => status == missed;

  factory VideoKycSessionEntity.fromJson(Map<String, dynamic> json) {
    final window = json['joinWindow'];
    final windowMap = window is Map ? Map<String, dynamic>.from(window) : null;

    return VideoKycSessionEntity(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      status: (json['status'] ?? '').toString(),
      scheduledAt: _date(json['scheduledAt']),
      durationMinutes: _int(json['durationMinutes'], 30),
      opensAt: _date(windowMap?['opensAt']),
      closesAt: _date(windowMap?['closesAt']),
      canJoinNow: json['canJoinNow'] == true,
      joinBlockedReason: (json['joinBlockedReason'] ?? '').toString(),
      recordingConsentGiven: json['recordingConsentGiven'] == true,
      officerName: (json['officerName'] ?? '').toString(),
    );
  }

  static DateTime? _date(dynamic v) =>
      v == null ? null : DateTime.tryParse(v.toString())?.toLocal();

  static int _int(dynamic v, int fallback) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    return int.tryParse(v?.toString() ?? '') ?? fallback;
  }
}

/// Parsed from POST /video-kyc/sessions/:id/join
class VideoKycJoinEntity {
  final String sessionId;
  final String role;
  final List<Map<String, dynamic>> iceServers;
  final bool recordingConsentGiven;

  const VideoKycJoinEntity({
    required this.sessionId,
    required this.role,
    required this.iceServers,
    required this.recordingConsentGiven,
  });

  factory VideoKycJoinEntity.fromJson(Map<String, dynamic> json) {
    final session = json['session'];
    final sessionMap =
        session is Map ? Map<String, dynamic>.from(session) : <String, dynamic>{};

    final servers = <Map<String, dynamic>>[];
    final raw = json['iceServers'];
    if (raw is List) {
      for (final item in raw) {
        if (item is Map) servers.add(Map<String, dynamic>.from(item));
      }
    }
    if (servers.isEmpty) {
      servers.add({'urls': 'stun:stun.l.google.com:19302'});
    }

    return VideoKycJoinEntity(
      sessionId: (sessionMap['id'] ?? sessionMap['_id'] ?? '').toString(),
      role: (json['role'] ?? 'customer').toString(),
      iceServers: servers,
      recordingConsentGiven: sessionMap['recordingConsentGiven'] == true,
    );
  }
}
