import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/utils/json_utils.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/error_success_widget.dart';
import '../../../../core/widgets/loading_indicator.dart';
import '../../../apply/domain/entities/loan_type.dart';
import '../../../main/presentation/providers/bottom_nav_provider.dart';
import '../../domain/entities/loan_product_entity.dart';
import '../providers/loan_products_provider.dart';
import '../widgets/emi_calculator_sheet.dart';
import '../widgets/loan_apply_launcher.dart';
import 'loan_calculator_screen.dart';
import 'loan_type_detail_screen.dart';

/// Icon used for each loan type (card, car and briefcase like the web app).
IconData loanTypeIcon(LoanType type) {
  switch (type) {
    case LoanType.personal:
      return Icons.credit_card_outlined;
    case LoanType.home:
      return Icons.home_outlined;
    case LoanType.vehicle:
      return Icons.directions_car_outlined;
    case LoanType.education:
      return Icons.school_outlined;
    case LoanType.business:
      return Icons.work_outline;
    case LoanType.emergency:
      return Icons.bolt;
  }
}

/// "Available Loan Types": Personal, Vehicle and Business loans with their APR,
/// amount range, max tenure, required documents, Calculate EMI and Apply Loan.
class LoanTypesScreen extends ConsumerWidget {
  const LoanTypesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final productsAsync = ref.watch(loanProductsProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        centerTitle: true,
        title: Text('Loan Types', style: AppTextStyles.subheading),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: AppColors.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: productsAsync.when(
          loading: () => const LoadingIndicator(message: 'Loading loan types...'),
          error: (error, _) => ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              MessageBanner(
                type: MessageType.error,
                message: 'Could not load loan types: $error',
              ),
              const SizedBox(height: AppSpacing.md),
              AppButton(
                label: 'Try Again',
                onPressed: () => ref.read(loanProductsProvider.notifier).refresh(),
              ),
            ],
          ),
          data: (products) => RefreshIndicator(
            onRefresh: () => ref.read(loanProductsProvider.notifier).refresh(),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: [
                _tabs(context, ref, products.length),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  'Available Loan Types',
                  style: AppTextStyles.heading,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Select a loan category below to view details and begin your '
                  'step-by-step application.',
                  style: AppTextStyles.bodySecondary,
                ),
                const SizedBox(height: AppSpacing.lg),
                if (products.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
                    child: Column(
                      children: [
                        Icon(
                          Icons.account_balance_outlined,
                          size: 48,
                          color: AppColors.textSecondary,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          'No loan types are available right now.',
                          textAlign: TextAlign.center,
                          style: AppTextStyles.bodySecondary,
                        ),
                      ],
                    ),
                  )
                else
                  for (final product in products) ...[
                    _ProductCard(product: product),
                    const SizedBox(height: AppSpacing.md),
                  ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Same three sections as the web app's tab bar.
  Widget _tabs(BuildContext context, WidgetRef ref, int count) {
    Widget tab(String label, bool selected, VoidCallback? onTap) {
      return GestureDetector(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.only(right: AppSpacing.lg),
          child: Column(
            children: [
              Text(
                label,
                style: AppTextStyles.body.copyWith(
                  fontWeight: FontWeight.w600,
                  color: selected ? AppColors.primary : AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 4),
              Container(
                height: 2,
                width: 90,
                color: selected ? AppColors.primary : Colors.transparent,
              ),
            ],
          ),
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          tab('View Loan Types ($count)', true, null),
          tab(
            'Loan Calculator',
            false,
            () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const LoanCalculatorScreen()),
            ),
          ),
          tab('My Applications & Loans', false, () {
            // Show the Loan tab (My Loans) when we are back on the main screen.
            ref.read(bottomNavIndexProvider.notifier).setIndex(1);
            Navigator.of(context).pop();
          }),
        ],
      ),
    );
  }
}

class _ProductCard extends ConsumerWidget {
  final LoanProductEntity product;
  const _ProductCard({required this.product});

  void _openDetails(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => LoanTypeDetailScreen(product: product)),
    );
  }

  void _openCalculator(BuildContext context, WidgetRef ref) {
    showEmiCalculatorSheet(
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
    );
  }

  String get _description {
    if (product.description.isNotEmpty) return product.description;
    final word = product.loanType.name;
    return 'Ideal for $word financing with low interest rates & flexible tenures.';
  }

  String get _amountText {
    if (!product.hasAmountRange) return '-';
    if (product.minAmount > 0 && product.minAmount != product.maxAmount) {
      return '${formatInr(product.minAmount)} - ${formatInr(product.maxAmount)}';
    }
    return formatInr(product.maxAmount);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                ),
                child: Icon(
                  loanTypeIcon(product.loanType),
                  color: AppColors.primary,
                  size: 22,
                ),
              ),
              if (product.hasRate)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${product.rateLabel} APR',
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            product.name,
            style: AppTextStyles.heading.copyWith(fontSize: 18),
          ),
          const SizedBox(height: 6),
          Text(_description, style: AppTextStyles.bodySecondary),
          const SizedBox(height: AppSpacing.md),
          _infoRow('Loan Amount', _amountText),
          _infoRow(
            'Max Tenure',
            product.hasTenureRange ? '${product.maxTenure} Months' : '-',
          ),
          if (product.requiredDocuments.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            _documentsBox(context),
          ],
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _openCalculator(context, ref),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 46),
                    // Default button padding is 24px per side, which is too
                    // much for half a card on narrow phones.
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    foregroundColor: AppColors.textPrimary,
                    backgroundColor: Colors.white,
                    side: const BorderSide(color: AppColors.border),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  // Shrinks the label only if it does not fit (responsive).
                  child: const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'Calculate EMI',
                      maxLines: 1,
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm + 4),
              Expanded(
                child: ElevatedButton(
                  onPressed: () => startLoanApplication(context, ref, product),
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(0, 46),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  // Text + arrow scale down together if the button is narrow.
                  child: const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Apply Loan',
                          maxLines: 1,
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                        ),
                        SizedBox(width: 4),
                        Icon(Icons.chevron_right, size: 18),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: AppTextStyles.bodySecondary),
          const SizedBox(width: AppSpacing.sm),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  /// "Required Documents: A, B +1 more" - tap to see the full list.
  Widget _documentsBox(BuildContext context) {
    final docs = product.requiredDocuments;
    final shown = docs.take(2).join(', ');
    final extra = docs.length - 2;

    return Material(
      color: AppColors.background,
      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        onTap: () => _openDetails(context),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(AppSpacing.sm + 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            border: Border.all(color: AppColors.border),
          ),
          child: Text.rich(
            TextSpan(
              style: AppTextStyles.caption,
              children: [
                const TextSpan(
                  text: 'Required Documents: ',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                TextSpan(text: shown),
                if (extra > 0)
                  TextSpan(
                    text: ' +$extra more',
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}