import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/storage/secure_session_storage.dart';
import '../../data/repository/auth_repository_impl.dart';
import '../../domain/entities/auth_session_entity.dart';
import '../../domain/entities/user_entity.dart';

// Current active authenticated user state provider
class CurrentUserNotifier extends Notifier<UserEntity?> {
  @override
  UserEntity? build() => null;

  void setUser(UserEntity? user) => state = user;
}

final currentUserProvider =
    NotifierProvider<CurrentUserNotifier, UserEntity?>(CurrentUserNotifier.new);

class LoginState {
  final bool isLoading;
  final String? errorMessage;
  final bool requiresMpinSetup;
  final AuthSessionEntity? session;

  const LoginState({
    this.isLoading = false,
    this.errorMessage,
    this.requiresMpinSetup = false,
    this.session,
  });

  LoginState copyWith({
    bool? isLoading,
    String? errorMessage,
    bool? requiresMpinSetup,
    AuthSessionEntity? session,
  }) {
    return LoginState(
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
      requiresMpinSetup: requiresMpinSetup ?? this.requiresMpinSetup,
      session: session ?? this.session,
    );
  }
}

class LoginController extends Notifier<LoginState> {
  @override
  LoginState build() => const LoginState();

  Future<bool> loginWithPassword({
    required String email,
    required String password,
  }) async {
    state = state.copyWith(isLoading: true, errorMessage: null, requiresMpinSetup: false);

    try {
      final repo = ref.read(authRepositoryProvider);
      final session = await repo.loginWithPassword(email: email, password: password);

      final storage = ref.read(secureSessionStorageProvider);
      await storage.saveToken(session.token);
      await storage.markLoggedIn();

      if (session.user != null) {
        ref.read(currentUserProvider.notifier).setUser(session.user);
      }

      state = state.copyWith(isLoading: false, session: session);
      return true;
    } on DioException catch (e) {
      final data = e.response?.data;
      String message = 'Login failed. Please check your credentials.';
      if (data is Map && data['message'] != null) {
        message = data['message'].toString();
      }
      state = state.copyWith(isLoading: false, errorMessage: message);
      return false;
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
      return false;
    }
  }

  Future<bool> loginWithMpin({
    String? email,
    String? phone,
    required String mpin,
  }) async {
    state = state.copyWith(isLoading: true, errorMessage: null, requiresMpinSetup: false);

    try {
      final repo = ref.read(authRepositoryProvider);
      final session = await repo.loginWithMpin(email: email, phone: phone, mpin: mpin);

      final storage = ref.read(secureSessionStorageProvider);
      await storage.saveToken(session.token);
      await storage.saveMpin(mpin);
      await storage.markLoggedIn();

      if (session.user != null) {
        ref.read(currentUserProvider.notifier).setUser(session.user);
      }

      state = state.copyWith(isLoading: false, session: session);
      return true;
    } on DioException catch (e) {
      final data = e.response?.data;
      bool reqMpin = false;
      String message = 'Invalid MPIN or credentials.';

      if (data is Map) {
        if (data['requiresMpinSetup'] == true) {
          reqMpin = true;
          message = data['message']?.toString() ??
              'MPIN has not been generated for this account yet. Please log in using your password.';
        } else if (data['message'] != null) {
          message = data['message'].toString();
        }
      }

      state = state.copyWith(
        isLoading: false,
        errorMessage: message,
        requiresMpinSetup: reqMpin,
      );
      return false;
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
      return false;
    }
  }

  // Google Login
  Future<bool> googleLogin({
    required String idToken,
    String? email,
    String? name,
    String? googleId,
    String? phone,
  }) async {
    state = state.copyWith(isLoading: true, errorMessage: null);

    try {
      final repo = ref.read(authRepositoryProvider);
      final session = await repo.googleLogin(
        idToken: idToken,
        email: email,
        name: name,
        googleId: googleId,
        phone: phone,
      );

      final storage = ref.read(secureSessionStorageProvider);
      await storage.saveToken(session.token);
      await storage.markLoggedIn();

      if (session.user != null) {
        ref.read(currentUserProvider.notifier).setUser(session.user);
      }

      state = state.copyWith(isLoading: false, session: session);
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: 'Google sign-in failed: $e');
      return false;
    }
  }
}

final loginControllerProvider = NotifierProvider<LoginController, LoginState>(() {
  return LoginController();
});
