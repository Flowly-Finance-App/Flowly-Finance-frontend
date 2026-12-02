import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/utils/json_utils.dart';
import '../../../../core/widgets/app_button.dart';
import '../../domain/entities/emi_breakdown.dart';
import '../../domain/entities/loan_product_entity.dart';

typedef ApplyWithTerms = void Function(
  double amount,
  int tenureMonths,
  double interestRate,
);

/// Bottom sheet that calculates the EMI for a loan product.
/// Sliders are limited to the product's own amount / tenure / rate ranges.
Future<void> showEmiCalculatorSheet(
  BuildContext context, {
  required LoanProductEntity product,
  required ApplyWithTerms onApply,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.background,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) => _EmiCalculatorSheet(
      product: product,
      onApply: (amount, tenure, rate) {
        Navigator.of(sheetContext).pop();
        onApply(amount, tenure, rate);
      },
    ),
  );
}

class _EmiCalculatorSheet extends StatefulWidget {
  final LoanProductEntity product;
  final ApplyWithTerms onApply;

  const _EmiCalculatorSheet({required this.product, required this.onApply});

  @override
  State<_EmiCalculatorSheet> createState() => _EmiCalculatorSheetState();
}

class _EmiCalculatorSheetState extends State<_EmiCalculatorSheet> {
  // Slider limits. When the backend does not give a range we fall back to
  // generic bounds so the calculator still works as a "what-if" tool.
  late final double _minAmount;
  late final double _maxAmount;
  late final int _minTenure;
  late final int _maxTenure;
  late final double _minRate;
  late final double _maxRate;

  late double _amount;
  late int _tenure;
  late double _rate;

  @override
  void initState() {
    super.initState();
    final p = widget.product;

    _minAmount = p.minAmount > 0 ? p.minAmount : 10000;
    final hiAmount = p.hasAmountRange ? p.maxAmount : 1000000.0;
    _maxAmount = hiAmount > _minAmount ? hiAmount : _minAmount;

    _minTenure = p.hasTenureRange ? p.effectiveMinTenure : 6;
    final hiTenure = p.hasTenureRange ? p.maxTenure : 60;
    _maxTenure = hiTenure > _minTenure ? hiTenure : _minTenure;

    if (p.hasRate) {
      _minRate = p.minRate;
      _maxRate = p.maxRate;
    } else {
      _minRate = 5;
      _maxRate = 30;
    }

    _amount = p.suggestedAmount.clamp(_minAmount, _maxAmount).toDouble();
    _tenure = p.suggestedTenure.clamp(_minTenure, _maxTenure).toInt();
    _rate = p.suggestedRate.clamp(_minRate, _maxRate).toDouble();
  }

  @override
  Widget build(BuildContext context) {
    final result = EmiBreakdown.calculate(
      principal: _amount,
      annualRatePercent: _rate,
      months: _tenure,
    );
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.lg + bottomInset,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'EMI Calculator - ${widget.product.name}',
                    style: AppTextStyles.subheading,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            _sliderField(
              label: 'Loan Amount',
              valueLabel: formatInr(_amount),
              value: _amount,
              min: _minAmount,
              max: _maxAmount,
              divisions: _divisions(_maxAmount - _minAmount, _maxAmount - _minAmount >= 20000 ? 1000 : 100),
              onChanged: (v) => setState(() => _amount = v),
            ),
            const SizedBox(height: AppSpacing.md),
            _sliderField(
              label: 'Tenure',
              valueLabel: '$_tenure months',
              value: _tenure.toDouble(),
              min: _minTenure.toDouble(),
              max: _maxTenure.toDouble(),
              divisions: _divisions((_maxTenure - _minTenure).toDouble(), 1),
              onChanged: (v) => setState(() => _tenure = v.round()),
            ),
            const SizedBox(height: AppSpacing.md),
            _sliderField(
              label: 'Interest Rate (p.a.)',
              valueLabel: '${_rate.toStringAsFixed(2)}%',
              value: _rate,
              min: _minRate,
              max: _maxRate,
              divisions: _divisions(_maxRate - _minRate, 0.25),
              onChanged: (v) => setState(() => _rate = v),
            ),
            const SizedBox(height: AppSpacing.lg),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.lg),
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
              ),
              child: Column(
                children: [
                  Text(
                    'Monthly EMI',
                    style: AppTextStyles.caption.copyWith(color: Colors.white70),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    formatInr(result.emi, decimals: 2),
                    style: AppTextStyles.heading.copyWith(color: Colors.white),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  _resultRow('Principal', formatInr(_amount)),
                  _resultRow('Total Interest', formatInr(result.totalInterest)),
                  _resultRow('Total Payable', formatInr(result.totalPayable)),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Indicative only. The final rate and EMI are confirmed in your '
              'sanction letter.',
              style: AppTextStyles.caption,
            ),
            const SizedBox(height: AppSpacing.md),
            AppButton(
              label: 'Apply with these terms',
              onPressed: () => widget.onApply(_amount, _tenure, _rate),
            ),
          ],
        ),
      ),
    );
  }

  int? _divisions(double range, double step) {
    if (range <= 0) return null;
    final count = (range / step).round();
    if (count < 1) return null;
    return count > 2000 ? 2000 : count;
  }

  Widget _sliderField({
    required String label,
    required String valueLabel,
    required double value,
    required double min,
    required double max,
    required int? divisions,
    required ValueChanged<double> onChanged,
  }) {
    final canSlide = max > min;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: AppTextStyles.bodySecondary),
            Text(
              valueLabel,
              style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w700),
            ),
          ],
        ),
        if (canSlide)
          Slider(
            value: value.clamp(min, max).toDouble(),
            min: min,
            max: max,
            divisions: divisions,
            activeColor: AppColors.primary,
            onChanged: onChanged,
          )
        else
          const SizedBox(height: AppSpacing.sm),
      ],
    );
  }

  Widget _resultRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: AppTextStyles.caption.copyWith(color: Colors.white70)),
          Text(
            value,
            style: AppTextStyles.body.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}