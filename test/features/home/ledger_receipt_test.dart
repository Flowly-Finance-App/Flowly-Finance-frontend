import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flowly_finance_app/features/home/data/services/ledger_receipt_service.dart';
import 'package:flowly_finance_app/features/home/domain/entities/app_notification_entity.dart';
import 'package:flowly_finance_app/features/home/domain/entities/dashboard_entity.dart';
import 'package:flowly_finance_app/features/home/presentation/controllers/dashboard_controller.dart';
import 'package:flowly_finance_app/features/home/presentation/controllers/notifications_controller.dart';
import 'package:flowly_finance_app/features/home/presentation/providers/dashboard_provider.dart';
import 'package:flowly_finance_app/features/home/presentation/providers/notification_socket_provider.dart';
import 'package:flowly_finance_app/features/home/presentation/providers/notifications_provider.dart';
import 'package:flowly_finance_app/features/home/presentation/screens/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _RoutingPdfAdapter implements HttpClientAdapter {
  final List<String> requestedPaths = [];
  final Map<String, ({int status, dynamic body, bool isPdf})> routes;

  _RoutingPdfAdapter(this.routes);

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requestedPaths.add(options.path);
    final match = routes[options.path];
    if (match == null) {
      return ResponseBody.fromString(
        '{"message":"Not found"}',
        404,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }
    if (match.isPdf) {
      return ResponseBody.fromBytes(
        match.body as List<int>,
        match.status,
        headers: {
          Headers.contentTypeHeader: ['application/pdf'],
        },
      );
    }
    return ResponseBody.fromString(
      jsonEncode(match.body),
      match.status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }
}

class _FakeDashboardController extends DashboardController {
  @override
  FutureOr<DashboardEntity> build() async => const DashboardEntity(
        userName: 'Ajith',
        loanAmount: 0,
        accountBalance: 45000,
        accountNumber: '5010010038',
        kycStatus: 'verified',
        isMpinSet: true,
        recentActivity: [
          RecentActivityItemEntity(
            id: 'entry_closure_1',
            title: 'Full loan closure (all remaining EMIs) for loan LN-20261124-3727',
            date: '2026-12-01',
            amount: 26594.58,
            isCredit: false,
            category: 'emi',
          ),
          RecentActivityItemEntity(
            id: 'entry_transfer_1',
            title: 'Sent to Alen K Daniel (XXXXXX0038) via Stripe - Kochi Main Branch',
            date: '2026-12-01',
            amount: 1000,
            isCredit: false,
            receiptNumber: 'FLWTR-20261201-ABCD',
            category: 'transfer',
          ),
        ],
      );
}

class _EmptyNotificationsController extends NotificationsController {
  @override
  FutureOr<NotificationsPage> build() async => const NotificationsPage(
        items: [],
        unreadCount: 0,
        page: 1,
        hasMore: false,
      );
}

class _FakeLedgerReceiptService extends LedgerReceiptService {
  final List<RecentActivityItemEntity> downloadedItems = [];

  _FakeLedgerReceiptService(super.dio, {super.savePdfFn, super.openPdfFn});

  @override
  Future<Map<String, dynamic>?> fetchReceiptDetails(RecentActivityItemEntity item) async => null;

  @override
  Future<LedgerReceiptDownloadResult> downloadReceipt(
    RecentActivityItemEntity item, {
    String? accountNumber,
    String? userName,
    String? branch,
    Map<String, dynamic>? prefetchedDetails,
  }) async {
    downloadedItems.add(item);
    return super.downloadReceipt(
      item,
      accountNumber: accountNumber,
      userName: userName,
      branch: branch,
      prefetchedDetails: prefetchedDetails,
    );
  }
}

void main() {
  group('RecentActivityItemEntity & LedgerReceiptService', () {
    test('RecentActivityItemEntity.fromJson reads meta.receiptNumber and ledger refs', () {
      final item = RecentActivityItemEntity.fromJson({
        '_id': '674abc',
        'type': 'emi',
        'amount': 2417.69,
        'description': 'EMI installment #1 for loan LN-20261124-3727',
        'date': '2026-12-01T10:00:00Z',
        'refType': 'LoanApplication',
        'refId': 'loan_1',
        'meta': {
          'category': 'emi',
          'receiptNumber': 'FLWEMI-20261201-01',
          'balanceAfter': 18500.5,
        },
      });

      expect(item.id, '674abc');
      expect(item.receiptNumber, 'FLWEMI-20261201-01');
      expect(item.category, 'emi');
      expect(item.refType, 'LoanApplication');
      expect(item.balanceAfter, 18500.5);
    });

    test('downloads server PDF for transfer and saves individual file', () async {
      final samplePdf = utf8.encode('%PDF-1.4\n1 0 obj\n<<>>\nendobj\n%%EOF');
      final adapter = _RoutingPdfAdapter({
        '/transfers/receipt/FLWTR-20261201-ABCD/pdf': (
          status: 200,
          body: samplePdf,
          isPdf: true,
        ),
      });
      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:5000/api'))
        ..httpClientAdapter = adapter;

      String? savedName;
      List<int>? savedBytes;
      String? openedPath;

      final service = LedgerReceiptService(
        dio,
        savePdfFn: (bytes, name) async {
          savedBytes = bytes;
          savedName = name;
          return '/tmp/$name';
        },
        openPdfFn: (path) async {
          openedPath = path;
        },
      );

      final result = await service.downloadReceipt(
        const RecentActivityItemEntity(
          id: 't1',
          title: 'Sent to Alen K Daniel',
          date: '2026-12-01',
          amount: 1000,
          isCredit: false,
          receiptNumber: 'FLWTR-20261201-ABCD',
          category: 'transfer',
        ),
      );

      expect(adapter.requestedPaths, ['/transfers/receipt/FLWTR-20261201-ABCD/pdf']);
      expect(savedName, 'flowly_receipt_flwtr_20261201_abcd.pdf');
      expect(savedBytes, samplePdf);
      expect(openedPath, '/tmp/flowly_receipt_flwtr_20261201_abcd.pdf');
      expect(result.fromServerPdf, isTrue);
      expect(result.opened, isTrue);
    });

    test('builds valid PDF from live backend details when server lacks /pdf route', () async {
      final adapter = _RoutingPdfAdapter({
        '/wallet/transactions/FLWTXN-20261130-1122': (
          status: 200,
          body: {
            'receipt': {
              'receiptNumber': 'FLWTXN-20261130-1122',
              'amount': 500,
              'description': 'Add money to savings account via card',
              'status': 'success',
              'category': 'account_topup',
              'balanceAfter': 30500,
            }
          },
          isPdf: false,
        ),
      });
      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:5000/api'))
        ..httpClientAdapter = adapter;

      List<int>? savedBytes;
      String? savedName;

      final service = LedgerReceiptService(
        dio,
        savePdfFn: (bytes, name) async {
          savedBytes = bytes;
          savedName = name;
          return '/tmp/$name';
        },
        openPdfFn: (_) async {},
      );

      final result = await service.downloadReceipt(
        const RecentActivityItemEntity(
          id: 'top1',
          title: 'Add money to savings account via card',
          date: '2026-11-30',
          amount: 500,
          isCredit: true,
          receiptNumber: 'FLWTXN-20261130-1122',
          category: 'account_topup',
        ),
      );

      expect(result.fromServerPdf, isFalse);
      expect(savedName, 'flowly_receipt_flwtxn_20261130_1122.pdf');
      final pdfText = latin1.decode(savedBytes!);
      expect(pdfText.startsWith('%PDF-1.4'), isTrue);
      expect(pdfText.contains('FLWTXN-20261130-1122'), isTrue);
      expect(pdfText.contains('Add money to savings account via card'), isTrue);
      expect(pdfText.contains('%%EOF'), isTrue);
    });

    testWidgets('HomeScreen View Receipt opens and downloads receipt per transaction individually', (tester) async {
      final samplePdf = utf8.encode('%PDF-1.4\n1 0 obj\n<<>>\nendobj\n%%EOF');
      final adapter = _RoutingPdfAdapter({
        '/transfers/receipt/FLWTR-20261201-ABCD/pdf': (
          status: 200,
          body: samplePdf,
          isPdf: true,
        ),
      });
      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:5000/api'))
        ..httpClientAdapter = adapter;

      final savedFiles = <String>[];
      final receiptService = _FakeLedgerReceiptService(
        dio,
        savePdfFn: (bytes, name) async {
          savedFiles.add(name);
          return '/tmp/$name';
        },
        openPdfFn: (_) async {},
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            dashboardProvider.overrideWith(_FakeDashboardController.new),
            ledgerReceiptServiceProvider.overrideWithValue(receiptService),
            notificationSocketProvider.overrideWith((ref) {}),
            notificationsProvider.overrideWith(_EmptyNotificationsController.new),
          ],
          child: const MaterialApp(home: HomeScreen()),
        ),
      );
      await tester.pumpAndSettle();

      // Transaction #1: Loan closure entry
      final viewReceiptButtons = find.text('View Receipt');
      expect(viewReceiptButtons, findsNWidgets(2));

      await tester.ensureVisible(viewReceiptButtons.at(0));
      await tester.tap(viewReceiptButtons.at(0));
      await tester.pumpAndSettle();

      expect(find.text('Transaction Details'), findsOneWidget);
      await tester.tap(find.text('Download Receipt PDF'));
      await tester.pumpAndSettle();

      // Transaction #2: Transfer entry
      await tester.ensureVisible(viewReceiptButtons.at(1));
      await tester.tap(viewReceiptButtons.at(1));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Download Receipt PDF'));
      await tester.pumpAndSettle();

      expect(receiptService.downloadedItems.length, 2);
      expect(receiptService.downloadedItems[0].id, 'entry_closure_1');
      expect(receiptService.downloadedItems[1].receiptNumber, 'FLWTR-20261201-ABCD');
      expect(savedFiles, [
        'flowly_receipt_entry_closure_1.pdf',
        'flowly_receipt_flwtr_20261201_abcd.pdf',
      ]);
    });
  });
}
