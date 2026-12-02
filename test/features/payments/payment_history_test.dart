import 'package:flowly_finance_app/features/loan/domain/entities/loan_application_entity.dart';
import 'package:flowly_finance_app/features/loan/presentation/controllers/loan_applications_controller.dart';
import 'package:flowly_finance_app/features/loan/presentation/providers/loan_management_providers.dart';
import 'package:flowly_finance_app/features/payments/data/datasource/payments_remote_datasource.dart';
import 'package:flowly_finance_app/features/payments/data/repository/payments_repository_impl.dart';
import 'package:flowly_finance_app/features/payments/domain/entities/payment_entity.dart';
import 'package:flowly_finance_app/features/payments/presentation/controllers/payments_controller.dart';
import 'package:flowly_finance_app/features/payments/presentation/providers/payments_provider.dart';
import 'package:flowly_finance_app/features/payments/presentation/screens/payments_screen.dart';
import 'package:flowly_finance_app/features/payments/presentation/widgets/payment_receipt_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakePaymentsRemoteDataSource implements PaymentsRemoteDataSource {
  final List<Map<String, dynamic>> digitalPayments;
  final List<Map<String, dynamic>> transfers;
  final List<Map<String, dynamic>> topUps;
  final List<Map<String, dynamic>> ledger;
  final List<Map<String, dynamic>> loans;
  final Map<String, List<Map<String, dynamic>>> loanRepayments;
  final bool failTransfers;

  _FakePaymentsRemoteDataSource({
    this.digitalPayments = const [],
    this.transfers = const [],
    this.topUps = const [],
    this.ledger = const [],
    this.loans = const [],
    this.loanRepayments = const {},
    this.failTransfers = false,
  });

  @override
  Future<List<Map<String, dynamic>>> fetchPaymentHistory({
    String? loanId,
    String? purpose = 'loan_repayment',
  }) async {
    return digitalPayments;
  }

  @override
  Future<List<Map<String, dynamic>>> fetchTransferHistory({
    int page = 1,
    int limit = 50,
  }) async {
    if (failTransfers) throw Exception('transfer endpoint down');
    return transfers;
  }

  @override
  Future<List<Map<String, dynamic>>> fetchTopUpHistory({
    int page = 1,
    int limit = 50,
  }) async =>
      topUps;

  @override
  Future<List<Map<String, dynamic>>> fetchLedgerTransactions({
    int page = 1,
    int limit = 50,
  }) async =>
      ledger;

  @override
  Future<List<Map<String, dynamic>>> fetchMyLoans() async => loans;

  @override
  Future<List<Map<String, dynamic>>> fetchLoanRepaymentHistory(
    String loanId,
  ) async {
    return loanRepayments[loanId] ?? const [];
  }
}

void main() {
  group('PaymentEntity multi-transaction parsing', () {
    test('fromJson maps account_topup, c2c_transfer, and loan_repayment', () {
      final topup = PaymentEntity.fromJson({
        '_id': 'p_topup',
        'purpose': 'account_topup',
        'amount': 500,
        'status': 'succeeded',
        'receiptNumber': 'FLWTXN-20261201-01',
        'paymentMethod': {'type': 'card', 'brand': 'mastercard', 'last4': '1111'},
        'completedAt': '2026-12-01T10:00:00.000Z',
      });
      expect(topup.category, PaymentCategory.topUp);
      expect(topup.effectiveIsCredit, isTrue);
      expect(topup.displayTitle, 'Add Money');
      expect(topup.statusLabel, 'Completed');

      final transfer = PaymentEntity.fromJson({
        '_id': 'p_tr',
        'purpose': 'c2c_transfer',
        'amount': 1000,
        'status': 'completed',
        'receiptNumber': 'FLWTR-20261201-02',
        'completedAt': '2026-12-01T11:00:00.000Z',
      });
      expect(transfer.category, PaymentCategory.transfer);
      expect(transfer.effectiveIsCredit, isFalse);
      expect(transfer.displayTitle, 'Money Transfer');

      final emi = PaymentEntity.fromJson({
        '_id': 'p_emi',
        'purpose': 'loan_repayment',
        'installmentNo': 2,
        'amount': 2417.69,
        'status': 'success',
        'receiptNumber': 'FLWRP-20261201-03',
        'completedAt': '2026-12-01T12:00:00.000Z',
      });
      expect(emi.category, PaymentCategory.emi);
      expect(emi.effectiveIsCredit, isFalse);
      expect(emi.displayTitle, 'EMI #2');
      expect(emi.statusLabel, 'Paid');
    });

    test('fromTransferJson parses debit & credit transfers', () {
      final debit = PaymentEntity.fromTransferJson({
        'transactionId': 'tr_1',
        'type': 'debit',
        'amount': 1000,
        'status': 'completed',
        'fullReceiptNumber': 'FLWTR-20261201-99',
        'receiptNumber': 'pi_tr_99',
        'remarks': 'Sent to Alen K Daniel',
        'accountNumber': 'XXXXXX0038',
        'branch': 'Kochi Main Branch',
        'updatedBalance': 4500,
        'timestamp': '2026-12-01T09:30:00.000Z',
      });

      expect(debit.category, PaymentCategory.transfer);
      expect(debit.effectiveIsCredit, isFalse);
      expect(debit.displayTitle, 'Sent to Alen K Daniel');
      expect(debit.branch, 'Kochi Main Branch');
      expect(debit.accountNumber, 'XXXXXX0038');
      expect(debit.balanceAfter, 4500);
      expect(debit.reference, 'FLWTR-20261201-99');

      final credit = PaymentEntity.fromTransferJson({
        'transactionId': 'tr_2',
        'type': 'credit',
        'amount': 2500,
        'status': 'completed',
        'timestamp': '2026-12-01T09:40:00.000Z',
      });
      expect(credit.effectiveIsCredit, isTrue);
      expect(credit.displayTitle, 'Money Received');
    });

    test('fromTopUpJson parses pending & completed wallet top-ups', () {
      final pendingTopUp = PaymentEntity.fromTopUpJson({
        'paymentIntentId': 'pi_top_1',
        'amount': 500,
        'status': 'pending',
        'receiptNumber': 'FLWTXN-20261130-11',
        'description': 'Add money to savings account via card',
        'account': {
          'accountNumber': 'FLW001234',
          'accountType': 'savings',
          'branch': 'Mumbai Branch',
        },
        'paymentMethod': {'type': 'card', 'brand': 'visa', 'last4': '4242'},
        'initiatedAt': '2026-11-30T10:00:00.000Z',
      });

      expect(pendingTopUp.category, PaymentCategory.topUp);
      expect(pendingTopUp.state, PaymentState.pending);
      expect(pendingTopUp.effectiveIsCredit, isTrue);
      expect(pendingTopUp.methodLabel, 'VISA •••• 4242');
      expect(pendingTopUp.branch, 'Mumbai Branch');
    });

    test('fromLedgerJson classifies withdrawal, deposit, loan closure, top-up', () {
      final withdrawal = PaymentEntity.fromLedgerJson({
        '_id': 'led_wd',
        'type': 'withdrawal',
        'amount': 2000,
        'description': 'Cash withdrawal at ATM',
        'receiptNumber': 'FLWWD-20261201-01',
        'date': '2026-12-01T08:00:00.000Z',
      });
      expect(withdrawal.category, PaymentCategory.withdrawal);
      expect(withdrawal.effectiveIsCredit, isFalse);

      final deposit = PaymentEntity.fromLedgerJson({
        '_id': 'led_dep',
        'type': 'deposit',
        'amount': 3000,
        'description': 'Cash deposit by teller',
        'date': '2026-12-01T07:00:00.000Z',
      });
      expect(deposit.category, PaymentCategory.deposit);
      expect(deposit.effectiveIsCredit, isTrue);

      final closure = PaymentEntity.fromLedgerJson({
        '_id': 'led_cls',
        'type': 'debit',
        'amount': 26594.58,
        'description': 'Full loan closure for LN-20261124-3727',
        'receiptNumber': 'FLWCLS-20261201-01',
        'date': '2026-12-01T14:00:00.000Z',
      });
      expect(closure.category, PaymentCategory.emi);
      expect(closure.effectiveIsCredit, isFalse);
    });

    test('fromRepaymentHistoryJson parses EMI repayment history record', () {
      final rep = PaymentEntity.fromRepaymentHistoryJson(
        {
          'installmentNo': 1,
          'amountPaid': 2417.69,
          'status': 'paid',
          'paymentMethod': 'auto_debit',
          'receiptNumber': 'FLWEMI-20261201-01',
          'paidDate': '2026-12-01T06:00:00.000Z',
          'dueDate': '2026-12-01T00:00:00.000Z',
        },
        loanId: 'loan_1',
        loanName: 'Micro Loan (LN-20261124-3727)',
      );
      expect(rep.category, PaymentCategory.emi);
      expect(rep.state, PaymentState.success);
      expect(rep.installmentNo, 1);
      expect(rep.loanName, 'Micro Loan (LN-20261124-3727)');
    });
  });

  group('PaymentsRepositoryImpl.fetchAllTransactions', () {
    test('aggregates all sources, deduplicates by receipt, sorts newest first',
        () async {
      final repo = PaymentsRepositoryImpl(
        _FakePaymentsRemoteDataSource(
          transfers: [
            {
              'transactionId': 'tr_1',
              'type': 'debit',
              'amount': 1000,
              'status': 'completed',
              'fullReceiptNumber': 'FLWTR-SHARED-1',
              'receiptNumber': 'pi_shared_1',
              'timestamp': '2026-12-01T10:00:00.000Z',
            },
          ],
          digitalPayments: [
            // Duplicate via matching receipt & stripe reference: should dedup
            {
              '_id': 'dig_tr',
              'purpose': 'c2c_transfer',
              'amount': 1000,
              'status': 'succeeded',
              'receiptNumber': 'FLWTR-SHARED-1',
              'transactionReference': 'pi_shared_1',
              'completedAt': '2026-12-01T10:00:00.000Z',
            },
          ],
          topUps: [
            {
              'paymentIntentId': 'pi_top_1',
              'amount': 500,
              'status': 'succeeded',
              'receiptNumber': 'FLWTXN-TOP-1',
              'description': 'Add money via card',
              'completedAt': '2026-11-30T15:00:00.000Z',
            },
          ],
          loans: [
            {
              '_id': 'loan_1',
              'productName': 'Personal Loan',
              'applicationNumber': 'LN-001',
              'status': 'closed',
            },
          ],
          loanRepayments: {
            'loan_1': [
              {
                'installmentNo': 1,
                'amountPaid': 2417.69,
                'status': 'paid',
                'receiptNumber': 'FLWEMI-01',
                'paidDate': '2026-12-01T12:00:00.000Z',
              },
            ],
          },
          ledger: [
            {
              '_id': 'led_tr_enrich',
              'type': 'debit',
              'amount': 1000,
              'receiptNumber': 'FLWTR-SHARED-1',
              'description': 'Sent to Alen K Daniel via Stripe',
              'date': '2026-12-01T10:00:00.000Z',
            },
            {
              '_id': 'led_wd_1',
              'type': 'withdrawal',
              'amount': 750,
              'description': 'Cash withdrawal - Main Branch',
              'receiptNumber': 'FLWWD-01',
              'date': '2026-12-01T14:00:00.000Z',
            },
          ],
        ),
      );

      final all = await repo.fetchAllTransactions();
      expect(all.length, 4);
      // Sorted newest first: withdrawal (14:00), EMI (12:00), transfer (10:00), topUp (Nov 30)
      expect(all[0].category, PaymentCategory.withdrawal);
      expect(all[1].category, PaymentCategory.emi);
      expect(all[2].category, PaymentCategory.transfer);
      // Transfer title enriched from ledger entry sharing FLWTR-SHARED-1
      expect(all[2].displayTitle, 'Sent to Alen K Daniel via Stripe');
      expect(all[3].category, PaymentCategory.topUp);
    });

    test('continues returning other transactions when one endpoint throws',
        () async {
      final repo = PaymentsRepositoryImpl(
        _FakePaymentsRemoteDataSource(
          failTransfers: true,
          ledger: [
            {
              '_id': 'led_dep',
              'type': 'deposit',
              'amount': 1500,
              'description': 'Cash deposit',
              'date': '2026-12-01T09:00:00.000Z',
            },
          ],
        ),
      );

      final all = await repo.fetchAllTransactions();
      expect(all, hasLength(1));
      expect(all.first.category, PaymentCategory.deposit);
    });
  });

  group('PaymentsScreen Payment History Tab', () {
    testWidgets(
      'displays all transaction categories, filters by type, and opens receipt sheet',
      (tester) async {
        final now = DateTime.now();
        final transactions = [
          PaymentEntity(
            id: 't_emi',
            loanId: 'loan_1',
            loanName: 'Micro Loan (LN-2026-1)',
            installmentNo: 1,
            amount: 2417.69,
            status: 'paid',
            dueDate: now,
            paidDate: now,
            createdAt: now,
            method: 'auto_debit',
            reference: 'FLWEMI-1',
            category: PaymentCategory.emi,
            isCredit: false,
          ),
          PaymentEntity(
            id: 't_tr',
            loanId: '',
            amount: 1000,
            status: 'completed',
            dueDate: now.subtract(const Duration(hours: 1)),
            paidDate: now.subtract(const Duration(hours: 1)),
            createdAt: now.subtract(const Duration(hours: 1)),
            method: 'card',
            reference: 'FLWTR-1',
            category: PaymentCategory.transfer,
            title: 'Sent to Alen K Daniel',
            subtitle: 'A/C XXXXXX0038 • Kochi Main Branch',
            accountNumber: 'XXXXXX0038',
            branch: 'Kochi Main Branch',
            balanceAfter: 12000,
            isCredit: false,
          ),
          PaymentEntity(
            id: 't_top',
            loanId: '',
            amount: 500,
            status: 'succeeded',
            dueDate: now.subtract(const Duration(days: 1)),
            paidDate: now.subtract(const Duration(days: 1)),
            createdAt: now.subtract(const Duration(days: 1)),
            method: 'card',
            cardBrand: 'visa',
            cardLast4: '4242',
            reference: 'FLWTXN-1',
            category: PaymentCategory.topUp,
            title: 'Add money to savings account via card',
            balanceAfter: 13000,
            isCredit: true,
          ),
          PaymentEntity(
            id: 't_wd',
            loanId: '',
            amount: 2000,
            status: 'completed',
            dueDate: now.subtract(const Duration(days: 2)),
            paidDate: now.subtract(const Duration(days: 2)),
            createdAt: now.subtract(const Duration(days: 2)),
            method: 'cash',
            reference: 'FLWWD-1',
            category: PaymentCategory.withdrawal,
            title: 'ATM Cash Withdrawal',
            isCredit: false,
          ),
          PaymentEntity(
            id: 't_dep',
            loanId: '',
            amount: 3500,
            status: 'completed',
            dueDate: now.subtract(const Duration(days: 2)),
            paidDate: now.subtract(const Duration(days: 2)),
            createdAt: now.subtract(const Duration(days: 2)),
            method: 'cash',
            reference: 'FLWDEP-1',
            category: PaymentCategory.deposit,
            title: 'Cash Deposit',
            isCredit: true,
          ),
        ];

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              paymentsProvider.overrideWith(
                () => _StubPaymentsController(transactions),
              ),
              loanApplicationsProvider.overrideWith(
                () => _StubLoansController(),
              ),
            ],
            child: const MaterialApp(
              home: PaymentsScreen(initialTab: 1),
            ),
          ),
        );

        await tester.pumpAndSettle();

        expect(find.text('All Types (5)'), findsOneWidget);
        expect(find.text('EMI & Loans (1)'), findsOneWidget);
        expect(find.text('Transfers (1)'), findsOneWidget);
        expect(find.text('Add Money (1)'), findsOneWidget);
        expect(find.text('Withdrawals (1)'), findsOneWidget);
        expect(find.text('Deposits & Other (1)'), findsOneWidget);

        expect(find.text('Today'), findsOneWidget);
        expect(find.text('EMI #1'), findsOneWidget);
        expect(find.text('Sent to Alen K Daniel'), findsOneWidget);

        await tester.scrollUntilVisible(
          find.text('ATM Cash Withdrawal'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Yesterday'), findsOneWidget);
        expect(find.text('Add money to savings account via card'), findsOneWidget);
        expect(find.text('ATM Cash Withdrawal'), findsOneWidget);

        await tester.scrollUntilVisible(
          find.text('Cash Deposit'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Cash Deposit'), findsOneWidget);

        // Scroll back to top and filter to Transfers
        await tester.scrollUntilVisible(
          find.text('Transfers (1)'),
          -200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.text('Transfers (1)'));
        await tester.pumpAndSettle();

        expect(find.text('Sent to Alen K Daniel'), findsOneWidget);
        expect(find.text('EMI #1'), findsNothing);
        expect(find.text('Cash Deposit'), findsNothing);

        // Open receipt sheet for the transfer and verify non-EMI fields render
        await tester.tap(find.text('Sent to Alen K Daniel'));
        await tester.pumpAndSettle();

        expect(find.text('Official Payment Receipt'), findsOneWidget);
        expect(find.text('Kochi Main Branch'), findsOneWidget);
        expect(find.text('XXXXXX0038'), findsOneWidget);

        final receiptText = buildReceiptText(transactions[1], '');
        expect(receiptText, contains('Title: Sent to Alen K Daniel'));
        expect(receiptText, contains('Type: Transfers'));
        expect(receiptText, contains('Branch: Kochi Main Branch'));
      },
    );
  });
}

class _StubPaymentsController extends PaymentsController {
  final List<PaymentEntity> items;
  _StubPaymentsController(this.items);

  @override
  Future<List<PaymentEntity>> build() async => items;
}

class _StubLoansController extends LoanApplicationsController {
  @override
  Future<List<LoanApplicationEntity>> build() async => const [];
}
