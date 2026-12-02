import 'package:flowly_finance_app/core/utils/json_utils.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/payment_entity.dart';
import '../../domain/repository/payments_repository.dart';
import '../datasource/payments_remote_datasource.dart';

class PaymentsRepositoryImpl implements PaymentsRepository {
  final PaymentsRemoteDataSource _remote;

  PaymentsRepositoryImpl(this._remote);

  @override
  Future<List<PaymentEntity>> fetchPaymentHistory({String? loanId}) async {
    final rawList = await _remote.fetchPaymentHistory(loanId: loanId);
    return rawList.map(PaymentEntity.fromJson).toList();
  }

  @override
  Future<List<PaymentEntity>> fetchAllTransactions() async {
    var successes = 0;
    Object? lastError;

    Future<List<T>> safeRun<T>(Future<List<T>> Function() fn) async {
      try {
        final result = await fn();
        successes++;
        return result;
      } catch (e) {
        lastError = e;
        return <T>[];
      }
    }

    final results = await Future.wait<dynamic>([
      safeRun(() => _remote.fetchPaymentHistory(purpose: null)),
      safeRun(() => _remote.fetchTransferHistory()),
      safeRun(() => _remote.fetchTopUpHistory()),
      safeRun(() => _remote.fetchLedgerTransactions()),
      safeRun(() => _remote.fetchMyLoans()),
    ]);

    if (successes == 0 && lastError != null) {
      throw lastError!;
    }

    final rawDigital = results[0] as List<Map<String, dynamic>>;
    final rawTransfers = results[1] as List<Map<String, dynamic>>;
    final rawTopUps = results[2] as List<Map<String, dynamic>>;
    final rawLedger = results[3] as List<Map<String, dynamic>>;
    final rawLoans = results[4] as List<Map<String, dynamic>>;

    // Fetch per-loan repayment history so auto-debit EMIs and manual payments appear too.
    final loanRepayments = <PaymentEntity>[];
    final activeOrClosedLoans = rawLoans.where((loan) {
      final status = toStr(loan['status']).toLowerCase();
      return status == 'disbursed' ||
          status == 'approved' ||
          status == 'active' ||
          status == 'closed';
    }).toList();

    if (activeOrClosedLoans.isNotEmpty) {
      final histories = await Future.wait(
        activeOrClosedLoans.map((loan) async {
          final id = toStr(pickFirst(loan, const ['_id', 'id']));
          if (id.isEmpty) return <PaymentEntity>[];
          final product = toStr(pickFirst(loan, const ['productName', 'loanType']), 'Loan');
          final appNo = toStr(loan['applicationNumber']);
          final label = appNo.isNotEmpty ? '$product ($appNo)' : product;
          try {
            final rows = await _remote.fetchLoanRepaymentHistory(id);
            return rows
                .map((r) => PaymentEntity.fromRepaymentHistoryJson(
                      r,
                      loanId: id,
                      loanName: label,
                    ))
                .toList();
          } catch (_) {
            return <PaymentEntity>[];
          }
        }),
      );
      for (final list in histories) {
        loanRepayments.addAll(list);
      }
    }

    final merged = <String, PaymentEntity>{};
    final knownReceipts = <String>{};
    final knownRefs = <String>{};

    void addUnique(PaymentEntity item, {String? keyOverride}) {
      final receipt = item.reference.trim();
      final stripe = item.stripeReference.trim();

      if (receipt.isNotEmpty && knownReceipts.contains(receipt)) {
        // Enrich existing title if the ledger entry carries a clearer description.
        if (item.title.isNotEmpty && merged.containsKey(receipt)) {
          final existing = merged[receipt]!;
          if (existing.title.isEmpty || existing.title == 'Money Transfer' || existing.title == 'Add Money via Card') {
            merged[receipt] = existing.copyWith(title: item.title);
          }
        }
        return;
      }
      if (stripe.isNotEmpty && knownRefs.contains(stripe)) return;

      final key = keyOverride ??
          (receipt.isNotEmpty
              ? receipt
              : (stripe.isNotEmpty
                  ? stripe
                  : (item.id.isNotEmpty
                      ? item.id
                      : '${item.category.name}_${item.amount}_${item.displayDate.millisecondsSinceEpoch}')));

      if (merged.containsKey(key)) return;
      merged[key] = item;
      if (receipt.isNotEmpty) knownReceipts.add(receipt);
      if (stripe.isNotEmpty) knownRefs.add(stripe);
    }

    // 1. Transfers (credit/debit with fullReceiptNumber)
    for (final t in rawTransfers) {
      final entity = PaymentEntity.fromTransferJson(t);
      addUnique(entity);
    }

    // 2. Digital payments (EMI card payments, top-ups, transfers)
    for (final p in rawDigital) {
      addUnique(PaymentEntity.fromJson(p));
    }

    // 3. Loan repayment installments (includes auto-debit & manual collections)
    for (final r in loanRepayments) {
      final fallbackKey = 'emi_${r.loanId}_${r.installmentNo}';
      addUnique(r, keyOverride: r.reference.isNotEmpty ? null : fallbackKey);
    }

    // 4. Wallet top-ups (pending, succeeded, failed)
    for (final w in rawTopUps) {
      addUnique(PaymentEntity.fromTopUpJson(w));
    }

    // 5. Account ledger transactions (withdrawals, cash deposits, foreclosure, FD, etc.)
    for (final l in rawLedger) {
      final entity = PaymentEntity.fromLedgerJson(l);
      addUnique(
        entity,
        keyOverride: entity.reference.isNotEmpty
            ? null
            : 'ledger_${entity.id.isNotEmpty ? entity.id : entity.displayDate.millisecondsSinceEpoch}',
      );
    }

    final list = merged.values.toList()
      ..sort((a, b) => b.displayDate.compareTo(a.displayDate));
    return list;
  }
}

final paymentsRepositoryProvider = Provider<PaymentsRepository>((ref) {
  final remote = ref.watch(paymentsRemoteDataSourceProvider);
  return PaymentsRepositoryImpl(remote);
});
