import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/utils/json_utils.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../loan/domain/entities/emi_breakdown.dart';
import '../../domain/entities/loan_type.dart';
import '../../domain/entities/loan_type_form_spec.dart';
import '../providers/apply_loan_form_provider.dart';
import '../widgets/apply_step_header.dart';
import 'loan_documents_screen.dart';

/// Step 4 - "Loan Details": amount, tenure, purpose and the questions that are
/// specific to the chosen loan type (vehicle, education, business, emergency).
class LoanAmountScreen extends ConsumerStatefulWidget {
  const LoanAmountScreen({super.key});

  @override
  ConsumerState<LoanAmountScreen> createState() => _LoanAmountScreenState();
}

class _LoanAmountScreenState extends ConsumerState<LoanAmountScreen> {
  static const _quickAmounts = [
    5000.0, 10000.0, 25000.0, 50000.0, 100000.0, 150000.0, 200000.0,
    300000.0, 500000.0, 1000000.0,
  ];

  final _formKey = GlobalKey<FormState>();
  late final LoanTypeFormSpec _spec;
  late final double _minAmount;
  late final double _maxAmount;
  late final int _minTenure;
  late final int _maxTenure;
  late final double _rate;
  late final LoanType _loanType;

  late double _amount;
  late int _tenure;
  String? _purpose;
  final Map<String, TextEditingController> _controllers = {};
  final Map<String, String?> _dropdowns = {};

  @override
  void initState() {
    super.initState();
    final form = ref.read(applyLoanFormProvider);
    _loanType = form.loanType;
    _spec = formSpecFor(form.loanType);

    _minAmount = form.limitMinAmount;
    _maxAmount = form.limitMaxAmount;
    _minTenure = form.limitMinTenure;
    _maxTenure = form.limitMaxTenure;
    _rate = form.interestRate;

    _amount = form.loanAmount.clamp(_minAmount, _maxAmount).toDouble();
    _tenure = form.tenureMonths.clamp(_minTenure, _maxTenure).toInt();
    _purpose = _spec.purposes.contains(form.purpose) ? form.purpose : null;

    for (final field in _spec.fields) {
      final saved = form.extraDetails[field.key] ?? '';
      if (field.kind == ApplyFieldKind.dropdown) {
        _dropdowns[field.key] = field.options.contains(saved) ? saved : null;
      } else {
        _controllers[field.key] = TextEditingController(text: saved);
      }
    }
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _next() {
    if (!_formKey.currentState!.validate()) return;

    final extra = <String, String>{};
    for (final field in _spec.fields) {
      final value = field.kind == ApplyFieldKind.dropdown
          ? (_dropdowns[field.key] ?? '')
          : (_controllers[field.key]?.text.trim() ?? '');
      if (value.isNotEmpty) extra[field.key] = value;
    }

    ref.read(applyLoanFormProvider.notifier).updateLoanDetails(
          amount: _amount,
          tenureMonths: _tenure,
          purpose: _purpose ?? '',
          extraDetails: extra,
        );

    Navigator.of(context).push(
      MaterialPageRoute(builder: (context) => const LoanDocumentsScreen()),
    );
  }

  int? _divisions(double range, double step) {
    if (range <= 0) return null;
    final count = (range / step).round();
    if (count < 1) return null;
    return count > 2000 ? 2000 : count;
  }

  @override
  Widget build(BuildContext context) {
    final emi = EmiBreakdown.calculate(
      principal: _amount,
      annualRatePercent: _rate,
      months: _tenure,
    );
    final amountRange = _maxAmount - _minAmount;
    final chips = _quickAmounts
        .where((a) => a >= _minAmount && a <= _maxAmount)
        .toList();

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
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const ApplyStepHeader(step: 4),
                Text(_loanType.label, style: AppTextStyles.subheading),
                const SizedBox(height: AppSpacing.md),

                // ---- amount ----
                _card(
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Loan Amount', style: AppTextStyles.bodySecondary),
                      const SizedBox(height: 4),
                      Text(
                        formatInr(_amount),
                        style: AppTextStyles.heading.copyWith(color: AppColors.primary),
                      ),
                      if (amountRange > 0)
                        Slider(
                          value: _amount.clamp(_minAmount, _maxAmount).toDouble(),
                          min: _minAmount,
                          max: _maxAmount,
                          divisions: _divisions(amountRange, amountRange >= 20000 ? 1000 : 100),
                          activeColor: AppColors.primary,
                          onChanged: (v) => setState(() => _amount = v.roundToDouble()),
                        ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(formatInr(_minAmount), style: AppTextStyles.caption),
                          Text(formatInr(_maxAmount), style: AppTextStyles.caption),
                        ],
                      ),
                      if (chips.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.sm),
                        Wrap(
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.xs,
                          children: [
                            for (final chip in chips)
                              ChoiceChip(
                                label: Text(formatInr(chip)),
                                selected: _amount == chip,
                                showCheckmark: false,
                                selectedColor: AppColors.primary,
                                backgroundColor: AppColors.surface,
                                side: BorderSide(
                                  color: _amount == chip ? AppColors.primary : AppColors.border,
                                ),
                                labelStyle: AppTextStyles.caption.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: _amount == chip ? Colors.white : AppColors.textPrimary,
                                ),
                                onSelected: (_) => setState(() => _amount = chip),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // ---- tenure ----
                _card(
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Tenure', style: AppTextStyles.bodySecondary),
                          Text(
                            '$_tenure months',
                            style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                      if (_maxTenure > _minTenure)
                        Slider(
                          value: _tenure.toDouble(),
                          min: _minTenure.toDouble(),
                          max: _maxTenure.toDouble(),
                          divisions: _maxTenure - _minTenure,
                          activeColor: AppColors.primary,
                          onChanged: (v) => setState(() => _tenure = v.round()),
                        ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('$_minTenure months', style: AppTextStyles.caption),
                          Text('$_maxTenure months', style: AppTextStyles.caption),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // ---- EMI estimate ----
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Estimated EMI',
                            style: AppTextStyles.caption.copyWith(color: Colors.white70),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${formatInr(emi.emi, decimals: 2)} / month',
                            style: AppTextStyles.subheading.copyWith(color: Colors.white),
                          ),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            'Interest rate',
                            style: AppTextStyles.caption.copyWith(color: Colors.white70),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${_rate.toStringAsFixed(2)}% p.a.',
                            style: AppTextStyles.body.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Indicative. The final rate and EMI are confirmed in your sanction letter.',
                  style: AppTextStyles.caption,
                ),
                const SizedBox(height: AppSpacing.lg),

                // ---- purpose ----
                Text('Purpose of Loan', style: AppTextStyles.body),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: _purpose,
                  isExpanded: true,
                  items: _spec.purposes
                      .map((p) => DropdownMenuItem(value: p, child: Text(p)))
                      .toList(),
                  onChanged: (value) => setState(() => _purpose = value),
                  validator: (v) => v == null ? 'Please select a purpose' : null,
                  decoration: const InputDecoration(hintText: 'Select purpose'),
                ),

                // ---- loan-type specific questions ----
                for (final field in _spec.fields) ...[
                  const SizedBox(height: AppSpacing.md),
                  _fieldFor(field),
                ],

                const SizedBox(height: AppSpacing.xl),
                AppButton(label: 'Next', onPressed: _next),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _card(Widget child) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: AppColors.border),
      ),
      child: child,
    );
  }

  Widget _fieldFor(ApplyField field) {
    if (field.kind == ApplyFieldKind.dropdown) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(field.label, style: AppTextStyles.body),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            initialValue: _dropdowns[field.key],
            isExpanded: true,
            items: field.options
                .map((o) => DropdownMenuItem(value: o, child: Text(o)))
                .toList(),
            onChanged: (value) => setState(() => _dropdowns[field.key] = value),
            validator: (v) =>
                field.required && v == null ? 'Please select ${field.label.toLowerCase()}' : null,
            decoration: InputDecoration(hintText: 'Select ${field.label.toLowerCase()}'),
          ),
        ],
      );
    }

    final isNumber = field.kind == ApplyFieldKind.number;
    return AppTextField(
      label: field.label,
      hintText: field.hint,
      controller: _controllers[field.key]!,
      keyboardType: isNumber ? TextInputType.number : TextInputType.text,
      maxLines: field.kind == ApplyFieldKind.multiline ? 3 : 1,
      prefixIcon: isNumber ? Icons.currency_rupee : null,
      validator: (v) {
        final text = v?.trim() ?? '';
        if (field.required && text.isEmpty) return 'Please enter ${field.label.toLowerCase()}';
        if (isNumber && text.isNotEmpty && double.tryParse(text) == null) {
          return 'Enter a valid number';
        }
        return null;
      },
    );
  }
}