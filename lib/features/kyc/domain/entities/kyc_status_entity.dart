/// Parsed from GET /kyc/status -> { kycStatus, kycDetails, account }
///
/// Backend `kycStatus` values: pending | under_verification | verified | rejected
class KycAccountEntity {
  final String id;
  final String accountNumber;
  final String ifscCode;
  final String accountType;
  final String branch;

  const KycAccountEntity({
    required this.id,
    required this.accountNumber,
    required this.ifscCode,
    required this.accountType,
    required this.branch,
  });

  factory KycAccountEntity.fromJson(Map<String, dynamic> json) {
    return KycAccountEntity(
      id: (json['_id'] ?? json['id'] ?? '').toString(),
      accountNumber: (json['accountNumber'] ?? '').toString(),
      ifscCode: (json['ifscCode'] ?? '').toString(),
      accountType: (json['accountType'] ?? '').toString(),
      branch: (json['branch'] ?? '').toString(),
    );
  }

  /// "402177890043" -> "4021  7789  0043"
  String get formattedAccountNumber {
    final digits = accountNumber.replaceAll(RegExp(r'\s'), '');
    if (digits.isEmpty) return '-';
    final groups = <String>[];
    for (var i = 0; i < digits.length; i += 4) {
      groups.add(digits.substring(i, i + 4 > digits.length ? digits.length : i + 4));
    }
    return groups.join('  ');
  }
}

class KycStatusEntity {
  static const pending = 'pending';
  static const underVerification = 'under_verification';
  static const verified = 'verified';
  static const rejected = 'rejected';

  final String status;
  final bool hasSubmitted;
  final String rejectionReason;
  final String videoKycStatus;
  final String? videoSessionId;
  final DateTime? submittedAt;
  final String idType;
  final KycAccountEntity? account;

  const KycStatusEntity({
    required this.status,
    required this.hasSubmitted,
    this.rejectionReason = '',
    this.videoKycStatus = 'not_scheduled',
    this.videoSessionId,
    this.submittedAt,
    this.idType = '',
    this.account,
  });

  const KycStatusEntity.empty()
      : status = pending,
        hasSubmitted = false,
        rejectionReason = '',
        videoKycStatus = 'not_scheduled',
        videoSessionId = null,
        submittedAt = null,
        idType = '',
        account = null;

  bool get isVerified => status == verified;
  bool get isRejected => status == rejected;
  bool get isUnderVerification => status == underVerification;

  factory KycStatusEntity.fromJson(Map<String, dynamic> json) {
    final details = json['kycDetails'];
    final detailsMap =
        details is Map ? Map<String, dynamic>.from(details) : null;

    final account = json['account'];

    String? sessionId;
    final session = detailsMap?['videoKycSession'];
    if (session is Map) {
      sessionId = (session['_id'] ?? session['id'])?.toString();
    } else if (session != null) {
      sessionId = session.toString();
    }

    final status = (json['kycStatus'] ??
            json['status'] ??
            detailsMap?['verificationStatus'] ??
            pending)
        .toString();

    return KycStatusEntity(
      status: status,
      hasSubmitted: detailsMap != null,
      rejectionReason: (detailsMap?['rejectionReason'] ?? '').toString(),
      videoKycStatus:
          (detailsMap?['videoKycStatus'] ?? 'not_scheduled').toString(),
      videoSessionId: sessionId,
      submittedAt: detailsMap?['createdAt'] != null
          ? DateTime.tryParse(detailsMap!['createdAt'].toString())?.toLocal()
          : null,
      idType: (detailsMap?['idType'] ?? '').toString(),
      account: account is Map
          ? KycAccountEntity.fromJson(Map<String, dynamic>.from(account))
          : null,
    );
  }
}
