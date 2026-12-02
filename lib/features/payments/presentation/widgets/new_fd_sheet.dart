import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/utils/api_error.dart';
import '../../../../core/utils/json_utils.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/error_success_widget.dart';
import '../../data/repository/savings_fd_repository_impl.dart';
import '../../domain/entities/fixed_deposit_entity.dart';
import '../providers/savings_fd_actions_provider.dart';
import '../providers/savings_fd_provider.dart';
import 'sf_common_widgets.dart';

/// Open a new fixed deposit: choose a scheme, amount and tenure, preview the
/// maturity (POST /deposits/fd/calculate) and submit (POST /deposits/fd/create).
Future<void> showNewFdSheet(BuildContext parentContext) {
  return showSfSheet(
    parentContext,
    builder: (_) => _NewFdSheet(parentContext: parentContext),
  );
}

class _NewFdSheet extends ConsumerStatefulWidget {
  final BuildContext parentContext;
  const _NewFdSheet({required this.parentContext});

  @override
  ConsumerState<_NewFdSheet> createState() => _NewFdSheetState();
}

class _NewFdSheetState extends ConsumerState<_NewFdSheet> {
  final _amountCtrl = TextEditingController();
  FdSchemeEntity? _scheme;
  int _tenure = 12;
  FdCalculationEntity? _calc;
  bool _calculating = false;
  String? _error;
  String _lastAmountText = '';

  static final RegExp _amountPattern = RegExp(r'^\d+(\.\d{1,2})?$');

  @override
  void initState() {
    super.initState();
    // A preview (and an old error) only belong to the amount they were made
    // for: clear them as soon as the amount really changes.
    _amountCtrl.addListener(() {
      if (_amountCtrl.text == _lastAmountText) return; // cursor moves only
      _lastAmountText = _amountCtrl.text;
      if (_calc != null || _error != null) {
        setState(() {
          _calc = null;
          _error = null;
        });
      }
    });
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  /// What the customer typed, without commas, spaces or the rupee sign.
  String get _amountText =>
      _amountCtrl.text.replaceAll(RegExp(r'[,\s\u20B9]'), '');

  /// The amount, or null when the text is not a plain number
  /// (digits with at most 2 decimals).
  double? get _amount =>
      _amountPattern.hasMatch(_amountText) ? double.tryParse(_amountText) : null;

  void _selectScheme(FdSchemeEntity scheme) {
    setState(() {
      _scheme = scheme;
      _tenure = scheme.tenureOptions.isNotEmpty
          ? scheme.tenureOptions.first
          : scheme.minTenureMonths;
      _calc = null;
      _error = null;
    });
  }

  String? _validate() {
    final scheme = _scheme;
    if (scheme == null) return 'Choose a scheme.';
    if (_amountText.isEmpty) return 'Enter the deposit amount.';
    final amount = _amount;
    if (amount == null) return 'Enter a valid amount, for example 100000.';
    if (amount <= 0) return 'The deposit amount must be greater than zero.';
    if (scheme.minAmount > 0 && amount < scheme.minAmount) {
      return 'Minimum amount for this scheme is ${formatInr(scheme.minAmount)}.';
    }
    if (scheme.maxAmount > 0 && amount > scheme.maxAmount) {
      return 'Maximum amount for this scheme is ${formatInr(scheme.maxAmount)}.';
    }
    if (scheme.tenureOptions.isNotEmpty) {
      if (!scheme.tenureOptions.contains(_tenure)) {
        return 'Choose one of the available tenures.';
      }
    } else if (_tenure < scheme.minTenureMonths || _tenure > scheme.maxTenureMonths) {
      return 'Tenure must be between ${tenureLabel(scheme.minTenureMonths)} and '
          '${tenureLabel(scheme.maxTenureMonths)}.';
    }
    return null;
  }

  Future<void> _preview() async {
    final problem = _validate();
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _error = null;
      _calculating = true;
    });
    try {
      final calc = await ref.read(savingsFdRepositoryProvider).calculateFd(
            schemeId: _scheme!.id,
            amount: _amount!,
            tenureMonths: _tenure,
          );
      if (!mounted) return;
      if (calc.maturityAmount <= calc.principal) {
        // No usable numbers came back: do not show a misleading Rs. 0 preview.
        setState(() => _error = 'The maturity amount could not be calculated '
            'right now. You can still open the Fixed Deposit.');
      } else {
        setState(() => _calc = calc);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = apiErrorMessage(e));
    } finally {
      if (mounted) setState(() => _calculating = false);
    }
  }

  Future<void> _submit() async {
    final problem = _validate();
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() => _error = null);

    final result = await ref.read(savingsFdActionsProvider.notifier).createFd(
          schemeId: _scheme!.id,
          amount: _amount!,
          tenureMonths: _tenure,
        );
    if (!mounted) return;

    if (!result.ok) {
      setState(() => _error = result.message);
      return;
    }

    Navigator.of(context).pop();
    if (widget.parentContext.mounted) {
      showAppSnackBar(
        widget.parentContext,
        message: result.message,
        type: MessageType.success,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = ref.watch(savingsFdActionsProvider);
    final schemesAsync = ref.watch(fdSchemesProvider);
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
                  child: Text('Open Fixed Deposit', style: AppTextStyles.subheading),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: busy ? null : () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            schemesAsync.when<Widget>(
              loading: () => const SfLoadingRow(),
              error: (e, _) => SfInlineError(
                message: 'Could not load schemes: ${apiErrorMessage(e)}',
                onRetry: () => ref.invalidate(fdSchemesProvider),
              ),
              data: (schemes) {
                if (schemes.isEmpty) {
                  return const SfEmptyState(
                    icon: Icons.savings_outlined,
                    title: 'No schemes available',
                    message: 'There are no active FD schemes right now.',
                  );
                }
                return _form(schemes, busy);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _form(List<FdSchemeEntity> schemes, bool busy) {
    final scheme = _scheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Choose a scheme', style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600)),
        const SizedBox(height: AppSpacing.sm),
        for (final s in schemes) _schemeTile(s, selected: scheme?.id == s.id),
        if (scheme != null) ...[
          const SizedBox(height: AppSpacing.sm),
          AppTextField(
            label: 'Deposit amount',
            hintText: scheme.minAmount > 0
                ? 'Min ${formatInr(scheme.minAmount)}'
                : 'Enter amount',
            controller: _amountCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            prefixIcon: Icons.currency_rupee,
            enabled: !busy,
          ),
          const SizedBox(height: AppSpacing.md),
          _tenurePicker(scheme, busy),
          const SizedBox(height: AppSpacing.md),
          AppButton(
            label: 'Preview maturity',
            isOutlined: true,
            isLoading: _calculating,
            onPressed: busy ? null : _preview,
          ),
          if (_calc != null) ...[
            const SizedBox(height: AppSpacing.md),
            _calcCard(_calc!),
          ],
        ],
        if (_error != null) ...[
          const SizedBox(height: AppSpacing.md),
          MessageBanner(type: MessageType.error, message: _error!),
        ],
        const SizedBox(height: AppSpacing.lg),
        AppButton(
          label: 'Open Fixed Deposit',
          isLoading: busy,
          onPressed: scheme == null ? null : _submit,
        ),
      ],
    );
  }

  Widget _schemeTile(FdSchemeEntity s, {required bool selected}) {
    final range = <String>[
      if (s.minAmount > 0) 'from ${formatInr(s.minAmount)}',
      if (s.tenureOptions.isEmpty)
        '${tenureLabel(s.minTenureMonths)} - ${tenureLabel(s.maxTenureMonths)}',
    ].join('  \u2022  ');

    return GestureDetector(
      onTap: () => _selectScheme(s),
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: AppSpacing.sm),
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.name,
                    style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600),
                  ),
                  if (range.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(range, style: AppTextStyles.caption),
                  ],
                  if (s.description.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(s.description, style: AppTextStyles.caption),
                  ],
                ],
              ),
            ),
            Text(
              '${s.interestRate.toStringAsFixed(2)}% p.a.',
              style: AppTextStyles.body.copyWith(
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Icon(
              selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
              color: selected ? AppColors.primary : AppColors.textSecondary,
            ),
          ],
        ),
      ),
    );
  }

  Widget _tenurePicker(FdSchemeEntity scheme, bool busy) {
    final title = Text(
      'Tenure: ${tenureLabel(_tenure)}',
      style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600),
    );

    if (scheme.tenureOptions.isNotEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          title,
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            children: [
              for (final months in scheme.tenureOptions)
                ChoiceChip(
                  label: Text(tenureLabel(months)),
                  selected: _tenure == months,
                  onSelected: busy
                      ? null
                      : (_) => setState(() {
                            _tenure = months;
                            _calc = null;
                          }),
                  selectedColor: AppColors.primary,
                  backgroundColor: AppColors.surface,
                  showCheckmark: false,
                  labelStyle: AppTextStyles.caption.copyWith(
                    fontWeight: FontWeight.w600,
                    color: _tenure == months ? Colors.white : AppColors.textPrimary,
                  ),
                ),
            ],
          ),
        ],
      );
    }

    final min = scheme.minTenureMonths;
    final max = scheme.maxTenureMonths;
    if (min >= max) return title;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        title,
        Slider(
          value: _tenure.clamp(min, max).toDouble(),
          min: min.toDouble(),
          max: max.toDouble(),
          divisions: max - min,
          label: tenureLabel(_tenure),
          activeColor: AppColors.primary,
          onChanged: busy
              ? null
              : (v) => setState(() {
                    _tenure = v.round();
                    _calc = null;
                  }),
        ),
      ],
    );
  }

  Widget _calcCard(FdCalculationEntity calc) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.primaryLight,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      ),
      child: Column(
        children: [
          SfInfoRow(label: 'Deposit', value: formatInr(calc.principal, decimals: 2)),
          if (calc.interestRate > 0)
            SfInfoRow(
              label: 'Interest rate',
              value: '${calc.interestRate.toStringAsFixed(2)}% p.a.',
            ),
          SfInfoRow(
            label: 'Interest earned',
            value: formatInr(calc.interestEarned, decimals: 2),
            color: AppColors.success,
          ),
          SfInfoRow(
            label: 'Maturity amount',
            value: formatInr(calc.maturityAmount, decimals: 2),
            bold: true,
          ),
          if (calc.maturityDate != null)
            SfInfoRow(label: 'Maturity date', value: formatDate(calc.maturityDate)),
        ],
      ),
    );
  }
}