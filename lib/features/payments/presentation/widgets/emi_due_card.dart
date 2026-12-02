import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/utils/json_utils.dart';
import '../../domain/entities/due_overview.dart';

/// One active loan on the Payments page: next EMI, due date and pay actions.
class EmiDueCard extends StatelessWidget {
  final LoanDue due;
  final VoidCallback onPay;
  final VoidCallback onPayAll;
  final VoidCallback onSchedule;
  final VoidCallback onRetry;

  const EmiDueCard({
    super.key,
    required this.due,
    required this.onPay,
    required this.onPayAll,
    required this.onSchedule,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _header(),
          const SizedBox(height: AppSpacing.md),
          if (due.error != null)
            _errorBody()
          else if (due.schedule.isEmpty)
            Text(
              'The EMI schedule is not available yet.',
              style: AppTextStyles.bodySecondary,
            )
          else if (due.allPaid)
            _allPaidBody()
          else
            _dueBody(),
        ],
      ),
    );
  }

  ({String label, Color color}) _status() {
    final overdue = due.overdue().length;
    final days = due.daysToNextDue();
    if (overdue > 0) return (label: 'Overdue', color: AppColors.error);
    if (due.allPaid) return (label: 'All paid', color: AppColors.success);
    if (days == null) return (label: 'Upcoming', color: AppColors.primary);
    if (days == 0) return (label: 'Due today', color: AppColors.warning);
    if (days <= 7) return (label: 'Due in $days days', color: AppColors.warning);
    return (label: 'Upcoming', color: AppColors.primary);
  }

  Widget _header() {
    final status = due.error != null
        ? (label: 'Error', color: AppColors.error)
        : _status();
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                due.loan.productName,
                style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 2),
              Text(due.loan.applicationNumber, style: AppTextStyles.caption),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: status.color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            status.label,
            style: AppTextStyles.caption.copyWith(
              color: status.color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _errorBody() {
    return Row(
      children: [
        Expanded(
          child: Text(
            'Could not load EMIs: ${due.error}',
            style: AppTextStyles.bodySecondary.copyWith(color: AppColors.error),
          ),
        ),
        TextButton(onPressed: onRetry, child: const Text('Retry')),
      ],
    );
  }

  Widget _allPaidBody() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.check_circle, color: AppColors.success, size: 20),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                'All ${due.totalCount} EMIs are paid.',
                style: AppTextStyles.body,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(onPressed: onSchedule, child: const Text('View schedule & NOC')),
        ),
      ],
    );
  }

  Widget _dueBody() {
    final next = due.nextEmi!;
    final overdueCount = due.overdue().length;
    final days = due.daysToNextDue();
    final status = _status();

    final String dueText;
    if (days == null) {
      dueText = formatDate(next.dueDate);
    } else if (days < 0) {
      dueText = '${formatDate(next.dueDate)}  (overdue by ${-days} day${days == -1 ? '' : 's'})';
    } else if (days == 0) {
      dueText = '${formatDate(next.dueDate)}  (today)';
    } else {
      dueText = '${formatDate(next.dueDate)}  (in $days day${days == 1 ? '' : 's'})';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _row('EMI #${next.installmentNo}', formatInr(next.payable, decimals: 2), bold: true),
        _row('Due Date', dueText, color: status.color),
        if (next.lateFee > 0)
          _row('Late fee included', formatInr(next.lateFee, decimals: 2), color: AppColors.error),
        if (overdueCount > 1)
          _row('Overdue EMIs', '$overdueCount', color: AppColors.error),
        const SizedBox(height: AppSpacing.sm),
        Text(
          '${due.paidCount} of ${due.totalCount} EMIs paid',
          style: AppTextStyles.caption,
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          child: LinearProgressIndicator(
            value: due.totalCount > 0 ? due.paidCount / due.totalCount : 0,
            minHeight: 6,
            backgroundColor: AppColors.divider,
            valueColor: const AlwaysStoppedAnimation(AppColors.primary),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: onSchedule,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 46),
                  foregroundColor: AppColors.textPrimary,
                  side: const BorderSide(color: AppColors.border),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                child: const Text(
                  'EMI Schedule',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm + 4),
            Expanded(
              child: ElevatedButton(
                onPressed: onPay,
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(0, 46),
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                child: const Text(
                  'Pay EMI',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
        if (due.unpaid.length > 1)
          Align(
            alignment: Alignment.center,
            child: TextButton(
              onPressed: onPayAll,
              child: Text('Pay all dues  (${formatInr(due.remainingTotal, decimals: 2)})'),
            ),
          ),
      ],
    );
  }

  Widget _row(String label, String value, {bool bold = false, Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: AppTextStyles.bodySecondary),
          const SizedBox(width: AppSpacing.sm),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: AppTextStyles.body.copyWith(
                fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
                color: color ?? AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}