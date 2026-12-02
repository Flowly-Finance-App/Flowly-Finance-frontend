class AccountEntity {
  final String id;
  final String accountNumber;
  final double balance;
  final String ifscCode;
  final String branch;
  final String status;

  const AccountEntity({
    required this.id,
    required this.accountNumber,
    required this.balance,
    required this.ifscCode,
    required this.branch,
    required this.status,
  });

  factory AccountEntity.fromJson(Map<String, dynamic> json) {
    return AccountEntity(
      id: (json['_id'] ?? json['id'] ?? '').toString(),
      accountNumber: json['accountNumber']?.toString() ?? '',
      balance: (json['balance'] is num) ? (json['balance'] as num).toDouble() : 0.0,
      ifscCode: json['ifscCode']?.toString() ?? 'FLOW0001001',
      branch: json['branch']?.toString() ?? 'Kochi Main',
      status: json['status']?.toString() ?? 'active',
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'accountNumber': accountNumber,
    'balance': balance,
    'ifscCode': ifscCode,
    'branch': branch,
    'status': status,
  };
}

class UserEntity {
  final String id;
  final String name;
  final String email;
  final String phone;
  final String role;
  final String kycStatus;
  final bool isMpinSet;
  final bool isEmailVerified;
  final String status;
  final AccountEntity? account;

  const UserEntity({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    required this.role,
    required this.kycStatus,
    required this.isMpinSet,
    required this.isEmailVerified,
    this.status = 'active',
    this.account,
  });

  factory UserEntity.fromJson(Map<String, dynamic> json, [Map<String, dynamic>? accountJson]) {
    final acc = accountJson ?? (json['account'] is Map ? Map<String, dynamic>.from(json['account']) : null);

    return UserEntity(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      name: json['name']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      phone: json['phone']?.toString() ?? json['mobile']?.toString() ?? '',
      role: json['role']?.toString() ?? 'customer',
      kycStatus: json['kycStatus']?.toString() ?? 'pending',
      isMpinSet: json['isMpinSet'] == true,
      isEmailVerified: json['isEmailVerified'] == true,
      status: json['status']?.toString() ?? 'active',
      account: acc != null ? AccountEntity.fromJson(acc) : null,
    );
  }

  UserEntity copyWith({
    String? id,
    String? name,
    String? email,
    String? phone,
    String? role,
    String? kycStatus,
    bool? isMpinSet,
    bool? isEmailVerified,
    String? status,
    AccountEntity? account,
  }) {
    return UserEntity(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      role: role ?? this.role,
      kycStatus: kycStatus ?? this.kycStatus,
      isMpinSet: isMpinSet ?? this.isMpinSet,
      isEmailVerified: isEmailVerified ?? this.isEmailVerified,
      status: status ?? this.status,
      account: account ?? this.account,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'email': email,
    'phone': phone,
    'role': role,
    'kycStatus': kycStatus,
    'isMpinSet': isMpinSet,
    'isEmailVerified': isEmailVerified,
    'status': status,
    if (account != null) 'account': account!.toJson(),
  };
}
