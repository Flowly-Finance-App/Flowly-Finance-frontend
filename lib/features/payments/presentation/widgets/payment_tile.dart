import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/utils/json_utils.dart';
import '../../domain/entities/payment_entity.dart';

Color paymentStateColor(PaymentState state) {
  switch (state) {
    case PaymentState.success:
      return AppColors.success;
    case PaymentState.pending:
      return AppColors.warning;
    case PaymentState.failed:
      return AppColors.error;
  }
}

IconData paymentStateIcon(PaymentState state) {
  switch (state) {
    case PaymentState.success:
      return Icons.check_circle_outline;
    case PaymentState.pending:
      return Icons.schedule;
    case PaymentState.failed:
      return Icons.error_outline;
  }
}

/// One row of the payment history. Tap to open the receipt.
class PaymentTile extends StatelessWidget {
  final PaymentEntity payment;
  final String loanName;
  final VoidCallback? onTap;

  const PaymentTile({
    super.key,
    required this.payment,
    this.loanName = '',
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final state = payment.state;
    final color = paymentStateColor(state);
    final title = payment.displayTitle;
    final name = loanName.isNotEmpty ? loanName : payment.displaySubtitle;
    final isCreditSuccess =
        payment.effectiveIsCredit && state == PaymentState.success;
    final signedAmount =
        '${payment.effectiveIsCredit ? '+' : '-'}${formatInr(payment.amount, decimals: 2)}';

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: AppColors.border),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(paymentStateIcon(state), color: color, size: 20),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600),
                      ),
                      if (name.isNotEmpty && name != title) ...[
                        const SizedBox(height: 2),
                        Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.bodySecondary,
                        ),
                      ],
                      const SizedBox(height: 2),
                      Text(
                        '${formatDate(payment.displayDate)}  \u2022  ${payment.category.label}  \u2022  ${payment.methodLabel}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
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
                      signedAmount,
                      style: AppTextStyles.body.copyWith(
                        fontWeight: FontWeight.w700,
                        color: isCreditSuccess ? AppColors.success : null,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        payment.statusLabel,
                        style: AppTextStyles.caption.copyWith(
                          color: color,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}