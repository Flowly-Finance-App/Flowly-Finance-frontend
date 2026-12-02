import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/utils/json_utils.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/error_success_widget.dart';
import '../../../../core/widgets/loading_indicator.dart';
import '../../domain/entities/loan_application_entity.dart';
import '../providers/loan_management_providers.dart';
import '../widgets/loan_status_chip.dart';
import 'emi_schedule_screen.dart';

/// Details of one loan. Customers cannot call GET /loans/applications/:id
/// (staff only), so the loan is looked up in their own applications list.
class LoanDetailsScreen extends ConsumerWidget {
  final String loanId;

  const LoanDetailsScreen({super.key, required this.loanId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appsAsync = ref.watch(loanApplicationsProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        title: Text('Loan Details', style: AppTextStyles.subheading),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: AppColors.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: appsAsync.when(
          loading: () => const LoadingIndicator(message: 'Loading loan details...'),
          error: (error, _) => Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: MessageBanner(
              type: MessageType.error,
              message: 'Could not load loan details: $error',
            ),
          ),
          data: (apps) {
            LoanApplicationEntity? loan;
            for (final item in apps) {
              if (item.id == loanId) loan = item;
            }
            if (loan == null) return _notFound(context);
            return _details(context, ref, loan);
          },
        ),
      ),
    );
  }

  Widget _notFound(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        children: [
          const MessageBanner(
            type: MessageType.warning,
            message: 'Full details for this loan are not available, but you '
                'can still see its EMI schedule.',
          ),
          const SizedBox(height: AppSpacing.md),
          AppButton(
            label: 'View EMI Schedule',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => EmiScheduleScreen(loanId: loanId),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _details(BuildContext context, WidgetRef ref, LoanApplicationEntity loan) {
    final progress = loan.tenureMonths > 0
        ? (loan.installmentsPaid / loan.tenureMonths).clamp(0.0, 1.0)
        : 0.0;

    return RefreshIndicator(
      onRefresh: () => ref.read(loanApplicationsProvider.notifier).refresh(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(loan.productName, style: AppTextStyles.heading),
              ),
              LoanStatusChip(stage: loan.stage),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Text('Loan Information', style: AppTextStyles.subheading),
          const SizedBox(height: AppSpacing.sm),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
              border: Border.all(color: AppColors.divider),
            ),
            child: Column(
              children: [
                _row('Loan ID', loan.applicationNumber),
                const Divider(color: AppColors.divider),
                _row('Loan Amount', formatInr(loan.principal, decimals: 2)),
                if (loan.outstandingAmount > 0) ...[
                  const Divider(color: AppColors.divider),
                  _row(
                    'Outstanding',
                    formatInr(loan.outstandingAmount, decimals: 2),
                    valueColor: AppColors.error,
                  ),
                ],
                const Divider(color: AppColors.divider),
                _row('EMI Amount', formatInr(loan.emiAmount, decimals: 2)),
                if (loan.interestRate > 0) ...[
                  const Divider(color: AppColors.divider),
                  _row('Interest Rate', '${loan.interestRate.toStringAsFixed(2)}% p.a.'),
                ],
                if (loan.tenureMonths > 0) ...[
                  const Divider(color: AppColors.divider),
                  _row('Tenure', '${loan.tenureMonths} months'),
                ],
                if (loan.nextDueDate != null) ...[
                  const Divider(color: AppColors.divider),
                  _row('Next EMI Due', formatDate(loan.nextDueDate)),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text('Repayment Progress', style: AppTextStyles.subheading),
          const SizedBox(height: AppSpacing.sm),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
              border: Border.all(color: AppColors.divider),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${loan.installmentsPaid} of ${loan.tenureMonths} months paid',
                  style: AppTextStyles.body,
                ),
                const SizedBox(height: AppSpacing.sm),
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 8,
                    backgroundColor: AppColors.divider,
                    valueColor: const AlwaysStoppedAnimation(AppColors.primary),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          if (loan.isActive || loan.isClosed)
            AppButton(
              label: loan.isActive ? 'EMI Schedule & Payments' : 'Payment History & NOC',
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => EmiScheduleScreen(
                    loanId: loan.id,
                    loanTitle: loan.productName,
                  ),
                ),
              ),
            ),
          const SizedBox(height: AppSpacing.lg),
          Text('Documents', style: AppTextStyles.subheading),
          const SizedBox(height: AppSpacing.sm),
          if (loan.documents.isEmpty)
            Text('No documents available', style: AppTextStyles.bodySecondary)
          else
            for (final doc in loan.documents)
              Container(
                margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                  border: Border.all(color: AppColors.divider),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.description_outlined,
                      color: AppColors.textSecondary,
                      size: 20,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        doc.split(RegExp(r'[/\\]')).last,
                        style: AppTextStyles.body,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }

  Widget _row(String label, String value, {Color? valueColor}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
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
                fontWeight: FontWeight.w600,
                color: valueColor ?? AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}