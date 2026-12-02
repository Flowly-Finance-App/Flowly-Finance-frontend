import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/utils/api_error.dart';
import '../../../../core/utils/json_utils.dart';
import '../../../../core/widgets/app_button.dart';
import '../../domain/entities/apply_loan_form_state.dart';
import '../../domain/entities/loan_type.dart';
import '../../domain/entities/loan_type_form_spec.dart';
import '../providers/apply_loan_form_provider.dart';
import '../providers/submit_application_provider.dart';
import '../widgets/apply_step_header.dart';
import 'application_submitted_screen.dart';

/// Step 6 - "Review & Submit": everything the customer entered, the uploaded
/// documents, two confirmations, then POST /loans/apply.
class ReviewSubmitApplyScreen extends ConsumerStatefulWidget {
  const ReviewSubmitApplyScreen({super.key});

  @override
  ConsumerState<ReviewSubmitApplyScreen> createState() =>
      _ReviewSubmitApplyScreenState();
}

class _ReviewSubmitApplyScreenState
    extends ConsumerState<ReviewSubmitApplyScreen> {
  Future<void> _handleSubmit() async {
    final form = ref.read(applyLoanFormProvider);
    if (!form.agreedToTerms || !form.consentToVerification) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please tick both confirmations to continue')),
      );
      return;
    }
    if (!form.hasAllRequiredDocuments) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Missing documents: ${form.missingDocuments.join(', ')}')),
      );
      return;
    }

    await ref.read(submitApplicationProvider.notifier).submit();

    final result = ref.read(submitApplicationProvider);
    if (!mounted) return;

    if (result.hasError) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Submission failed: ${apiErrorMessage(result.error!)}')),
      );
      return;
    }

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (context) => const ApplicationSubmittedScreen()),
    );
  }

  /// Label for an extra-detail key ("institutionName" -> "Institution Name").
  String _labelFor(ApplyLoanFormState form, String key) {
    for (final field in formSpecFor(form.loanType).fields) {
      if (field.key == key) return field.label;
    }
    return key;
  }

  @override
  Widget build(BuildContext context) {
    final form = ref.watch(applyLoanFormProvider);
    final submitState = ref.watch(submitApplicationProvider);
    final isSubmitting = submitState.isLoading;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        title: Text('Review & Submit', style: AppTextStyles.subheading),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: AppColors.textPrimary),
          onPressed: isSubmitting ? null : () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const ApplyStepHeader(step: 6),

              _section('Loan', [
                _row('Loan Type', form.productName.isNotEmpty ? form.productName : form.loanType.label),
                _row('Loan Amount', formatInr(form.loanAmount)),
                _row('Loan Tenure', '${form.tenureMonths} months'),
                _row('Interest Rate', '${form.interestRate.toStringAsFixed(2)}% p.a.'),
                _row('EMI (Estimated)', '${formatInr(form.estimatedEmi)}/month'),
                if (form.purpose.isNotEmpty) _row('Purpose', form.purpose),
              ]),

              _section('Applicant', [
                _row('Full Name', form.fullName),
                _row('Mobile', form.mobile),
                _row('Email', form.email),
                _row('Date of Birth', form.dob),
                _row('PAN', form.panNumber),
              ]),

              _section('Employment', [
                _row('Employment Type', form.employmentType),
                _row('Monthly Income', form.monthlyIncome.isNotEmpty ? formatInr(toDouble(form.monthlyIncome)) : '-'),
                _row('Company', form.companyName),
                _row('Experience', form.workExperience),
              ]),

              if (form.extraDetails.isNotEmpty)
                _section('${form.loanType.label} Details', [
                  for (final e in form.extraDetails.entries)
                    _row(_labelFor(form, e.key), e.value),
                ]),

              _section('Documents', [
                for (final label in form.effectiveRequiredDocuments)
                  _documentRow(label, form.documents[label] ?? ''),
              ]),

              const SizedBox(height: AppSpacing.sm),
              _checkbox(
                value: form.agreedToTerms,
                text: 'I hereby confirm that all the details provided by me are correct.',
                onChanged: (v) =>
                    ref.read(applyLoanFormProvider.notifier).updateAgreedToTerms(v),
              ),
              const SizedBox(height: AppSpacing.sm),
              _checkbox(
                value: form.consentToVerification,
                text: 'I authorise Flowly Finance to verify my KYC, credit and '
                    'employment information, and I agree to the loan terms.',
                onChanged: (v) =>
                    ref.read(applyLoanFormProvider.notifier).updateConsent(v),
              ),

              const SizedBox(height: AppSpacing.xl),
              AppButton(
                label: 'Submit Application',
                onPressed: _handleSubmit,
                isLoading: isSubmitting,
              ),
              if (isSubmitting) ...[
                const SizedBox(height: AppSpacing.sm),
                Center(
                  child: Text(
                    'Uploading your documents... please keep the app open.',
                    style: AppTextStyles.caption,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _section(String title, List<Widget> rows) {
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
          Text(title, style: AppTextStyles.subheading),
          const SizedBox(height: AppSpacing.xs),
          ...rows,
        ],
      ),
    );
  }

  Widget _checkbox({
    required bool value,
    required String text,
    required ValueChanged<bool> onChanged,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 24,
          height: 24,
          child: Checkbox(
            value: value,
            activeColor: AppColors.primary,
            onChanged: (v) => onChanged(v ?? false),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(text, style: AppTextStyles.bodySecondary),
          ),
        ),
      ],
    );
  }

  Widget _documentRow(String label, String path) {
    final ok = path.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(
            ok ? Icons.check_circle : Icons.error_outline,
            size: 18,
            color: ok ? AppColors.success : AppColors.error,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(child: Text(label, style: AppTextStyles.body)),
        ],
      ),
    );
  }

  Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: AppTextStyles.bodySecondary),
          const SizedBox(width: AppSpacing.sm),
          Flexible(
            child: Text(
              value.isEmpty ? '-' : value,
              textAlign: TextAlign.right,
              style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}