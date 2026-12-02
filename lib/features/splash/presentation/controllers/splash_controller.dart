import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/storage/secure_session_storage.dart';
import '../../../../core/utils/jwt_utils.dart';
import '../../../auth/data/repository/auth_repository_impl.dart';
import '../../../auth/presentation/controllers/login_controller.dart';

enum SplashNavigationTarget { login, main }

class SplashController extends AsyncNotifier<SplashNavigationTarget> {
  @override
  FutureOr<SplashNavigationTarget> build() async {
    final storage = ref.read(secureSessionStorageProvider);

    try {
      final isLoggedOut = await storage.isLoggedOut();
      if (isLoggedOut) return SplashNavigationTarget.login;

      // A saved session is only worth opening if its token is still valid.
      // Without this check the Home page opened with a dead token and every
      // request ended in 401.
      final token = await storage.readToken();
      if (token == null || token.trim().isEmpty || isJwtExpired(token)) {
        await _endSession(storage);
        return SplashNavigationTarget.login;
      }

      try {
        // Ask the server: this is the real test of the token, and it also loads
        // the signed-in user for the rest of the app. Skip global session-expiry
        // restart here because SplashController itself routes 401 -> login.
        final user = await ref
            .read(authRepositoryProvider)
            .getMe(skipSessionExpiry: true)
            .timeout(const Duration(seconds: 6));
        if (ref.mounted) {
          ref.read(currentUserProvider.notifier).setUser(user);
        }
        return SplashNavigationTarget.main;
      } on DioException catch (e) {
        final status = e.response?.statusCode;
        if (status == 401 || status == 403 || status == 404) {
          await _endSession(storage);
          return SplashNavigationTarget.login;
        }
        // Server or network problem: keep the session, the screens show their
        // own errors and can retry.
        return SplashNavigationTarget.main;
      } catch (_) {
        return SplashNavigationTarget.main;
      }
    } catch (_) {
      await _endSession(storage);
      return SplashNavigationTarget.login;
    }
  }

  Future<void> _endSession(SecureSessionStorage storage) async {
    try {
      await storage.clearAll();
      await storage.markLoggedOut();
    } catch (_) {}
  }
}