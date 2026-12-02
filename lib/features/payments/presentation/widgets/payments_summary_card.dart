import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/utils/json_utils.dart';
import '../../domain/entities/due_overview.dart';

/// Top card of the Payments page: what is left to pay, what is overdue and
/// what falls due next, plus the account balance used for payments.
class PaymentsSummaryCard extends StatelessWidget {
  final DueOverview overview;
  final double? balance;

  const PaymentsSummaryCard({super.key, required this.overview, this.balance});

  @override
  Widget build(BuildContext context) {
    final overdueCount = overview.overdueCount();
    final nextLoan = overview.nextDueLoan;
    final nextEmi = nextLoan?.nextEmi;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Total EMI remaining',
            style: AppTextStyles.caption.copyWith(color: Colors.white70),
          ),
          const SizedBox(height: 4),
          Text(
            formatInr(overview.remainingTotal, decimals: 2),
            style: AppTextStyles.heading.copyWith(color: Colors.white),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _stat(
                'Overdue',
                overdueCount == 0
                    ? 'None'
                    : '$overdueCount \u2022 ${formatInr(overview.overdueAmount(), decimals: 2)}',
                highlight: overdueCount > 0,
              ),
              _stat(
                'Next due',
                nextEmi == null
                    ? '-'
                    : '${formatDate(nextEmi.dueDate)}\n${formatInr(nextEmi.payable, decimals: 2)}',
              ),
            ],
          ),
          if (balance != null) ...[
            const SizedBox(height: AppSpacing.md),
            const Divider(color: Colors.white24, height: 1),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                const Icon(Icons.account_balance_wallet_outlined,
                    color: Colors.white70, size: 16),
                const SizedBox(width: 6),
                Text(
                  'Account balance  ${formatInr(balance!, decimals: 2)}',
                  style: AppTextStyles.caption.copyWith(color: Colors.white70),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _stat(String label, String value, {bool highlight = false}) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AppTextStyles.caption.copyWith(color: Colors.white70)),
          const SizedBox(height: 2),
          Text(
            value,
            style: AppTextStyles.body.copyWith(
              color: highlight ? const Color(0xFFFFB4A9) : Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}