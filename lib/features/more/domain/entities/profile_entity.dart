import 'package:flowly_finance_app/core/utils/json_utils.dart';

/// The customer's profile from GET /auth/me.
class ProfileEntity {
  final String id;
  final String name;
  final String email;
  final String phone;
  final String kycStatus;
  final String avatarUrl;
  final String accountNumber;
  final String ifsc;
  final String branch;
  final bool isEmailVerified;
  final bool isMpinSet;
  final DateTime? memberSince;

  const ProfileEntity({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    required this.kycStatus,
    required this.avatarUrl,
    required this.accountNumber,
    required this.ifsc,
    required this.branch,
    required this.isEmailVerified,
    required this.isMpinSet,
    required this.memberSince,
  });

  bool get hasAvatar => avatarUrl.isNotEmpty;
  bool get isKycVerified => kycStatus.toLowerCase() == 'verified';

  /// The photo address: a plain string or an object such as `{url: ...}`.
  static String _avatarFrom(Map<String, dynamic> user) {
    for (final key in const [
      'avatar', 'avatarUrl', 'profileImage', 'profilePicture', 'profilePhoto',
      'photo', 'image',
    ]) {
      final value = user[key];
      if (value is String && value.trim().isNotEmpty) return value.trim();
      if (value is Map) {
        final url = toStr(pickFirst(
          Map<String, dynamic>.from(value),
          const ['url', 'secure_url', 'path', 'location'],
        ));
        if (url.isNotEmpty) return url;
      }
    }
    return '';
  }

  factory ProfileEntity.fromJson(Map<String, dynamic> json) {
    final dataRaw = json['data'];
    final root = dataRaw is Map ? Map<String, dynamic>.from(dataRaw) : json;
    final userRaw = root['user'];
    final user = userRaw is Map ? Map<String, dynamic>.from(userRaw) : root;
    final accountRaw = root['account'] ?? user['account'] ?? json['account'];
    final account = accountRaw is Map
        ? Map<String, dynamic>.from(accountRaw)
        : const <String, dynamic>{};

    return ProfileEntity(
      id: toStr(pickFirst(user, const ['id', '_id'])),
      name: toStr(pickFirst(user, const ['name', 'fullName'])),
      email: toStr(user['email']),
      phone: toStr(pickFirst(user, const ['phone', 'mobile'])),
      kycStatus: toStr(user['kycStatus'], 'pending'),
      avatarUrl: _avatarFrom(user),
      accountNumber: toStr(account['accountNumber']),
      ifsc: toStr(pickFirst(account, const ['ifscCode', 'ifsc'])),
      branch: toStr(account['branch']),
      isEmailVerified: user['isEmailVerified'] == true,
      isMpinSet: user['isMpinSet'] == true,
      memberSince: toDate(user['createdAt']),
    );
  }
}