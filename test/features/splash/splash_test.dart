import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flowly_finance_app/core/storage/secure_session_storage.dart';
import 'package:flowly_finance_app/features/auth/data/repository/auth_repository_impl.dart';
import 'package:flowly_finance_app/features/auth/domain/entities/user_entity.dart';
import 'package:flowly_finance_app/features/auth/domain/repository/auth_repository.dart';
import 'package:flowly_finance_app/features/auth/presentation/controllers/login_controller.dart';
import 'package:flowly_finance_app/features/auth/presentation/screens/login_screen.dart';
import 'package:flowly_finance_app/features/splash/presentation/providers/splash_provider.dart';
import 'package:flowly_finance_app/features/splash/presentation/screens/splash_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

String _buildJwt(DateTime expiresAt) {
  String encode(Map<String, dynamic> map) =>
      base64Url.encode(utf8.encode(jsonEncode(map))).replaceAll('=', '');
  return '${encode({'alg': 'HS256', 'typ': 'JWT'})}.'
      '${encode({'sub': 'usr_1', 'exp': expiresAt.millisecondsSinceEpoch ~/ 1000})}.'
      'sig';
}

class _InMemorySecureStorage extends FlutterSecureStorage {
  final Map<String, String> data = {};
  bool throwOnRead = false;
  bool throwOnWrite = false;
  bool throwOnDeleteAll = false;

  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (throwOnRead) {
      throw PlatformException(code: 'KEYSTORE_ERROR', message: 'Decryption failed');
    }
    return data[key];
  }

  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (throwOnWrite) {
      throw PlatformException(code: 'KEYSTORE_ERROR', message: 'Write failed');
    }
    if (value == null) {
      data.remove(key);
    } else {
      data[key] = value;
    }
  }

  @override
  Future<void> deleteAll({
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (throwOnDeleteAll) {
      throw PlatformException(code: 'KEYSTORE_ERROR', message: 'Delete failed');
    }
    data.clear();
  }
}

class _FakeAuthRepository implements AuthRepository {
  Future<UserEntity> Function({bool skipSessionExpiry})? onGetMe;
  bool? lastSkipSessionExpiry;

  @override
  Future<UserEntity> getMe({bool skipSessionExpiry = false}) async {
    lastSkipSessionExpiry = skipSessionExpiry;
    if (onGetMe != null) {
      return onGetMe!(skipSessionExpiry: skipSessionExpiry);
    }
    return const UserEntity(
      id: 'usr_1',
      name: 'Flowly User',
      email: 'user@flowly.test',
      phone: '9876543210',
      role: 'customer',
      kycStatus: 'verified',
      isMpinSet: true,
      isEmailVerified: true,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('SecureSessionStorage & SplashController startup', () {
    test('SecureSessionStorage recovers safely when keystore read throws', () async {
      final backing = _InMemorySecureStorage()
        ..data['auth_token'] = 'corrupt'
        ..data['logged_out'] = 'false'
        ..throwOnRead = true;
      final storage = SecureSessionStorage(backing);

      expect(await storage.isLoggedOut(), isTrue);
      expect(await storage.readToken(), isNull);
      expect(backing.data, isEmpty);
    });

    test('SplashController routes to login when logged out or token missing', () async {
      final backing = _InMemorySecureStorage();
      final storage = SecureSessionStorage(backing);
      final container = ProviderContainer(
        overrides: [
          secureSessionStorageProvider.overrideWithValue(storage),
        ],
      );
      addTearDown(container.dispose);

      final target = await container.read(splashProvider.future);
      expect(target, SplashNavigationTarget.login);
    });

    test('SplashController clears expired token and routes to login', () async {
      final backing = _InMemorySecureStorage()
        ..data['logged_out'] = 'false'
        ..data['auth_token'] = _buildJwt(DateTime.now().subtract(const Duration(minutes: 5)));
      final storage = SecureSessionStorage(backing);
      final container = ProviderContainer(
        overrides: [
          secureSessionStorageProvider.overrideWithValue(storage),
        ],
      );
      addTearDown(container.dispose);

      final target = await container.read(splashProvider.future);
      expect(target, SplashNavigationTarget.login);
      expect(await storage.isLoggedOut(), isTrue);
      expect(await storage.readToken(), isNull);
    });

    test('SplashController validates token via getMe and populates currentUserProvider', () async {
      final backing = _InMemorySecureStorage()
        ..data['logged_out'] = 'false'
        ..data['auth_token'] = _buildJwt(DateTime.now().add(const Duration(hours: 1)));
      final storage = SecureSessionStorage(backing);
      final authRepo = _FakeAuthRepository();

      final container = ProviderContainer(
        overrides: [
          secureSessionStorageProvider.overrideWithValue(storage),
          authRepositoryProvider.overrideWithValue(authRepo),
        ],
      );
      addTearDown(container.dispose);

      final target = await container.read(splashProvider.future);
      expect(target, SplashNavigationTarget.main);
      expect(authRepo.lastSkipSessionExpiry, isTrue);
      expect(container.read(currentUserProvider)?.id, 'usr_1');
    });

    test('SplashController ends session and routes to login on 401 from getMe', () async {
      final backing = _InMemorySecureStorage()
        ..data['logged_out'] = 'false'
        ..data['auth_token'] = _buildJwt(DateTime.now().add(const Duration(hours: 1)));
      final storage = SecureSessionStorage(backing);
      final authRepo = _FakeAuthRepository()
        ..onGetMe = ({bool skipSessionExpiry = false}) async {
          final options = RequestOptions(path: '/auth/me');
          throw DioException(
            requestOptions: options,
            response: Response(requestOptions: options, statusCode: 401),
            type: DioExceptionType.badResponse,
          );
        };

      final container = ProviderContainer(
        overrides: [
          secureSessionStorageProvider.overrideWithValue(storage),
          authRepositoryProvider.overrideWithValue(authRepo),
        ],
      );
      addTearDown(container.dispose);

      final target = await container.read(splashProvider.future);
      expect(target, SplashNavigationTarget.login);
      expect(await storage.isLoggedOut(), isTrue);
    });
  });

  group('SplashScreen widget navigation', () {
    testWidgets('navigates from SplashScreen to LoginScreen when storage fails', (tester) async {
      final backing = _InMemorySecureStorage()..throwOnRead = true;
      final storage = SecureSessionStorage(backing);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            secureSessionStorageProvider.overrideWithValue(storage),
          ],
          child: const MaterialApp(
            home: SplashScreen(),
          ),
        ),
      );

      expect(find.text('Simple. Secure. Reliable.'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 2300));
      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.byType(SplashScreen), findsNothing);
    });

    testWidgets('navigates from SplashScreen to LoginScreen when splashProvider throws', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            splashProvider.overrideWith(_ThrowingSplashController.new),
          ],
          child: const MaterialApp(
            home: SplashScreen(),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 2300));
      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.byType(SplashScreen), findsNothing);
    });
  });
}

class _ThrowingSplashController extends SplashController {
  @override
  Future<SplashNavigationTarget> build() async {
    throw StateError('Simulated startup failure');
  }
}
