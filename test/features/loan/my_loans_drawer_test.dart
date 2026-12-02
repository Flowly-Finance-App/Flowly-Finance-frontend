import 'dart:async';
import 'package:flowly_finance_app/features/auth/domain/entities/user_entity.dart';
import 'package:flowly_finance_app/features/auth/presentation/controllers/login_controller.dart';
import 'package:flowly_finance_app/features/loan/domain/entities/loan_application_entity.dart';
import 'package:flowly_finance_app/features/loan/domain/entities/loan_summary_entity.dart';
import 'package:flowly_finance_app/features/loan/presentation/controllers/loan_applications_controller.dart';
import 'package:flowly_finance_app/features/loan/presentation/controllers/loan_summary_controller.dart';
import 'package:flowly_finance_app/features/loan/presentation/providers/loan_management_providers.dart';
import 'package:flowly_finance_app/features/loan/presentation/providers/loan_summary_provider.dart';
import 'package:flowly_finance_app/features/loan/presentation/screens/loan_calculator_screen.dart';
import 'package:flowly_finance_app/features/loan/presentation/screens/my_loans_screen.dart';
import 'package:flowly_finance_app/features/loan/presentation/widgets/loans_drawer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeLoanApplicationsController extends LoanApplicationsController {
  @override
  FutureOr<List<LoanApplicationEntity>> build() async => const [];
}

class _FakeLoanSummaryController extends LoanSummaryController {
  @override
  FutureOr<LoanSummaryEntity> build() async => const LoanSummaryEntity(
        loanId: '',
        loanAmount: 0,
        outstandingAmount: 0,
        emiAmount: 0,
        interestRate: 0,
        tenureMonths: 0,
        nextEmiDate: '',
      );
}

class _FakeCurrentUserNotifier extends CurrentUserNotifier {
  @override
  UserEntity? build() => const UserEntity(
        id: 'usr_1',
        name: 'Asha Verma',
        email: 'asha@flowly.test',
        phone: '9876543210',
        role: 'customer',
        kycStatus: 'verified',
        isMpinSet: true,
        isEmailVerified: true,
      );
}

Widget _buildTestApp() {
  return ProviderScope(
    overrides: [
      loanApplicationsProvider.overrideWith(_FakeLoanApplicationsController.new),
      loanSummaryProvider.overrideWith(_FakeLoanSummaryController.new),
      currentUserProvider.overrideWith(_FakeCurrentUserNotifier.new),
    ],
    child: const MaterialApp(
      home: MyLoansScreen(),
    ),
  );
}

void main() {
  group('MyLoansScreen hamburger drawer', () {
    testWidgets('opens drawer on menu tap and closes via close button', (tester) async {
      await tester.pumpWidget(_buildTestApp());
      await tester.pumpAndSettle();

      expect(find.byType(LoansDrawer), findsNothing);

      await tester.tap(find.byIcon(Icons.menu));
      await tester.pumpAndSettle();

      expect(find.byType(LoansDrawer), findsOneWidget);
      expect(find.text('Asha Verma'), findsOneWidget);
      expect(find.text('EMI Calculator'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(LoansDrawer),
          matching: find.text('Loan Summary'),
        ),
        findsOneWidget,
      );

      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();

      expect(find.byType(LoansDrawer), findsNothing);
    });

    testWidgets('drawer switches loan tabs and navigates to EMI Calculator', (tester) async {
      await tester.pumpWidget(_buildTestApp());
      await tester.pumpAndSettle();

      // Open drawer and switch to Closed Loans section
      await tester.tap(find.byIcon(Icons.menu));
      await tester.pumpAndSettle();

      await tester.tap(find.descendant(
        of: find.byType(LoansDrawer),
        matching: find.text('Closed Loans'),
      ));
      await tester.pumpAndSettle();

      expect(find.byType(LoansDrawer), findsNothing);
      expect(find.text('No closed loans yet'), findsOneWidget);

      // Re-open drawer and navigate to EMI Calculator
      await tester.tap(find.byIcon(Icons.menu));
      await tester.pumpAndSettle();

      await tester.tap(find.descendant(
        of: find.byType(LoansDrawer),
        matching: find.text('EMI Calculator'),
      ));
      await tester.pumpAndSettle();

      expect(find.byType(LoanCalculatorScreen), findsOneWidget);
      expect(find.text('Loan Calculator'), findsOneWidget);
    });
  });
}
