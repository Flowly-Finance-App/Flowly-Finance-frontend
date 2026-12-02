import 'dart:convert';

/// True when [token] is a JWT whose `exp` time has already passed (with a small
/// safety margin). A token that is not a readable JWT is NOT reported as
/// expired: the server is then the one to decide.
bool isJwtExpired(String token, {Duration margin = const Duration(seconds: 30)}) {
  try {
    final parts = token.split('.');
    if (parts.length != 3) return false;

    var payload = parts[1].replaceAll('-', '+').replaceAll('_', '/');
    while (payload.length % 4 != 0) {
      payload += '=';
    }
    final json = jsonDecode(utf8.decode(base64.decode(payload)));
    if (json is! Map) return false;

    final exp = json['exp'];
    if (exp is! num) return false;

    final expiresAt = DateTime.fromMillisecondsSinceEpoch(exp.toInt() * 1000);
    return DateTime.now().isAfter(expiresAt.subtract(margin));
  } catch (_) {
    return false;
  }
}