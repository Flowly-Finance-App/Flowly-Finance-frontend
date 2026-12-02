import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/utils/json_utils.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../apply/domain/entities/loan_type.dart';
import '../../domain/entities/loan_product_entity.dart';
import '../widgets/emi_calculator_sheet.dart';
import '../widgets/loan_apply_launcher.dart';
import 'loan_types_screen.dart';

/// Full details of one loan type: rate, amount, tenure, fees and the
/// documents the customer must keep ready.
class LoanTypeDetailScreen extends ConsumerWidget {
  final LoanProductEntity product;
  const LoanTypeDetailScreen({super.key, required this.product});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        centerTitle: true,
        title: Text(product.name, style: AppTextStyles.subheading),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: AppColors.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.lg),
                children: [
                  _header(),
                  const SizedBox(height: AppSpacing.lg),
                  Text('Loan Details', style: AppTextStyles.subheading),
                  const SizedBox(height: AppSpacing.sm),
                  _detailsCard(),
                  const SizedBox(height: AppSpacing.lg),
                  Text('Required Documents', style: AppTextStyles.subheading),
                  const SizedBox(height: AppSpacing.sm),
                  _documentsCard(),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Row(
                children: [
                  Expanded(
                    child: AppButton(
                      label: 'Calculate EMI',
                      isOutlined: true,
                      onPressed: () => showEmiCalculatorSheet(
                        context,
                        product: product,
                        onApply: (amount, tenure, rate) => startLoanApplication(
                          context,
                          ref,
                          product,
                          amount: amount,
                          tenureMonths: tenure,
                          interestRate: rate,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: AppButton(
                      label: 'Apply Now',
                      onPressed: () => startLoanApplication(context, ref, product),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            ),
            child: Icon(loanTypeIcon(product.loanType), color: AppColors.primary, size: 26),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(product.loanType.subtitle, style: AppTextStyles.subheading),
                if (product.description.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(product.description, style: AppTextStyles.bodySecondary),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _detailsCard() {
    final rows = <List<String>>[
      ['Interest Rate', product.hasRate ? '${product.rateLabel} p.a.' : '-'],
      [
        'Loan Amount',
        product.hasAmountRange
            ? (product.minAmount > 0 && product.minAmount != product.maxAmount
                ? '${formatInr(product.minAmount)} - ${formatInr(product.maxAmount)}'
                : formatInr(product.maxAmount))
            : '-',
      ],
      ['Tenure', product.tenureLabel],
      if (product.processingFee > 0)
        ['Processing Fee', '${product.processingFee.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '')}%'],
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(rows[i][0], style: AppTextStyles.bodySecondary),
                  const SizedBox(width: AppSpacing.sm),
                  Flexible(
                    child: Text(
                      rows[i][1],
                      textAlign: TextAlign.right,
                      style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
            if (i != rows.length - 1) const Divider(color: AppColors.divider, height: 1),
          ],
        ],
      ),
    );
  }

  Widget _documentsCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: AppColors.border),
      ),
      child: product.requiredDocuments.isEmpty
          ? Text(
              'The documents needed for this loan are shown when you apply.',
              style: AppTextStyles.bodySecondary,
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final doc in product.requiredDocuments)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.check_circle_outline,
                            size: 18, color: AppColors.success),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(child: Text(doc, style: AppTextStyles.body)),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }
}