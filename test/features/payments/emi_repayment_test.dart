import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flowly_finance_app/features/home/domain/entities/dashboard_entity.dart';
import 'package:flowly_finance_app/features/loan/domain/entities/emi_installment_entity.dart';
import 'package:flowly_finance_app/features/loan/domain/entities/loan_application_entity.dart';
import 'package:flowly_finance_app/features/loan/domain/entities/repayment_record_entity.dart';
import 'package:flowly_finance_app/features/loan/presentation/providers/loan_management_providers.dart';
import 'package:flowly_finance_app/features/payments/domain/entities/card_payment_receipt.dart';
import 'package:flowly_finance_app/features/payments/domain/entities/due_overview.dart';
import 'package:flowly_finance_app/features/payments/domain/entities/foreclosure_quote.dart';
import 'package:flowly_finance_app/features/payments/domain/entities/payment_entity.dart';
import 'package:flowly_finance_app/features/payments/presentation/widgets/repayment_center.dart';

void main() {
  group('EMI Installment & Penalty Parsing', () {
    test('partially_paid is NOT treated as paid and subtracts paidAmount', () {
      final emi = EmiInstallmentEntity.fromJson({
        'installmentNo': 2,
        'dueDate': '2026-12-10T00:00:00.000Z',
        'emiAmount': 5000,
        'principalComponent': 4200,
        'interestComponent': 800,
        'lateFee': 575,
        'paidAmount': 2000,
        'paidDate': '2026-12-01T10:00:00.000Z',
        'daysOverdue': 6,
        'status': 'partially_paid',
      });

      expect(emi.isPaid, isFalse);
      expect(emi.isPartiallyPaid, isTrue);
      expect(emi.payable, 3575.0);
      expect(emi.baseLateFee, 500.0);
      expect(emi.delaySurcharge, 75.0);
    });

    test('overdue calculation computes 2% base late fee when higher than 500', () {
      final emi = EmiInstallmentEntity.fromJson({
        'installmentNo': 1,
        'dueDate': '2026-11-01T00:00:00.000Z',
        'emiAmount': 40000,
        'lateFee': 900,
        'status': 'overdue',
      });

      expect(emi.isPaid, isFalse);
      expect(emi.isOverdue(), isTrue);
      expect(emi.baseLateFee, 800.0);
      expect(emi.delaySurcharge, 100.0);
      expect(emi.payable, 40900.0);
    });
  });

  group('Repayment & Stripe Payment Parsing', () {
    test('RepaymentRecordEntity unpacks nested gateway fields', () {
      final record = RepaymentRecordEntity.fromJson({
        '_id': 'rep_1',
        'installmentNo': 1,
        'paidAmount': 4500,
        'principalComponent': 4000,
        'interestComponent': 500,
        'paidDate': '2026-11-20T09:00:00.000Z',
        'status': 'paid',
        'gateway': {
          'provider': 'stripe',
          'transactionId': 'pi_3ABC123',
          'paymentMethod': 'card',
          'receiptNumber': 'FLWRP-20261120-AA11BB',
          'status': 'succeeded',
        },
      });

      expect(record.isCardPayment, isTrue);
      expect(record.reference, 'FLWRP-20261120-AA11BB');
      expect(record.transactionId, 'pi_3ABC123');
      expect(record.methodLabel, 'Card (Stripe)');

      final payment = record.toPaymentEntity(
        loanId: 'loan_1',
        loanName: 'Personal Loan',
      );
      expect(payment.receiptNumber, 'FLWRP-20261120-AA11BB');
      expect(payment.stripeReference, 'pi_3ABC123');
    });

    test('PaymentEntity parses card brand/last4, receipt, and failure reason', () {
      final success = PaymentEntity.fromJson({
        '_id': 'pay_1',
        'loan': {
          '_id': 'loan_1',
          'applicationNumber': 'LN-20261101-1234',
        },
        'purpose': 'loan_repayment',
        'amount': 4500,
        'paymentStatus': 'success',
        'transactionReference': 'pi_3XYZ',
        'receiptNumber': 'FLWRP-20261101-XYZ',
        'paymentMethod': {
          'type': 'card',
          'brand': 'visa',
          'last4': '4242',
        },
        'completedAt': '2026-11-01T12:00:00.000Z',
      });

      expect(success.state, PaymentState.success);
      expect(success.methodLabel, 'VISA •••• 4242');
      expect(success.receiptNumber, 'FLWRP-20261101-XYZ');
      expect(success.stripeReference, 'pi_3XYZ');

      final failed = PaymentEntity.fromJson({
        '_id': 'pay_2',
        'loan': 'loan_1',
        'amount': 4500,
        'paymentStatus': 'failed',
        'transactionReference': 'pi_fail',
        'failureReason': 'Your card was declined.',
      });

      expect(failed.state, PaymentState.failed);
      expect(failed.failureReason, 'Your card was declined.');
    });
  });

  group('Loan NOC & Dashboard Summary Parsing', () {
    test('LoanApplicationEntity parses interestType and nocCertificate', () {
      final loan = LoanApplicationEntity.fromJson({
        '_id': 'loan_9',
        'applicationNumber': 'LN-20261101-9999',
        'productName': 'Business Loan',
        'status': 'closed',
        'interestType': 'flat',
        'requestedAmount': 100000,
        'emiAmount': 9500,
        'tenureMonths': 12,
        'nocCertificate': {
          'status': 'approved',
          'certificateNumber': 'NOC-20261130-1010',
          'customerName': 'Asha Nair',
          'approvedByName': 'Admin Officer',
          'adminRemarks': 'Verified and settled',
        },
      });

      expect(loan.isClosed, isTrue);
      expect(loan.isFlatInterest, isTrue);
      expect(loan.nocCertificate.isApproved, isTrue);
      expect(loan.nocCertificate.certificateNumber, 'NOC-20261130-1010');
    });

    test('ActiveLoanSummaryEntity reads nextEmiDate fallback from dashboard', () {
      final active = ActiveLoanSummaryEntity.fromJson({
        'id': 'loan_55',
        'productName': 'Personal Loan',
        'status': 'disbursed',
        'principal': 50000,
        'tenure': 12,
        'emiAmount': 4500,
        'outstandingAmount': 40500,
        'nextEmiAmount': 4500,
        'nextEmiDate': '2026-12-15T00:00:00.000Z',
      });

      expect(active.id, 'loan_55');
      expect(active.nextDueDate, '2026-12-15T00:00:00.000Z');
      expect(active.monthlyEMI, 4500);
    });
  });

  group('RepaymentCenter Widget Tests', () {
    testWidgets('displays pending EMI details, overdue breakdown, and closure card',
        (tester) async {
      final loan = LoanApplicationEntity.fromJson({
        '_id': 'loan_1',
        'applicationNumber': 'LN-2026-0001',
        'productName': 'Personal Loan',
        'status': 'disbursed',
        'interestType': 'diminishing',
        'requestedAmount': 50000,
        'emiAmount': 4500,
        'tenureMonths': 12,
      });

      final schedule = [
        EmiInstallmentEntity.fromJson({
          'installmentNo': 1,
          'dueDate': '2026-10-01T00:00:00.000Z',
          'emiAmount': 4500,
          'principalComponent': 4000,
          'interestComponent': 500,
          'status': 'paid',
          'paidDate': '2026-10-01T00:00:00.000Z',
        }),
        EmiInstallmentEntity.fromJson({
          'installmentNo': 2,
          'dueDate': '2025-01-01T00:00:00.000Z',
          'emiAmount': 4500,
          'principalComponent': 4050,
          'interestComponent': 450,
          'lateFee': 550,
          'daysOverdue': 5,
          'status': 'overdue',
        }),
        EmiInstallmentEntity.fromJson({
          'installmentNo': 3,
          'dueDate': '2099-02-01T00:00:00.000Z',
          'emiAmount': 4500,
          'principalComponent': 4100,
          'interestComponent': 400,
          'status': 'pending',
        }),
      ];

      final due = LoanDue(loan: loan, schedule: schedule);
      expect(ForeclosureQuote.of(due)?.pendingCount, 2);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            repaymentHistoryProvider('loan_1').overrideWith((ref) async => const []),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: RepaymentCenter(
                  due: due,
                  onPayNext: () {},
                  onCloseLoan: () {},
                  onOpenSchedule: () {},
                ),
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Installment #2'), findsOneWidget);
      expect(find.text('Overdue EMI'), findsOneWidget);
      expect(find.text('Base late fee'), findsOneWidget);
      expect(find.text('Delay surcharge'), findsOneWidget);
      expect(find.text('Close All Pending EMIs'), findsOneWidget);
      expect(find.text('1 of 3 paid'), findsOneWidget);
      expect(find.text('Repayment History (1)'), findsOneWidget);
    });

    testWidgets('displays NOC apply section when loan is closed', (tester) async {
      final closedLoan = LoanApplicationEntity.fromJson({
        '_id': 'loan_closed',
        'applicationNumber': 'LN-2026-0099',
        'productName': 'Vehicle Loan',
        'status': 'closed',
        'requestedAmount': 80000,
        'emiAmount': 7000,
        'tenureMonths': 12,
      });

      final schedule = [
        EmiInstallmentEntity.fromJson({
          'installmentNo': 1,
          'dueDate': '2026-01-01T00:00:00.000Z',
          'emiAmount': 7000,
          'status': 'paid',
          'paidDate': '2026-01-01T00:00:00.000Z',
        }),
      ];

      final due = LoanDue(loan: closedLoan, schedule: schedule);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            nocDetailsProvider('loan_closed')
                .overrideWith((ref) async => const NocCertificateEntity()),
            repaymentHistoryProvider('loan_closed')
                .overrideWith((ref) async => const []),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: RepaymentCenter(
                  due: due,
                  onPayNext: () {},
                  onCloseLoan: () {},
                ),
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Loan Fully Paid & Closed!'), findsOneWidget);
      expect(find.text('Apply for No Due Certificate (NOC)'), findsOneWidget);
    });
  });
}
