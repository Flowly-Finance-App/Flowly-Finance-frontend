import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/utils/json_utils.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../loan/presentation/screens/loan_application_tracker_screen.dart';
import '../../../main/presentation/providers/bottom_nav_provider.dart';
import '../../../main/presentation/screens/main_navigation_screen.dart';
import '../providers/apply_loan_form_provider.dart';
import '../providers/submit_application_provider.dart';

class ApplicationSubmittedScreen extends ConsumerWidget {
  const ApplicationSubmittedScreen({super.key});

  void _goHome(BuildContext context, WidgetRef ref, {String? trackId}) {
    ref.read(applyLoanFormProvider.notifier).reset();

    final navigator = Navigator.of(context);
    if (trackId != null) {
      // Land on the Loan tab, with the tracker on top so Back returns to it.
      ref.read(bottomNavIndexProvider.notifier).setIndex(1);
    }
    navigator.pushAndRemoveUntil(
      MaterialPageRoute(builder: (context) => const MainNavigationScreen()),
      (route) => false,
    );
    if (trackId != null) {
      navigator.push(
        MaterialPageRoute(
          builder: (context) => LoanApplicationTrackerScreen(applicationId: trackId),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final result = ref.watch(submitApplicationProvider).value;
    final canTrack = result != null && result.id.isNotEmpty;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: SingleChildScrollView(
            child: Column(
              children: [
                const SizedBox(height: AppSpacing.xxl),

                Container(
                  width: 88,
                  height: 88,
                  decoration: BoxDecoration(
                    color: AppColors.success.withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.task_alt_rounded,
                    color: AppColors.success,
                    size: 44,
                  ),
                ),

                const SizedBox(height: AppSpacing.xl),

                Text(
                  'Your Application has been Submitted!',
                  style: AppTextStyles.heading,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Thank you for applying. We have received your application and it is under review.',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.bodySecondary,
                ),

                const SizedBox(height: AppSpacing.xl),

                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Application Details',
                          style: AppTextStyles.subheading,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      _row('Application ID', result?.applicationId ?? '-'),
                      const Divider(color: AppColors.border),
                      _row('Submitted On', result?.submittedOn ?? '-'),
                      const Divider(color: AppColors.border),
                      _row(
                        'Request Amount',
                        result != null ? formatInr(result.requestAmount) : '-',
                      ),
                      const Divider(color: AppColors.border),
                      _row('Tenure', '${result?.tenureMonths ?? '-'} Months'),
                      const Divider(color: AppColors.border),
                      _rowBadge('Status', result?.status ?? 'Under Review'),
                    ],
                  ),
                ),

                const SizedBox(height: AppSpacing.xl),

                if (canTrack) ...[
                  AppButton(
                    label: 'Track Application',
                    onPressed: () => _goHome(context, ref, trackId: result.id),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextButton(
                    onPressed: () => _goHome(context, ref),
                    child: const Text('Go to Dashboard'),
                  ),
                ] else
                  AppButton(
                    label: 'Go to Dashboard',
                    onPressed: () => _goHome(context, ref),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: AppTextStyles.bodySecondary),
          Text(
            value,
            style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  Widget _rowBadge(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: AppTextStyles.bodySecondary),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: 4,
            ),
            decoration: BoxDecoration(
              color: AppColors.warning.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              value,
              style: AppTextStyles.caption.copyWith(
                color: AppColors.warning,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}