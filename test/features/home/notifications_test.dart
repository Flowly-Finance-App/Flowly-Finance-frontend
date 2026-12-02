import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flowly_finance_app/features/home/data/repository/notifications_repository_imp.dart';
import 'package:flowly_finance_app/features/home/domain/entities/app_notification_entity.dart';
import 'package:flowly_finance_app/features/home/domain/repository/notifications_repository.dart';
import 'package:flowly_finance_app/features/home/presentation/providers/notification_socket_provider.dart';
import 'package:flowly_finance_app/features/home/presentation/screens/notifications_screen.dart';
import 'package:flowly_finance_app/features/home/presentation/widgets/notification_bell.dart';

class _FakeNotificationsRepository implements NotificationsRepository {
  List<AppNotificationEntity> store;
  bool shouldFailMarkRead = false;
  int lastPage = 0;
  bool lastUnreadOnly = false;
  String? lastType;

  _FakeNotificationsRepository(this.store);

  @override
  Future<NotificationsPage> fetchMy({
    int page = 1,
    int limit = 20,
    bool unreadOnly = false,
    String? type,
  }) async {
    lastPage = page;
    lastUnreadOnly = unreadOnly;
    lastType = type;

    final filtered = store.where((n) {
      if (unreadOnly && n.isRead) return false;
      if (type != null && n.type.toLowerCase() != type.toLowerCase()) {
        return false;
      }
      return true;
    }).toList();

    final unreadCount = store.where((n) => !n.isRead).length;
    return NotificationsPage(
      items: filtered,
      unreadCount: unreadCount,
      total: filtered.length,
      page: page,
      hasMore: false,
      unreadOnly: unreadOnly,
      typeFilter: type,
    );
  }

  @override
  Future<MarkReadResult> markRead(String id) async {
    if (shouldFailMarkRead) {
      throw Exception('Network error');
    }
    AppNotificationEntity? updated;
    store = store.map((n) {
      if (n.id != id) return n;
      updated = n.copyWith(isRead: true, readAt: DateTime(2026, 12, 1));
      return updated!;
    }).toList();
    return MarkReadResult(
      notification: updated,
      unreadCount: store.where((n) => !n.isRead).length,
    );
  }

  @override
  Future<int> markAllRead() async {
    store = store.map((n) => n.copyWith(isRead: true)).toList();
    return 0;
  }

  @override
  Future<int?> delete(String id) async {
    store = store.where((n) => n.id != id).toList();
    return store.where((n) => !n.isRead).length;
  }

  @override
  Future<String> reportNotification({
    required String notificationId,
    required String reason,
  }) async {
    store = store.map((n) {
      if (n.id != notificationId) return n;
      return n.copyWith(
        isRead: true,
        meta: {...n.meta, 'reported': true, 'reportReason': reason},
      );
    }).toList();
    return 'Suspicious transaction reported. Outgoing transfers paused.';
  }
}

void main() {
  group('AppNotificationEntity', () {
    test('parses backend payload, status, readAt, and meta classifications', () {
      final emi = AppNotificationEntity.fromJson({
        '_id': 'n1',
        'type': 'emi',
        'title': 'EMI Payment Successful',
        'message': 'Your EMI payment of ₹4,500 was processed.',
        'status': 'unread',
        'createdAt': '2026-12-01T08:00:00.000Z',
        'meta': {
          'loanId': 'loan_123',
          'receiptNumber': 'FLWRP-20261201-ABC',
        },
      });

      expect(emi.id, 'n1');
      expect(emi.isRead, isFalse);
      expect(emi.isEmi, isTrue);
      expect(emi.isDebitLike, isTrue);
      expect(emi.canReportTransaction, isTrue);
      expect(emi.loanId, 'loan_123');
      expect(emi.receiptNumber, 'FLWRP-20261201-ABC');

      final readNotif = AppNotificationEntity.fromJson({
        '_id': 'n2',
        'type': 'kyc',
        'title': 'KYC Approved',
        'message': 'Your account is active.',
        'status': 'read',
        'readAt': '2026-12-01T09:00:00.000Z',
      });

      expect(readNotif.isRead, isTrue);
      expect(readNotif.readAt, isNotNull);
      expect(readNotif.isKyc, isTrue);
      expect(readNotif.canReportTransaction, isFalse);
    });
  });

  group('NotificationsScreen & NotificationBell Widget Tests', () {
    late _FakeNotificationsRepository repo;

    setUp(() {
      repo = _FakeNotificationsRepository([
        AppNotificationEntity(
          id: 'n1',
          type: 'emi',
          title: 'EMI Payment Successful',
          message: 'Installment #2 paid.',
          status: 'unread',
          createdAt: DateTime.now().subtract(const Duration(minutes: 5)),
          isRead: false,
          meta: const {'loanId': 'loan_1', 'receiptNumber': 'FLWRP-1'},
        ),
        AppNotificationEntity(
          id: 'n2',
          type: 'transfer',
          title: 'Transfer Sent',
          message: '₹1,000 sent to 5010010006',
          status: 'read',
          createdAt: DateTime.now().subtract(const Duration(hours: 2)),
          readAt: DateTime.now().subtract(const Duration(hours: 1)),
          isRead: true,
          meta: const {'receiptNumber': 'FLWTR-1'},
        ),
      ]);
    });

    testWidgets('NotificationBell displays live unread badge count',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            notificationsRepositoryProvider.overrideWithValue(repo),
            notificationSocketProvider.overrideWithValue(null),
          ],
          child: const MaterialApp(
            home: Scaffold(body: Center(child: NotificationBell())),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('1'), findsOneWidget);
    });

    testWidgets('NotificationsScreen fetches, filters, marks read, and marks all read',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            notificationsRepositoryProvider.overrideWithValue(repo),
          ],
          child: const MaterialApp(
            home: NotificationsScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('EMI Payment Successful'), findsOneWidget);
      expect(find.text('Transfer Sent'), findsOneWidget);
      expect(find.text('Mark all read'), findsOneWidget);

      // Filter by Unread tab -> calls backend with unreadOnly = true
      await tester.tap(find.text('Unread (1)'));
      await tester.pumpAndSettle();
      expect(repo.lastUnreadOnly, isTrue);
      expect(find.text('EMI Payment Successful'), findsOneWidget);
      expect(find.text('Transfer Sent'), findsNothing);

      // Switch back to All and mark individual notification as read
      await tester.tap(find.text('All'));
      await tester.pumpAndSettle();
      expect(find.text('All (2)'), findsOneWidget);
      expect(repo.lastUnreadOnly, isFalse);

      await tester.tap(find.text('Mark read'));
      await tester.pumpAndSettle();

      expect(repo.store.first.isRead, isTrue);
      expect(find.text('Mark all read'), findsNothing);
    });
  });
}
