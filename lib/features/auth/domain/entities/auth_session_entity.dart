import 'user_entity.dart';

class AuthSessionEntity {
  final String token;
  final UserEntity? user;
  final AccountEntity? account;

  const AuthSessionEntity({
    required this.token,
    this.user,
    this.account,
  });

  factory AuthSessionEntity.fromJson(Map<String, dynamic> json) {
    final userJson = json['user'] is Map ? Map<String, dynamic>.from(json['user']) : null;
    final accountJson = json['account'] is Map ? Map<String, dynamic>.from(json['account']) : null;

    return AuthSessionEntity(
      token: json['token']?.toString() ?? '',
      user: userJson != null ? UserEntity.fromJson(userJson, accountJson) : null,
      account: accountJson != null ? AccountEntity.fromJson(accountJson) : null,
    );
  }
}
