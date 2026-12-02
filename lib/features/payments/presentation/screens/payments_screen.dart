
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/utils/json_utils.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/error_success_widget.dart';
import '../../../../core/widgets/loading_indicator.dart';
import '../../../home/presentation/providers/dashboard_provider.dart';
import '../../../loan/domain/entities/loan_application_entity.dart';
import '../../../loan/presentation/providers/loan_actions_provider.dart';
import '../../../loan/presentation/providers/loan_management_providers.dart';
import '../../../loan/presentation/screens/emi_schedule_screen.dart';
import '../../domain/entities/due_overview.dart';
import '../../domain/entities/foreclosure_quote.dart';
import '../../domain/entities/payment_entity.dart';
import '../providers/account_transactions_provider.dart';
import '../providers/due_overview_provider.dart';
import '../providers/payments_provider.dart';
import '../providers/savings_fd_provider.dart';
import '../widgets/emi_due_card.dart';
import '../widgets/fixed_deposits_tab.dart';
import '../widgets/loan_selector_strip.dart';
import '../widgets/payment_method_sheet.dart';
import '../widgets/payment_receipt_sheet.dart';
import '../widgets/payment_tile.dart';
import '../widgets/payments_summary_card.dart';
import '../widgets/repayment_center.dart';
import '../widgets/savings_tab.dart';
import '../widgets/stripe_receipts_card.dart';

enum _HistoryFilter { all, paid, pending, failed }

/// The Payments tab.
class PaymentsScreen extends ConsumerStatefulWidget {
  final int initialTab;
  final String? initialLoanId;

  const PaymentsScreen({
    super.key,
    this.initialTab = 0,
    this.initialLoanId,
  });

  @override
  ConsumerState<PaymentsScreen> createState() => _PaymentsScreenState();
}

class _PaymentsScreenState extends ConsumerState<PaymentsScreen> {
  late int _tab = widget.initialTab;
  _HistoryFilter _filter = _HistoryFilter.all;
  PaymentCategory? _categoryFilter;
  late String? _selectedLoanId = widget.initialLoanId;

  Future<void> _refresh() async {
    ref.invalidate(dashboardProvider);
    ref.invalidate(emiScheduleDetailsProvider);
    ref.invalidate(emiScheduleProvider);
    ref.invalidate(repaymentHistoryProvider);
    ref.invalidate(digitalLoanPaymentsProvider);
    ref.invalidate(nocDetailsProvider);
    ref.invalidate(dueOverviewProvider);
    ref.invalidate(walletAccountsProvider);
    ref.invalidate(topUpsProvider);
    ref.invalidate(accountTransactionsProvider);
    ref.invalidate(myDepositsProvider);

    await Future.wait([
      ref.read(loanApplicationsProvider.notifier).refresh(),
      ref.read(paymentsProvider.notifier).refresh(),
    ]);
  }

  // ---------- Payment actions ----------

  void _payNextEmi(LoanDue due) {
    final emi = due.nextEmi;
    if (emi == null) return;

    showPaymentMethodSheet(
      context,
      title: 'Pay EMI #${emi.installmentNo}',
      detail: '${due.loan.productName} (${due.loan.applicationNumber}) • '
          'due ${formatDate(emi.dueDate)}',
      amount: emi.payable,
      onPay: (r) => r.read(loanActionsProvider.notifier).payInstallment(
            loanId: due.loan.id,
            installmentNo: emi.installmentNo,
          ),
      onPayByCard: (r) =>
          r.read(loanActionsProvider.notifier).payInstallmentByCard(
            loanId: due.loan.id,
            installmentNo: emi.installmentNo,
          ),
      onSuccessResult: (res) => _showPaymentSuccessDialog(res, emi.payable),
    );
  }

  /// Pay all pending EMIs.
  void _payAll(LoanDue due) {
    showPaymentMethodSheet(
      context,
      title: 'Pay all dues',
      detail: '${due.loan.productName} (${due.loan.applicationNumber}) • '
          '${due.unpaid.length} EMIs',
      amount: due.remainingTotal,
      onPay: (r) =>
          r.read(loanActionsProvider.notifier).payAllDues(due.loan.id),
      onPayByCard: (r) =>
          r.read(loanActionsProvider.notifier).payAllDuesByCard(
            loanId: due.loan.id,
            amount: due.remainingTotal,
          ),
      onSuccessResult: (res) =>
          _showPaymentSuccessDialog(res, due.remainingTotal),
    );
  }

  /// Close the loan by paying the foreclosure amount.
  void _closeLoan(LoanDue due) {
    final quote = ForeclosureQuote.of(due);
    if (quote == null) return;

    showPaymentMethodSheet(
      context,
      title: 'Close loan in one payment',
      detail: '${due.loan.productName} (${due.loan.applicationNumber}) • '
          '${quote.pendingCount} EMIs paid together. This pays off the loan.',
      amount: quote.total,
      onPay: (r) =>
          r.read(loanActionsProvider.notifier).payAllDues(due.loan.id),
      onPayByCard: (r) =>
          r.read(loanActionsProvider.notifier).payAllDuesByCard(
            loanId: due.loan.id,
            amount: quote.total,
          ),
      onSuccessResult: (res) => _showPaymentSuccessDialog(
        res,
        quote.total,
        isClosure: true,
      ),
    );
  }

  /// Show confirmation after an EMI payment or loan closure.
  Future<void> _showPaymentSuccessDialog(
    LoanActionResult result,
    double fallbackAmount, {
    bool isClosure = false,
  }) async {
    if (!mounted) return;
    final outcome = result.outcome;
    final closed = isClosure || (outcome?.loanClosed ?? false);
    final paidAmt = outcome != null && outcome.amountPaid > 0
        ? outcome.amountPaid
        : fallbackAmount;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(
          Icons.check_circle,
          color: AppColors.success,
          size: 44,
        ),
        title: Text(closed ? 'Loan paid off!' : 'EMI payment successful'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(result.message),
            const SizedBox(height: AppSpacing.md),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.sm + 4),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                children: [
                  _dialogRow('Amount Paid', formatInr(paidAmt, decimals: 2)),
                  if (outcome != null && outcome.paymentMethod.isNotEmpty)
                    _dialogRow('Payment Method', outcome.paymentMethod),
                  if (outcome != null && outcome.receiptNumber.isNotEmpty)
                    _dialogRow('Receipt / Ref', outcome.receiptNumber),
                  if (closed)
                    _dialogRow('Loan Status', 'Closed • Ready for NOC'),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              setState(() => _tab = 1);
            },
            child: const Text('View receipts'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  Widget _dialogRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: AppTextStyles.caption),
          const SizedBox(width: AppSpacing.sm),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: AppTextStyles.caption.copyWith(
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _openSchedule(LoanDue due) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => EmiScheduleScreen(
          loanId: due.loan.id,
          loanTitle: due.loan.productName,
        ),
      ),
    );
  }

  // ---------- Build ----------

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.of(context).canPop();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        automaticallyImplyLeading: false,
        leading: canPop
            ? IconButton(
                icon: const Icon(
                  Icons.arrow_back_ios_new,
                  color: AppColors.textPrimary,
                ),
                onPressed: () => Navigator.of(context).pop(),
              )
            : null,
        titleSpacing: canPop ? 0 : AppSpacing.lg,
        title: Text(
          'Payments',
          style: AppTextStyles.subheading,
        ),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              _tabs(),
              const SizedBox(height: AppSpacing.lg),
              if (_tab == 0)
                ..._duesTab()
              else if (_tab == 1)
                ..._historyTab()
              else if (_tab == 2)
                const SavingsTab()
              else
                const FixedDepositsTab(),
            ],
          ),
        ),
      ),
    );
  }

  // ---------- Tabs ----------

  Widget _tabs() {
    Widget tab(String label, bool selected, VoidCallback onTap) {
      return GestureDetector(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.only(right: AppSpacing.xl),
          child: Column(
            children: [
              Text(
                label,
                style: AppTextStyles.body.copyWith(
                  fontWeight: FontWeight.w600,
                  color: selected
                      ? AppColors.primary
                      : AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 4),
              Container(
                height: 2,
                width: 90,
                color: selected
                    ? AppColors.primary
                    : Colors.transparent,
              ),
            ],
          ),
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          tab('EMI Dues', _tab == 0, () => setState(() => _tab = 0)),
          tab(
            'Payment History',
            _tab == 1,
            () => setState(() => _tab = 1),
          ),
          tab('Savings', _tab == 2, () => setState(() => _tab = 2)),
          tab(
            'Fixed Deposits',
            _tab == 3,
            () => setState(() => _tab = 3),
          ),
        ],
      ),
    );
  }

  // ---------- EMI Dues Tab ----------

  List<Widget> _duesTab() {
    final overviewAsync = ref.watch(dueOverviewProvider);
    final balance = ref.watch(dashboardProvider).value?.accountBalance;

    return overviewAsync.when<List<Widget>>(
      loading: () => const [
        SizedBox(
          height: 240,
          child: LoadingIndicator(
            message: 'Loading your EMIs...',
          ),
        ),
      ],
      error: (error, _) => [
        MessageBanner(
          type: MessageType.error,
          message: 'Could not load your EMIs: $error',
        ),
        const SizedBox(height: AppSpacing.md),
        AppButton(
          label: 'Try Again',
          onPressed: _refresh,
        ),
      ],
      data: (overview) {
        if (overview.isEmpty) {
          return [
            _empty(
              icon: Icons.event_available_outlined,
              title: 'No EMIs due',
              message: 'Once a loan is disbursed, its EMIs, due dates and '
                  'payment options appear here.',
            ),
          ];
        }

        final selected = overview.loans.firstWhere(
          (l) => l.loan.id == _selectedLoanId,
          orElse: () => overview.nextDueLoan ?? overview.loans.first,
        );

        return [
          PaymentsSummaryCard(
            overview: overview,
            balance: balance,
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            'EMI Repayment Center',
            style: AppTextStyles.subheading,
          ),
          const SizedBox(height: 2),
          Text(
            'Pay your upcoming monthly EMI or close all remaining pending '
            'installments at once.',
            style: AppTextStyles.bodySecondary,
          ),
          const SizedBox(height: AppSpacing.md),
          LoanSelectorStrip(
            loans: overview.loans,
            selectedLoanId: selected.loan.id,
            onSelected: (due) {
              setState(() => _selectedLoanId = due.loan.id);
            },
          ),
          const SizedBox(height: AppSpacing.md),
          _loanSection(selected),
          const SizedBox(height: AppSpacing.md),
          StripeReceiptsCard(
            key: ValueKey(selected.loan.id),
            due: selected,
          ),
        ];
      },
    );
  }

  /// EMI repayment center for one loan (active or closed).
  Widget _loanSection(LoanDue due) {
    final showCompact =
        due.error != null || (due.schedule.isEmpty && !due.isClosed);

    if (showCompact) {
      return EmiDueCard(
        due: due,
        onPay: () => _payNextEmi(due),
        onPayAll: () => _payAll(due),
        onSchedule: () => _openSchedule(due),
        onRetry: () {
          ref.invalidate(emiScheduleDetailsProvider(due.loan.id));
          ref.invalidate(emiScheduleProvider(due.loan.id));
        },
      );
    }

    return RepaymentCenter(
      due: due,
      onPayNext: () => _payNextEmi(due),
      onCloseLoan: () => _closeLoan(due),
      onOpenSchedule: () => _openSchedule(due),
    );
  }

  // ---------- Payment History Tab ----------

  String _loanNameFor(
    PaymentEntity payment,
    List<LoanApplicationEntity> apps,
  ) {
    if (payment.loanName.isNotEmpty) {
      return payment.loanName;
    }

    for (final app in apps) {
      if (app.id == payment.loanId) {
        return '${app.productName} (${app.applicationNumber})';
      }
    }

    return '';
  }

  bool _matchesStatus(PaymentEntity payment) {
    switch (_filter) {
      case _HistoryFilter.all:
        return true;
      case _HistoryFilter.paid:
        return payment.state == PaymentState.success;
      case _HistoryFilter.pending:
        return payment.state == PaymentState.pending;
      case _HistoryFilter.failed:
        return payment.state == PaymentState.failed;
    }
  }

  bool _matches(PaymentEntity payment) {
    if (!_matchesStatus(payment)) return false;
    if (_categoryFilter != null && payment.category != _categoryFilter) {
      return false;
    }
    return true;
  }

  String _dateSectionLabel(DateTime dt) {
    final local = dt.toLocal();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final txDay = DateTime(local.year, local.month, local.day);
    if (txDay == today) return 'Today';
    if (txDay == today.subtract(const Duration(days: 1))) return 'Yesterday';
    return formatDate(local);
  }

  List<Widget> _historyTab() {
    final paymentsAsync = ref.watch(paymentsProvider);
    final apps = ref.watch(loanApplicationsProvider).value ??
        const <LoanApplicationEntity>[];

    return paymentsAsync.when<List<Widget>>(
      loading: () => const [
        SizedBox(
          height: 240,
          child: LoadingIndicator(
            message: 'Loading payment history...',
          ),
        ),
      ],
      error: (error, _) => [
        MessageBanner(
          type: MessageType.error,
          message: 'Could not load payments: $error',
        ),
        const SizedBox(height: AppSpacing.md),
        AppButton(
          label: 'Try Again',
          onPressed: _refresh,
        ),
      ],
      data: (payments) {
        if (payments.isEmpty) {
          return [
            _empty(
              icon: Icons.receipt_long_outlined,
              title: 'No payments yet',
              message: 'Your EMI payments, transfers, add money, withdrawals '
                  'and account transactions will appear here.',
            ),
          ];
        }

        final sorted = [...payments]
          ..sort(
            (a, b) => b.displayDate.compareTo(a.displayDate),
          );

        final shown = sorted.where(_matches).toList();

        int count(PaymentState state) {
          return payments.where((p) => p.state == state).length;
        }

        int countCategory(PaymentCategory category) {
          return payments.where((p) => p.category == category).length;
        }

        // Group shown transactions by calendar day preserving chronological order.
        final grouped = <String, List<PaymentEntity>>{};
        for (final p in shown) {
          final label = _dateSectionLabel(p.displayDate);
          grouped.putIfAbsent(label, () => <PaymentEntity>[]).add(p);
        }

        return [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _categoryChip('All Types (${payments.length})', null),
                for (final category in PaymentCategory.values)
                  if (countCategory(category) > 0 ||
                      _categoryFilter == category)
                    _categoryChip(
                      '${category.label} (${countCategory(category)})',
                      category,
                    ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _chip(
                  'All (${payments.length})',
                  _HistoryFilter.all,
                ),
                _chip(
                  'Paid (${count(PaymentState.success)})',
                  _HistoryFilter.paid,
                ),
                _chip(
                  'Pending (${count(PaymentState.pending)})',
                  _HistoryFilter.pending,
                ),
                _chip(
                  'Failed (${count(PaymentState.failed)})',
                  _HistoryFilter.failed,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          if (shown.isEmpty)
            _empty(
              icon: Icons.filter_list_off,
              title: 'Nothing here',
              message: 'No transactions match this filter.',
            )
          else
            for (final entry in grouped.entries) ...[
              Padding(
                padding: const EdgeInsets.only(
                  top: AppSpacing.xs,
                  bottom: AppSpacing.sm,
                ),
                child: Text(
                  entry.key,
                  style: AppTextStyles.caption.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              for (final payment in entry.value)
                PaymentTile(
                  payment: payment,
                  loanName: _loanNameFor(payment, apps),
                  onTap: () => showPaymentReceiptSheet(
                    context,
                    payment: payment,
                    loanName: _loanNameFor(payment, apps),
                  ),
                ),
            ],
        ];
      },
    );
  }

  // ---------- History Filter Chips ----------

  Widget _categoryChip(String label, PaymentCategory? category) => _filterChip(
        label: label,
        selected: _categoryFilter == category,
        onTap: () => setState(() => _categoryFilter = category),
      );

  Widget _chip(String label, _HistoryFilter value) => _filterChip(
        label: label,
        selected: _filter == value,
        onTap: () => setState(() => _filter = value),
      );

  Widget _filterChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: AppSpacing.sm),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onTap(),
        selectedColor: AppColors.primary,
        backgroundColor: AppColors.surface,
        side: BorderSide(
          color: selected ? AppColors.primary : AppColors.border,
        ),
        showCheckmark: false,
        labelStyle: AppTextStyles.caption.copyWith(
          fontWeight: FontWeight.w600,
          color: selected ? Colors.white : AppColors.textPrimary,
        ),
      ),
    );
  }

  // ---------- Empty State ----------

  Widget _empty({
    required IconData icon,
    required String title,
    required String message,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: AppSpacing.xl,
      ),
      child: Column(
        children: [
          Icon(
            icon,
            size: 56,
            color: AppColors.textSecondary,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            title,
            style: AppTextStyles.heading,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            message,
            textAlign: TextAlign.center,
            style: AppTextStyles.bodySecondary,
          ),
        ],
      ),
    );
  }
}
