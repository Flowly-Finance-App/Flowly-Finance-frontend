import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flowly_finance_app/core/storage/secure_session_storage.dart';
import 'package:flowly_finance_app/features/auth/data/datasource/auth_remote_datasource.dart';
import 'package:flowly_finance_app/features/auth/data/repository/auth_repository_impl.dart';
import 'package:flowly_finance_app/features/auth/domain/entities/user_entity.dart';
import 'package:flowly_finance_app/features/auth/domain/repository/auth_repository.dart';
import 'package:flowly_finance_app/features/auth/presentation/controllers/login_controller.dart';
import 'package:flowly_finance_app/features/more/domain/entities/menu_item_entity.dart';
import 'package:flowly_finance_app/features/more/domain/entities/profile_entity.dart';
import 'package:flowly_finance_app/features/more/domain/entities/support_ticket_entity.dart';
import 'package:flowly_finance_app/features/more/domain/repository/more_repository.dart';
import 'package:flowly_finance_app/features/more/data/repository/more_repository_impl.dart';
import 'package:flowly_finance_app/features/more/presentation/screens/change_credential_screen.dart';
import 'package:flowly_finance_app/features/more/presentation/screens/security_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

class _InMemorySecureStorage extends FlutterSecureStorage {
  final Map<String, String> data = {};

  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async =>
      data[key];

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
  }) async =>
      data.clear();
}

class _FakeAuthRepository implements AuthRepository {
  final List<String> calls = [];
  String? lastEmail;
  String? lastPurpose;
  String? lastOtp;
  String? lastNewMpin;
  String? lastNewPassword;
  bool failSendOtp = false;

  @override
  Future<void> sendEmailOtp({
    required String email,
    String purpose = 'registration',
  }) async {
    calls.add('send:$purpose');
    lastEmail = email;
    lastPurpose = purpose;
    if (failSendOtp) {
      throw Exception('Failed to deliver OTP email.');
    }
  }

  @override
  Future<void> verifyEmailOtp({
    required String email,
    required String otp,
    String purpose = 'registration',
  }) async {
    calls.add('verify:$purpose');
    lastEmail = email;
    lastOtp = otp;
    lastPurpose = purpose;
  }

  @override
  Future<void> resetMpin({
    required String email,
    required String otp,
    required String newMpin,
  }) async {
    calls.add('resetMpin');
    lastEmail = email;
    lastOtp = otp;
    lastNewMpin = newMpin;
  }

  @override
  Future<void> resetPassword({
    required String email,
    required String otp,
    required String newPassword,
  }) async {
    calls.add('resetPassword');
    lastEmail = email;
    lastOtp = otp;
    lastNewPassword = newPassword;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeMoreRepository implements MoreRepository {
  @override
  Future<ProfileEntity> fetchProfile() async => const ProfileEntity(
        id: 'u1',
        name: 'Asha Verma',
        email: 'asha.profile@flowly.test',
        phone: '9876543210',
        kycStatus: 'verified',
        avatarUrl: '',
        accountNumber: '5010010001',
        ifsc: 'FLOW0001001',
        branch: 'Kochi Main Branch',
        isEmailVerified: true,
        isMpinSet: true,
        memberSince: null,
      );

  @override
  List<MenuItemEntity> getMenuItems() => const [];

  @override
  Future<void> logout() async {}

  @override
  Future<String> updateProfile({required String name, required String phone}) async => 'ok';

  @override
  Future<String> uploadAvatar(String filePath) async => 'ok';

  @override
  Future<String> deleteAvatar() async => 'ok';

  @override
  Future<List<SupportTicketEntity>> fetchTickets() async => const [];

  @override
  Future<SupportTicketEntity> fetchTicket(String id) async => throw UnimplementedError();

  @override
  Future<String> createTicket({required String subject, required String message}) async => 'ok';

  @override
  Future<String> replyTicket({required String id, required String message}) async => 'ok';
}

class _NullUserNotifier extends CurrentUserNotifier {
  @override
  UserEntity? build() => null;
}

class _MockAdapter implements HttpClientAdapter {
  final Map<String, dynamic> payload;
  _MockAdapter(this.payload);

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromString(
      '{"emailDelivered":${payload['emailDelivered']},"message":"${payload['message']}"}',
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }
}

void main() {
  group('OTP delivery error surfacing & More Security flows', () {
    test('AuthRemoteDataSource throws if server reports emailDelivered: false', () async {
      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:5000/api'));
      dio.httpClientAdapter = _MockAdapter({
        'emailDelivered': false,
        'message': 'SMTP not configured',
      });
      final ds = AuthRemoteDataSource(dio);

      await expectLater(
        ds.sendEmailOtp(email: 'asha@flowly.test', purpose: 'reset_mpin'),
        throwsException,
      );
    });

    testWidgets('SecurityScreen resolves email from profileProvider when currentUser is null and completes MPIN change', (tester) async {
      final authRepo = _FakeAuthRepository();
      final moreRepo = _FakeMoreRepository();
      final storageBacking = _InMemorySecureStorage();
      final storage = SecureSessionStorage(storageBacking);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(authRepo),
            moreRepositoryProvider.overrideWithValue(moreRepo),
            secureSessionStorageProvider.overrideWithValue(storage),
            currentUserProvider.overrideWith(_NullUserNotifier.new),
          ],
          child: const MaterialApp(
            home: SecurityScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.textContaining('asha.profile@flowly.test'),
        findsOneWidget,
      );

      await tester.tap(find.text('Change MPIN'));
      await tester.pumpAndSettle();

      expect(find.byType(ChangeCredentialScreen), findsOneWidget);
      await tester.tap(find.text('Send Verification Code'));
      await tester.pumpAndSettle();

      expect(authRepo.calls, contains('send:reset_mpin'));
      expect(authRepo.lastEmail, 'asha.profile@flowly.test');
      expect(find.textContaining('Verification code sent to asha.profile@flowly.test'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField).at(0), '123456');
      await tester.tap(find.text('Verify'));
      await tester.pumpAndSettle();

      expect(authRepo.calls, contains('verify:reset_mpin'));
      expect(find.text('Verified ✓'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField).at(1), '2580');
      await tester.enterText(find.byType(TextFormField).at(2), '2580');
      final mpinBtn = find.widgetWithText(ElevatedButton, 'Change MPIN');
      await tester.ensureVisible(mpinBtn);
      await tester.pumpAndSettle();
      await tester.tap(mpinBtn);
      await tester.pumpAndSettle();

      expect(authRepo.calls, contains('resetMpin'));
      expect(authRepo.lastNewMpin, '2580');
      expect(await storage.readMpin(), '2580');
      expect(find.byType(SecurityScreen), findsOneWidget);
    });

    testWidgets('ChangeCredentialScreen Password flow auto-verifies OTP and updates password', (tester) async {
      final authRepo = _FakeAuthRepository();
      final moreRepo = _FakeMoreRepository();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(authRepo),
            moreRepositoryProvider.overrideWithValue(moreRepo),
            currentUserProvider.overrideWith(_NullUserNotifier.new),
          ],
          child: const MaterialApp(
            home: SecurityScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Change Password'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Send Verification Code'));
      await tester.pumpAndSettle();

      expect(authRepo.calls, contains('send:reset_password'));

      await tester.enterText(find.byType(TextFormField).at(0), '654321');
      await tester.enterText(find.byType(TextFormField).at(1), 'StrongPass1');
      await tester.enterText(find.byType(TextFormField).at(2), 'StrongPass1');
      final passBtn = find.widgetWithText(ElevatedButton, 'Change Password');
      await tester.ensureVisible(passBtn);
      await tester.pumpAndSettle();
      await tester.tap(passBtn);
      await tester.pumpAndSettle();

      expect(authRepo.calls, ['send:reset_password', 'verify:reset_password', 'resetPassword']);
      expect(authRepo.lastOtp, '654321');
      expect(authRepo.lastNewPassword, 'StrongPass1');
      expect(find.byType(SecurityScreen), findsOneWidget);
    });
  });
}
