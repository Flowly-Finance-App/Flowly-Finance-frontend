import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/widgets/app_button.dart';
import '../providers/document_upload_provider.dart';
import '../screens/kyc_screen.dart';

/// The customer's reply to a worker's rejection / suggestion:
/// fix the details, upload fresh documents and submit again
/// (POST /kyc/submit starts a new review on the same KYC record).
void startKycReply(BuildContext context, WidgetRef ref) {
  // Ask for fresh documents; the personal details stay pre-filled.
  ref.invalidate(documentUploadProvider);
  Navigator.of(context).push(
    MaterialPageRoute(builder: (context) => const KycScreen()),
  );
}

class KycRejectionCard extends ConsumerWidget {
  final String reason;

  const KycRejectionCard({super.key, required this.reason});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.error_outline, color: AppColors.warning, size: 20),
              const SizedBox(width: AppSpacing.sm),
              Text(
                'Our team needs a correction',
                style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            reason.isEmpty
                ? 'Your documents could not be verified. Please upload them again.'
                : reason,
            style: AppTextStyles.bodySecondary,
          ),
          const SizedBox(height: AppSpacing.md),
          AppButton(
            label: 'Reply with updated documents',
            onPressed: () => startKycReply(context, ref),
          ),
        ],
      ),
    );
  }
}
