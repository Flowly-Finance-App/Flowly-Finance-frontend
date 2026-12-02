import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flowly_finance_app/core/network/dio/secure_file_loader.dart';
import 'package:flowly_finance_app/features/more/data/repository/more_repository_impl.dart';
import 'package:flowly_finance_app/features/more/domain/entities/menu_item_entity.dart';
import 'package:flowly_finance_app/features/more/domain/entities/profile_entity.dart';
import 'package:flowly_finance_app/features/more/domain/entities/support_ticket_entity.dart';
import 'package:flowly_finance_app/features/more/domain/repository/more_repository.dart';
import 'package:flowly_finance_app/features/more/presentation/screens/more_screen.dart';
import 'package:flowly_finance_app/features/more/presentation/screens/profile_screen.dart';
import 'package:flowly_finance_app/features/more/presentation/widgets/more_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Valid 1x1 transparent PNG bytes.
final _pngBytes = Uint8List.fromList([
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
  0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
]);

class _FakeSecureFileLoader extends SecureFileLoader {
  _FakeSecureFileLoader({this.shouldFail = false}) : super(Dio());

  bool shouldFail;
  final List<String> requestedUrls = [];

  @override
  Future<SecureFile> load(String raw) async {
    requestedUrls.add(raw);
    if (shouldFail) {
      throw const SecureFileException('File not found', statusCode: 404);
    }
    return SecureFile(
      bytes: _pngBytes,
      contentType: 'image/png',
      sourceUrl: raw,
    );
  }
}

class _FakeMoreRepository implements MoreRepository {
  ProfileEntity profile;
  Completer<ProfileEntity>? delayedProfileCompleter;
  String? updatedName;
  String? updatedPhone;
  int deleteAvatarCalls = 0;

  _FakeMoreRepository(this.profile);

  @override
  List<MenuItemEntity> getMenuItems() => const [
        MenuItemEntity(
          id: 'security',
          title: 'Security',
          subtitle: 'Change MPIN and password',
          icon: Icons.security_outlined,
        ),
      ];

  @override
  Future<ProfileEntity> fetchProfile() {
    if (delayedProfileCompleter != null) {
      return delayedProfileCompleter!.future;
    }
    return Future.value(profile);
  }

  @override
  Future<String> updateProfile({
    required String name,
    required String phone,
  }) async {
    updatedName = name;
    updatedPhone = phone;
    profile = ProfileEntity(
      id: profile.id,
      name: name,
      email: profile.email,
      phone: phone,
      kycStatus: profile.kycStatus,
      avatarUrl: profile.avatarUrl,
      accountNumber: profile.accountNumber,
      ifsc: profile.ifsc,
      branch: profile.branch,
      isEmailVerified: profile.isEmailVerified,
      isMpinSet: profile.isMpinSet,
      memberSince: profile.memberSince,
    );
    return 'Profile updated.';
  }

  @override
  Future<String> uploadAvatar(String filePath) async => 'Profile photo updated.';

  @override
  Future<String> deleteAvatar() async {
    deleteAvatarCalls++;
    profile = ProfileEntity(
      id: profile.id,
      name: profile.name,
      email: profile.email,
      phone: profile.phone,
      kycStatus: profile.kycStatus,
      avatarUrl: '',
      accountNumber: profile.accountNumber,
      ifsc: profile.ifsc,
      branch: profile.branch,
      isEmailVerified: profile.isEmailVerified,
      isMpinSet: profile.isMpinSet,
      memberSince: profile.memberSince,
    );
    return 'Profile photo removed.';
  }

  @override
  Future<void> logout() async {}

  @override
  Future<List<SupportTicketEntity>> fetchTickets() async => const [];

  @override
  Future<SupportTicketEntity> fetchTicket(String id) async =>
      throw UnimplementedError();

  @override
  Future<String> createTicket({
    required String subject,
    required String message,
  }) async =>
      '';

  @override
  Future<String> replyTicket({
    required String id,
    required String message,
  }) async =>
      '';
}

ProfileEntity _sampleProfile({String avatarUrl = '/uploads/avatar_1.png'}) {
  return ProfileEntity(
    id: 'user_1',
    name: 'Asha Nair',
    email: 'asha@flowly.in',
    phone: '9876543210',
    kycStatus: 'verified',
    avatarUrl: avatarUrl,
    accountNumber: 'FLW001234',
    ifsc: 'FLWY0000101',
    branch: 'Kochi Main Branch',
    isEmailVerified: true,
    isMpinSet: true,
    memberSince: DateTime(2026, 1, 15),
  );
}

void main() {
  group('ProfileEntity parsing', () {
    test('parses flat user JSON and data-wrapped user JSON', () {
      final wrapped = ProfileEntity.fromJson({
        'success': true,
        'data': {
          'user': {
            '_id': 'u1',
            'fullName': 'Alen Daniel',
            'email': 'alen@flowly.in',
            'mobile': '9123456789',
            'kycStatus': 'verified',
            'avatar': {'url': '/uploads/alen.png'},
            'isEmailVerified': true,
            'isMpinSet': true,
          },
          'account': {
            'accountNumber': 'FLW9988',
            'ifscCode': 'FLWY0001',
            'branch': 'Ernakulam',
          },
        },
      });

      expect(wrapped.id, 'u1');
      expect(wrapped.name, 'Alen Daniel');
      expect(wrapped.email, 'alen@flowly.in');
      expect(wrapped.phone, '9123456789');
      expect(wrapped.avatarUrl, '/uploads/alen.png');
      expect(wrapped.accountNumber, 'FLW9988');
      expect(wrapped.ifsc, 'FLWY0001');
      expect(wrapped.branch, 'Ernakulam');
      expect(wrapped.isKycVerified, isTrue);
    });
  });

  group('ProfileAvatar async handling', () {
    testWidgets(
      'transitions from empty to avatarUrl and bumps version without async setState error',
      (tester) async {
        final loader = _FakeSecureFileLoader();

        Widget buildAvatar(String url, int version) {
          return ProviderScope(
            overrides: [secureFileLoaderProvider.overrideWithValue(loader)],
            child: MaterialApp(
              home: Scaffold(
                body: ProfileAvatar(
                  name: 'Asha Nair',
                  avatarUrl: url,
                  size: 64,
                  version: version,
                ),
              ),
            ),
          );
        }

        // Start empty (initial fallback 'A').
        await tester.pumpWidget(buildAvatar('', 0));
        expect(find.text('A'), findsOneWidget);
        expect(loader.requestedUrls, isEmpty);

        // Update avatarUrl -> triggers didUpdateWidget (previously crashed).
        await tester.pumpWidget(buildAvatar('/uploads/avatar_1.png', 0));
        await tester.pumpAndSettle();

        expect(loader.requestedUrls, ['/uploads/avatar_1.png']);
        expect(find.byType(Image), findsOneWidget);

        // Bump version -> triggers reload cleanly.
        await tester.pumpWidget(buildAvatar('/uploads/avatar_1.png', 1));
        await tester.pumpAndSettle();
        expect(
          loader.requestedUrls,
          ['/uploads/avatar_1.png', '/uploads/avatar_1.png'],
        );

        // Clearing avatarUrl restores initial letter.
        await tester.pumpWidget(buildAvatar('', 2));
        await tester.pumpAndSettle();
        expect(find.text('A'), findsOneWidget);
        expect(find.byType(Image), findsNothing);
      },
    );

    testWidgets('falls back to initial letter when SecureFileLoader fails',
        (tester) async {
      final loader = _FakeSecureFileLoader(shouldFail: true);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [secureFileLoaderProvider.overrideWithValue(loader)],
          child: const MaterialApp(
            home: Scaffold(
              body: ProfileAvatar(
                name: 'Asha Nair',
                avatarUrl: '/uploads/missing.png',
                size: 50,
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();
      expect(find.text('A'), findsOneWidget);
      expect(find.byType(Image), findsNothing);
    });
  });

  group('MoreScreen & ProfileScreen flows', () {
    testWidgets(
      'MoreScreen loads async profile with avatar without setState Future error',
      (tester) async {
        final loader = _FakeSecureFileLoader();
        final repo = _FakeMoreRepository(_sampleProfile());
        final completer = Completer<ProfileEntity>();
        repo.delayedProfileCompleter = completer;

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              secureFileLoaderProvider.overrideWithValue(loader),
              moreRepositoryProvider.overrideWithValue(repo),
            ],
            child: const MaterialApp(home: MoreScreen()),
          ),
        );

        // First frame while profile is loading: avatarUrl is ''.
        await tester.pump();
        expect(find.text('Account & Services'), findsOneWidget);

        // Complete profile fetch -> MoreScreen rebuilds ProfileAvatar with avatarUrl.
        repo.delayedProfileCompleter = null;
        completer.complete(_sampleProfile());
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Asha Nair'), findsOneWidget);
        expect(find.byType(Image), findsOneWidget);
      },
    );

    testWidgets(
      'ProfileScreen loads details, saves profile edits, and removes avatar cleanly',
      (tester) async {
        final loader = _FakeSecureFileLoader();
        final repo = _FakeMoreRepository(_sampleProfile());

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              secureFileLoaderProvider.overrideWithValue(loader),
              moreRepositoryProvider.overrideWithValue(repo),
            ],
            child: const MaterialApp(home: ProfileScreen()),
          ),
        );

        await tester.pumpAndSettle();

        expect(find.text('Profile'), findsOneWidget);
        expect(find.text('Change photo'), findsOneWidget);
        expect(find.text('Remove'), findsOneWidget);

        await tester.scrollUntilVisible(
          find.text('Kochi Main Branch'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('FLW001234'), findsOneWidget);
        expect(find.text('Kochi Main Branch'), findsOneWidget);

        // Update name and submit.
        await tester.scrollUntilVisible(
          find.widgetWithText(TextFormField, 'Asha Nair'),
          -200,
          scrollable: find.byType(Scrollable).first,
        );
        final nameField = find.widgetWithText(TextFormField, 'Asha Nair');
        await tester.enterText(nameField, 'Asha Menon');
        await tester.scrollUntilVisible(
          find.text('Save Changes'),
          150,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.text('Save Changes'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(repo.updatedName, 'Asha Menon');
        expect(repo.updatedPhone, '9876543210');
        expect(find.text('Profile updated.'), findsOneWidget);
        ScaffoldMessenger.of(tester.element(find.byType(ProfileScreen)))
            .clearSnackBars();
        await tester.pumpAndSettle();

        // Remove photo via dialog confirmation.
        await tester.scrollUntilVisible(
          find.text('Remove'),
          -200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.text('Remove'));
        await tester.pumpAndSettle();
        expect(find.text('Remove profile photo?'), findsOneWidget);

        await tester.tap(find.widgetWithText(TextButton, 'Remove'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(repo.deleteAvatarCalls, 1);
        expect(find.text('Profile photo removed.'), findsOneWidget);
        await tester.pumpAndSettle();
        expect(find.text('Add photo'), findsOneWidget);
      },
    );
  });
}
