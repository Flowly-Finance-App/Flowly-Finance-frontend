import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/loading_indicator.dart';
import '../providers/kyc_status_provider.dart';
import 'kyc_screen.dart';
import 'verification_progress_screen.dart';

/// Entry point for "KYC Verification" in the More tab:
/// already submitted -> live progress; otherwise -> start the KYC form.
class KycGateScreen extends ConsumerWidget {
  const KycGateScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detailsAsync = ref.watch(kycDetailsProvider);

    return detailsAsync.when(
      loading: () => const Scaffold(
        backgroundColor: AppColors.background,
        body: LoadingIndicator(message: 'Checking KYC status...'),
      ),
      error: (error, _) => Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.background,
          elevation: 0,
          iconTheme: const IconThemeData(color: AppColors.textPrimary),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Could not load your KYC status',
                  style: AppTextStyles.heading,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text('$error',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.bodySecondary),
                const SizedBox(height: AppSpacing.lg),
                AppButton(
                  label: 'Try again',
                  onPressed: () => ref.invalidate(kycDetailsProvider),
                ),
              ],
            ),
          ),
        ),
      ),
      data: (details) => details.hasSubmitted
          ? const VerificationProgressScreen()
          : const KycScreen(),
    );
  }
}
