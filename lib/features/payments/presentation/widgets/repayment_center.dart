import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/utils/json_utils.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../loan/domain/entities/emi_installment_entity.dart';
import '../../../loan/domain/entities/repayment_record_entity.dart';
import '../../../loan/presentation/providers/loan_actions_provider.dart';
import '../../../loan/presentation/providers/loan_management_providers.dart';
import '../../domain/entities/due_overview.dart';
import '../../domain/entities/foreclosure_quote.dart';
import 'noc_section_card.dart';

/// The EMI repayment center of ONE loan on the Payments page, matching the
/// customer website (`/repayments`):
///   * 3 KPI cards: Monthly EMI (with Flat/Diminishing badge), Outstanding Due,
///     Payment Progress
///   * Coming Month's / Overdue EMI card with urgency pill, principal/interest
///     split, overdue penalty breakdown, and Pay / View Schedule actions
///   * One-payment loan closure card (zero foreclosure penalty)
///   * No Due Certificate (NOC) workflow when fully paid / closed
///   * Collapsible Repayment History table
class RepaymentCenter extends ConsumerStatefulWidget {
  final LoanDue due;
  final VoidCallback onPayNext;
  final VoidCallback onCloseLoan;
  final VoidCallback? onOpenSchedule;

  const RepaymentCenter({
    super.key,
    required this.due,
    required this.onPayNext,
    required this.onCloseLoan,
    this.onOpenSchedule,
  });

  @override
  ConsumerState<RepaymentCenter> createState() => _RepaymentCenterState();
}

class _RepaymentCenterState extends ConsumerState<RepaymentCenter> {
  bool _showHistory = false;

  @override
  Widget build(BuildContext context) {
    final due = widget.due;
    final next = due.nextEmi;
    final busy = ref.watch(loanActionsProvider);
    final quote = ForeclosureQuote.of(due);
    final paidSchedule = due.paid;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SummaryRow(due: due, next: next),
        const SizedBox(height: AppSpacing.md),
        if (next != null) ...[
          _NextEmiCard(
            due: due,
            emi: next,
            busy: busy,
            onPay: widget.onPayNext,
            onOpenSchedule: widget.onOpenSchedule,
          ),
          // With a single EMI left, "close the loan" and "pay the EMI" are the
          // same payment, so the closure card would only repeat the card above.
          if (quote != null && quote.pendingCount > 1) ...[
            const SizedBox(height: AppSpacing.md),
            _ClosureCard(
              quote: quote,
              busy: busy,
              onClose: widget.onCloseLoan,
            ),
          ],
        ] else if (due.isClosed || due.allPaid) ...[
          NocSectionCard(loan: due.loan),
          if (widget.onOpenSchedule != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: widget.onOpenSchedule,
                icon: const Icon(Icons.calendar_month_outlined, size: 18),
                label: const Text('View Full EMI Schedule'),
              ),
            ),
          ],
        ],
        if (paidSchedule.isNotEmpty || due.paidCount > 0) ...[
          const SizedBox(height: AppSpacing.md),
          _CollapsibleRepaymentHistory(
            loanId: due.loan.id,
            paidSchedule: paidSchedule,
            expanded: _showHistory,
            onToggle: () => setState(() => _showHistory = !_showHistory),
          ),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Summary KPIs
// ---------------------------------------------------------------------------

class _SummaryRow extends StatelessWidget {
  final LoanDue due;
  final EmiInstallmentEntity? next;

  const _SummaryRow({required this.due, required this.next});

  @override
  Widget build(BuildContext context) {
    final loan = due.loan;
    final fallbackEmi = next?.emiAmount ??
        (due.schedule.isNotEmpty ? due.schedule.first.emiAmount : 0.0);
    final monthlyEmi = loan.emiAmount > 0 ? loan.emiAmount : fallbackEmi;
    final overdueCount = due.overdue().length;
    final pending = due.unpaid.length;
    final progress = due.totalCount > 0
        ? due.paidCount / due.totalCount
        : (due.isClosed ? 1.0 : 0.0);

    return Column(
      children: [
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _StatCard(
                  label: 'Monthly EMI',
                  value: formatInr(monthlyEmi, decimals: 2),
                  valueColor: AppColors.primary,
                  badge: loan.isFlatInterest ? 'Flat EMI' : 'Diminishing',
                  footer: loan.tenureMonths > 0
                      ? 'Tenure: ${loan.tenureMonths} months'
                      : null,
                ),
              ),
              const SizedBox(width: AppSpacing.sm + 4),
              Expanded(
                child: _StatCard(
                  label: 'Total outstanding due',
                  value: formatInr(due.remainingTotal, decimals: 2),
                  valueColor: due.isClosed ? AppColors.success : AppColors.textPrimary,
                  footer: due.isClosed
                      ? 'All dues cleared'
                      : '$pending instalment${pending == 1 ? '' : 's'} remaining',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm + 4),
        _StatCard(
          label: 'Payment progress',
          value: due.totalCount > 0
              ? '${due.paidCount} of ${due.totalCount} paid'
              : (due.isClosed ? 'Fully paid' : '0 paid'),
          valueColor: AppColors.success,
          footer: due.isClosed
              ? 'Loan closed'
              : overdueCount > 0
                  ? '$overdueCount Overdue EMI${overdueCount == 1 ? '' : 's'}'
                  : 'Up to date',
          footerColor: due.isClosed
              ? AppColors.success
              : (overdueCount > 0 ? AppColors.error : AppColors.success),
          footerIcon: overdueCount > 0 && !due.isClosed
              ? Icons.error_outline
              : Icons.check_circle_outline,
          progress: progress,
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;
  final String? badge;
  final String? footer;
  final Color? footerColor;
  final IconData? footerIcon;
  final double? progress;

  const _StatCard({
    required this.label,
    required this.value,
    this.valueColor,
    this.badge,
    this.footer,
    this.footerColor,
    this.footerIcon,
    this.progress,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(child: Text(label, style: AppTextStyles.caption)),
              if (badge != null) ...[
                const SizedBox(width: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    badge!,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: AppTextStyles.subheading.copyWith(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: valueColor ?? AppColors.textPrimary,
              ),
            ),
          ),
          if (progress != null) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
              child: LinearProgressIndicator(
                value: progress!.clamp(0.0, 1.0),
                minHeight: 6,
                backgroundColor: AppColors.divider,
                valueColor: const AlwaysStoppedAnimation(AppColors.success),
              ),
            ),
          ],
          if (footer != null) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                if (footerIcon != null) ...[
                  Icon(footerIcon, size: 13, color: footerColor),
                  const SizedBox(width: 4),
                ],
                Flexible(
                  child: Text(
                    footer!,
                    style: AppTextStyles.caption.copyWith(
                      fontSize: 11,
                      color: footerColor ?? AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Upcoming / Overdue EMI
// ---------------------------------------------------------------------------

class _NextEmiCard extends StatelessWidget {
  final LoanDue due;
  final EmiInstallmentEntity emi;
  final bool busy;
  final VoidCallback onPay;
  final VoidCallback? onOpenSchedule;

  const _NextEmiCard({
    required this.due,
    required this.emi,
    required this.busy,
    required this.onPay,
    this.onOpenSchedule,
  });

  @override
  Widget build(BuildContext context) {
    final days = daysUntilDue(emi.dueDate);
    final overdue = emi.isOverdue();
    final overdueDays = emi.daysOverdue > 0
        ? emi.daysOverdue
        : (days != null && days < 0 ? -days : 0);

    final String statusLabel;
    final Color statusColor;
    if (overdue) {
      statusLabel = overdueDays > 0
          ? 'Overdue (${overdueDays}d exceeded)'
          : 'Overdue';
      statusColor = AppColors.error;
    } else if (days == 0) {
      statusLabel = 'Due Today!';
      statusColor = AppColors.warning;
    } else if (days == 1) {
      statusLabel = 'Due Tomorrow!';
      statusColor = AppColors.warning;
    } else if (days != null && days <= 3) {
      statusLabel = 'Due in $days Days';
      statusColor = AppColors.warning;
    } else if (days != null && days <= 7) {
      statusLabel = 'Due in $days Days';
      statusColor = AppColors.primary;
    } else {
      statusLabel = 'Upcoming';
      statusColor = AppColors.primary;
    }

    final String dueText;
    if (overdueDays > 0) {
      dueText = 'Due on ${formatDate(emi.dueDate)}  (overdue by $overdueDays '
          'day${overdueDays == 1 ? '' : 's'})';
    } else if (days == 0) {
      dueText = 'Due today (${formatDate(emi.dueDate)})';
    } else {
      dueText = 'Due on ${formatDate(emi.dueDate)}';
    }

    final hasSplit = emi.principal > 0 || emi.interest > 0;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        border: Border.all(
          color: overdue ? AppColors.error : AppColors.primary,
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _Pill(
                label: 'Installment #${emi.installmentNo}',
                color: AppColors.primary,
              ),
              _Pill(label: statusLabel, color: statusColor, filled: false),
              if (emi.isPartiallyPaid)
                const _Pill(
                  label: 'Partially Paid',
                  color: AppColors.warning,
                  filled: true,
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm + 4),
          Text(
            overdue ? 'Overdue EMI' : 'Coming Month\u2019s EMI',
            style: AppTextStyles.subheading,
          ),
          const SizedBox(height: 2),
          Text(
            dueText,
            style: AppTextStyles.bodySecondary.copyWith(
              color: overdue ? AppColors.error : AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children: [
                _line('Base EMI', formatInr(emi.emiAmount, decimals: 2)),
                if (hasSplit)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Text(
                            'Principal: ${formatInr(emi.principal, decimals: 2)}',
                            style: AppTextStyles.caption,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Flexible(
                          child: Text(
                            'Interest: ${formatInr(emi.interest, decimals: 2)}',
                            textAlign: TextAlign.right,
                            style: AppTextStyles.caption,
                          ),
                        ),
                      ],
                    ),
                  ),
                if (emi.paidAmount > 0) ...[
                  const SizedBox(height: 8),
                  _line(
                    'Paid so far',
                    '- ${formatInr(emi.paidAmount, decimals: 2)}',
                    color: AppColors.success,
                  ),
                ],
                if (emi.lateFee > 0) ...[
                  const SizedBox(height: 8),
                  _line(
                    'Base late fee',
                    formatInr(emi.baseLateFee, decimals: 2),
                    color: AppColors.error,
                  ),
                  if (emi.delaySurcharge > 0) ...[
                    const SizedBox(height: 4),
                    _line(
                      'Delay surcharge',
                      formatInr(emi.delaySurcharge, decimals: 2),
                      color: AppColors.error,
                    ),
                  ],
                  const SizedBox(height: 4),
                  _line(
                    'Total overdue penalty',
                    formatInr(emi.lateFee, decimals: 2),
                    color: AppColors.error,
                  ),
                ],
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSpacing.sm + 2),
                  child: Divider(color: AppColors.divider, height: 1),
                ),
                _line(
                  'Total due now',
                  formatInr(emi.payable, decimals: 2),
                  bold: true,
                  color: overdue ? AppColors.error : AppColors.primary,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          AppButton(
            label: overdue
                ? 'Pay Overdue EMI (${formatInr(emi.payable, decimals: 2)})'
                : 'Pay Coming Month\u2019s EMI (${formatInr(emi.payable, decimals: 2)})',
            isLoading: busy,
            onPressed: onPay,
          ),
          if (onOpenSchedule != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Center(
              child: TextButton.icon(
                onPressed: onOpenSchedule,
                icon: const Icon(Icons.calendar_month_outlined, size: 18),
                label: Text('View Full EMI Schedule (${due.totalCount} months)'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _line(String label, String value, {bool bold = false, Color? color}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Text(
            label,
            style: bold
                ? AppTextStyles.body.copyWith(fontWeight: FontWeight.w700)
                : AppTextStyles.bodySecondary,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: AppTextStyles.body.copyWith(
              fontSize: bold ? 17 : 15,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
              color: color ?? AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// One-payment loan closure
// ---------------------------------------------------------------------------

class _ClosureCard extends StatelessWidget {
  final ForeclosureQuote quote;
  final bool busy;
  final VoidCallback onClose;

  const _ClosureCard({
    required this.quote,
    required this.busy,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final n = quote.pendingCount;
    final zeroFee = quote.foreclosureFee == 0;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        border: Border.all(color: AppColors.accent, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const _Pill(label: 'Close entire loan', color: AppColors.success),
              _Pill(
                label: '$n EMIs pending',
                color: AppColors.textSecondary,
                filled: false,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm + 4),
          Text('Close All Pending EMIs', style: AppTextStyles.subheading),
          const SizedBox(height: 4),
          Text(
            'Pay off all remaining $n EMIs in a single payment and '
            'apply for your official No Due Certificate (NOC).',
            style: AppTextStyles.bodySecondary,
          ),
          const SizedBox(height: AppSpacing.md),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children: [
                _row('Installments covered', '${quote.coveredLabel} ($n total)'),
                const SizedBox(height: 8),
                _row(
                  'Early foreclosure fee',
                  zeroFee
                      ? '${formatInr(0, decimals: 2)} (Zero Penalty)'
                      : formatInr(quote.foreclosureFee, decimals: 2),
                  color: zeroFee ? AppColors.success : AppColors.textPrimary,
                ),
                if (quote.lateFees > 0) ...[
                  const SizedBox(height: 8),
                  _row(
                    'Late fees included',
                    formatInr(quote.lateFees, decimals: 2),
                    color: AppColors.error,
                  ),
                ],
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSpacing.sm + 2),
                  child: Divider(color: AppColors.divider, height: 1),
                ),
                _row(
                  'Single payment total',
                  formatInr(quote.total, decimals: 2),
                  bold: true,
                  color: AppColors.accentHover,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed: busy ? null : onClose,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.accent,
                foregroundColor: Colors.white,
                disabledBackgroundColor: AppColors.accent.withValues(alpha: 0.5),
                disabledForegroundColor: Colors.white70,
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                ),
              ),
              child: busy
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.bolt, size: 20),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            'Close Loan in Single Payment '
                            '(${formatInr(quote.total, decimals: 2)})',
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.buttonText.copyWith(fontSize: 14),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(String label, String value, {bool bold = false, Color? color}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Text(
            label,
            style: bold
                ? AppTextStyles.body.copyWith(fontWeight: FontWeight.w700)
                : AppTextStyles.bodySecondary,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: AppTextStyles.body.copyWith(
              fontSize: bold ? 17 : 14,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
              color: color ?? AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Collapsible Repayment History (cleared EMIs)
// ---------------------------------------------------------------------------

class _CollapsibleRepaymentHistory extends ConsumerWidget {
  final String loanId;
  final List<EmiInstallmentEntity> paidSchedule;
  final bool expanded;
  final VoidCallback onToggle;

  const _CollapsibleRepaymentHistory({
    required this.loanId,
    required this.paidSchedule,
    required this.expanded,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final historyAsync = expanded ? ref.watch(repaymentHistoryProvider(loanId)) : null;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: onToggle,
            borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            child: Row(
              children: [
                const Icon(Icons.history_rounded, size: 18, color: AppColors.primary),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'Repayment History (${paidSchedule.length})',
                    style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                Text(
                  expanded ? 'Hide History' : 'View History',
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  expanded ? Icons.expand_less : Icons.expand_more,
                  color: AppColors.primary,
                  size: 20,
                ),
              ],
            ),
          ),
          if (expanded) ...[
            const SizedBox(height: AppSpacing.md),
            if (historyAsync != null && historyAsync.isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
                child: Center(
                  child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              )
            else
              _buildRows(
                historyAsync?.value ??
                    [
                      for (final e in paidSchedule)
                        RepaymentRecordEntity(
                          id: '${e.installmentNo}',
                          installmentNo: e.installmentNo,
                          amount: e.paidAmount > 0 ? e.paidAmount : e.emiAmount,
                          principal: e.principal,
                          interest: e.interest,
                          lateFee: e.lateFee,
                          dueDate: e.dueDate,
                          paidOn: e.paidOn,
                          method: e.gatewayPaymentMethod,
                          provider: e.gatewayProvider,
                          status: e.status,
                          reference: e.gatewayReceiptNumber,
                          transactionId: e.gatewayTransactionId,
                        ),
                    ],
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildRows(List<RepaymentRecordEntity> records) {
    if (records.isEmpty) {
      return Text(
        'No cleared EMIs yet.',
        style: AppTextStyles.bodySecondary,
      );
    }

    return Column(
      children: [
        for (var i = 0; i < records.length; i++) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 30,
                  height: 30,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: AppColors.successLight,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '#${records[i].installmentNo}',
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.success,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm + 2),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Paid ${formatDate(records[i].paidOn)}'
                        '${records[i].dueDate != null ? '  •  Due ${formatDate(records[i].dueDate)}' : ''}',
                        style: AppTextStyles.body.copyWith(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        [
                          if (records[i].principal > 0)
                            'Prin: ${formatInr(records[i].principal)}',
                          if (records[i].interest > 0)
                            'Int: ${formatInr(records[i].interest)}',
                          records[i].methodLabel,
                        ].join(' • '),
                        style: AppTextStyles.caption,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      formatInr(records[i].amount, decimals: 2),
                      style: AppTextStyles.body.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      records[i].status.toLowerCase().contains('partial')
                          ? 'Partial'
                          : 'Paid ✓',
                      style: AppTextStyles.caption.copyWith(
                        color: records[i].status.toLowerCase().contains('partial')
                            ? AppColors.warning
                            : AppColors.success,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (i != records.length - 1)
            const Divider(color: AppColors.divider, height: 1),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------------------

class _Pill extends StatelessWidget {
  final String label;
  final Color color;
  final bool filled;

  const _Pill({required this.label, required this.color, this.filled = true});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: filled ? color.withValues(alpha: 0.12) : Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        border: filled ? null : Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        label,
        style: AppTextStyles.caption.copyWith(
          color: color,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}