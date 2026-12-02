import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';
import 'apply_step_labels.dart';

/// "Step 4 of 6 - Loan Details" with a progress bar, shown at the top of every
/// step of the loan application.
class ApplyStepHeader extends StatelessWidget {
  /// 1-based step number (1 = Select Type ... 6 = Review).
  final int step;

  const ApplyStepHeader({super.key, required this.step});

  @override
  Widget build(BuildContext context) {
    final total = kApplyStepLabels.length;
    final safeStep = step.clamp(1, total).toInt();

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Step $safeStep of $total  \u2022  ${kApplyStepLabels[safeStep - 1]}',
            style: AppTextStyles.caption.copyWith(
              color: AppColors.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            child: LinearProgressIndicator(
              value: safeStep / total,
              minHeight: 6,
              backgroundColor: AppColors.divider,
              valueColor: const AlwaysStoppedAnimation(AppColors.primary),
            ),
          ),
        ],
      ),
    );
  }
}