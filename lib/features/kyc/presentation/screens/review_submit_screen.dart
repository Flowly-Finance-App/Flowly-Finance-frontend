import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/widgets/app_button.dart';
import '../../domain/entities/kyc_entity.dart';
import '../providers/document_upload_provider.dart';
import '../providers/kyc_form_provider.dart';
import '../providers/kyc_status_provider.dart';
import '../providers/kyc_submit_provider.dart';
import '../providers/video_kyc_provider.dart';
import '../../../home/presentation/providers/dashboard_provider.dart';
import 'verification_progress_screen.dart';

class ReviewSubmitScreen extends ConsumerWidget {
  const ReviewSubmitScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final form = ref.watch(kycFormProvider);
    final documentAsync = ref.watch(documentUploadProvider);
    final DocumentUploadState document =
        documentAsync.value ?? const DocumentUploadState();

    final submitState = ref.watch(kycSubmitProvider);

    ref.listen(kycSubmitProvider, (previous, next) {
      if (!context.mounted) return;

      if (previous?.isLoading == true && next.hasError) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('KYC submission failed: ${next.error}')),
        );
      }

      if (previous?.isLoading == true && !next.hasError) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('KYC submitted successfully!')),
        );
        ref.invalidate(kycDetailsProvider);
        ref.invalidate(kycStatusProvider);
        ref.invalidate(videoKycProvider);
        ref.invalidate(dashboardProvider);

        // Submitted -> live verification progress (video call, updates, replies)
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(
            builder: (context) => const VerificationProgressScreen(),
          ),
          (route) => route.isFirst,
        );
      }
    });

    final personalDetails = <String, String>{
      'Name': form.name,
      'Date of birth': form.dob,
      'Mobile': form.mobile,
      'Email': form.email,
      'Address': form.address,
      'City': form.city,
    };

    final documentDetails = <String, String>{
      'Document type': document.docType.label,
      'Document number': form.idNumber,
      'Front image': document.frontImage != null ? 'Selected' : 'Not selected',
      'Back image': document.needsBackSide
          ? (document.backImage != null ? 'Selected' : 'Not selected')
          : 'Not required',
      'PAN card': document.needsPanCard
          ? (document.panImage != null ? 'Selected' : 'Not selected')
          : 'Same as ID',
      if (document.needsPanCard) 'PAN number': form.panNumber,
      'Selfie': document.selfieImage != null ? 'Selected' : 'Not selected',
    };

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        title: Text('Review & Submit', style: AppTextStyles.subheading),
        centerTitle: true,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Personal Details', style: AppTextStyles.subheading),
              const SizedBox(height: AppSpacing.sm),
              _buildInfoCard(personalDetails),
              const SizedBox(height: AppSpacing.lg),
              Text('Identity Document', style: AppTextStyles.subheading),
              const SizedBox(height: AppSpacing.sm),
              _buildInfoCard(
                documentDetails,
                highlightValueColor: AppColors.success,
              ),
              const SizedBox(height: AppSpacing.xl),
              Text(
                'Please verify your details and uploaded documents '
                'before submitting your KYC application.',
                style: AppTextStyles.caption,
              ),
              const SizedBox(height: AppSpacing.xl),
              AppButton(
                label: submitState.isLoading
                    ? 'Submitting...'
                    : 'Submit for Verification',
                isLoading: submitState.isLoading,
                onPressed: submitState.isLoading
                    ? null
                    : () {
                        ref.read(kycSubmitProvider.notifier).submit();
                      },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInfoCard(
    Map<String, String> items, {
    Color? highlightValueColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: items.entries.map((entry) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(entry.key, style: AppTextStyles.bodySecondary),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    entry.value.isEmpty ? 'Not provided' : entry.value,
                    textAlign: TextAlign.end,
                    style: AppTextStyles.body.copyWith(
                      fontWeight: FontWeight.w600,
                      color: highlightValueColor ?? AppColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}