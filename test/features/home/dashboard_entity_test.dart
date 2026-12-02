import 'package:flutter_test/flutter_test.dart';
import 'package:flowly_finance_app/features/home/domain/entities/dashboard_entity.dart';

void main() {
  group('DashboardEntity Parsing Tests', () {
    test('DashboardEntity correctly parses backend /customer/dashboard JSON response', () {
      final json = {
        'user': {
          'name': 'Rahul Sharma',
          'email': 'rahul@example.com',
          'kycStatus': 'verified',
          'role': 'customer',
          'isMpinSet': true,
        },
        'totalBalance': 25000.50,
        'accountSummary': {
          'totalBalance': 25000.50,
          'accountCount': 1,
          'accounts': [
            {
              'id': 'acc_001',
              'accountNumber': '5010010001',
              'balance': 25000.50,
              'status': 'active',
              'type': 'savings',
              'branch': 'Kochi Main Branch',
              'ifscCode': 'FLOW0001001',
            }
          ],
        },
        'activeLoan': {
          'productName': 'Instant Micro-Loan',
          'status': 'approved',
          'principal': 50000,
          'tenureMonths': 12,
          'monthlyEMI': 4500,
          'outstandingAmount': 36000,
          'nextEmiAmount': 4500,
          'nextDueDate': '2026-12-05T00:00:00.000Z',
        },
        'fds': {
          'totalFdPrincipal': 100000.0,
          'activeCount': 2,
        },
        'recentTransactions': [
          {
            '_id': 'tx_1',
            'title': 'Salary Credit',
            'amount': 25000,
            'isCredit': true,
            'type': 'credit',
            'createdAt': '2026-11-01T10:00:00.000Z',
          }
        ],
      };

      final dashboard = DashboardEntity.fromJson(json);

      expect(dashboard.userName, 'Rahul Sharma');
      expect(dashboard.accountBalance, 25000.50);
      expect(dashboard.accountNumber, '5010010001');
      expect(dashboard.ifscCode, 'FLOW0001001');
      expect(dashboard.branch, 'Kochi Main Branch');
      expect(dashboard.kycStatus, 'verified');
      expect(dashboard.isMpinSet, true);
      expect(dashboard.activeFdTotal, 100000.0);
      expect(dashboard.activeFdCount, 2);
      expect(dashboard.activeLoan?.productName, 'Instant Micro-Loan');
      expect(dashboard.activeLoan?.monthlyEMI, 4500.0);
      expect(dashboard.recentActivity.length, 1);
      expect(dashboard.recentActivity.first.title, 'Salary Credit');
      expect(dashboard.recentActivity.first.isCredit, true);
    });

    test('DashboardEntity handles pending KYC and empty account fallback gracefully', () {
      final json = {
        'user': {
          'name': 'New Customer',
          'email': 'new@example.com',
          'kycStatus': 'pending',
          'isMpinSet': false,
        },
        'totalBalance': 0,
        'accountSummary': {
          'totalBalance': 0,
          'accountCount': 0,
          'accounts': [],
        },
        'activeLoan': null,
        'fds': {
          'totalFdPrincipal': 0,
          'activeCount': 0,
        },
        'recentTransactions': [],
      };

      final dashboard = DashboardEntity.fromJson(json);

      expect(dashboard.userName, 'New Customer');
      expect(dashboard.accountBalance, 0.0);
      expect(dashboard.accountNumber, 'Pending KYC');
      expect(dashboard.kycStatus, 'pending');
      expect(dashboard.isMpinSet, false);
      expect(dashboard.activeLoan, isNull);
      expect(dashboard.recentActivity, isEmpty);
    });
  });
}
