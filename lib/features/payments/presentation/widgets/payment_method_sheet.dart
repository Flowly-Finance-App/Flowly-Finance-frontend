import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/utils/json_utils.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/error_success_widget.dart';
import '../../../home/presentation/providers/dashboard_provider.dart';
import '../../../loan/presentation/providers/loan_actions_provider.dart';

typedef PayAction = Future<LoanActionResult> Function(WidgetRef ref);

/// Choose how to pay, then pay.
///  * Account balance: POST /repayments/pay-auto-debit... ([onPay])
///  * Debit / credit card: Stripe PaymentSheet, then POST /repayments/confirm...
///    ([onPayByCard]). When [onPayByCard] is null the card option stays disabled.
///
/// Handles loading/initiation state, error display with retry, and on success
/// invokes [onSuccessResult] (or [onSuccess], or shows a built-in receipt
/// confirmation dialog).
Future<void> showPaymentMethodSheet(
  BuildContext parentContext, {
  required String title,
  required String detail,
  required double amount,
  required PayAction onPay,
  PayAction? onPayByCard,
  void Function(String message)? onSuccess,
  void Function(LoanActionResult result)? onSuccessResult,
}) {
  return showModalBottomSheet<void>(
    context: parentContext,
    isScrollControlled: true,
    isDismissible: true,
    backgroundColor: AppColors.background,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => _PaymentMethodSheet(
      parentContext: parentContext,
      title: title,
      detail: detail,
      amount: amount,
      onPay: onPay,
      onPayByCard: onPayByCard,
      onSuccess: onSuccess,
      onSuccessResult: onSuccessResult,
    ),
  );
}

class _PaymentMethodSheet extends ConsumerStatefulWidget {
  final BuildContext parentContext;
  final String title;
  final String detail;
  final double amount;
  final PayAction onPay;
  final PayAction? onPayByCard;
  final void Function(String message)? onSuccess;
  final void Function(LoanActionResult result)? onSuccessResult;

  const _PaymentMethodSheet({
    required this.parentContext,
    required this.title,
    required this.detail,
    required this.amount,
    required this.onPay,
    required this.onPayByCard,
    required this.onSuccess,
    required this.onSuccessResult,
  });

  @override
  ConsumerState<_PaymentMethodSheet> createState() => _PaymentMethodSheetState();
}

class _PaymentMethodSheetState extends ConsumerState<_PaymentMethodSheet> {
  String? _error;
  bool _useCard = false;

  bool get _cardAvailable => widget.onPayByCard != null;

  Future<void> _pay() async {
    setState(() => _error = null);
    final action = (_useCard && _cardAvailable) ? widget.onPayByCard! : widget.onPay;
    final result = await action(ref);
    if (!mounted) return;

    if (!result.ok) {
      // Stay open so the customer can read the exact error and retry or switch method.
      setState(() => _error = result.message);
      return;
    }

    Navigator.of(context).pop();
    if (!widget.parentContext.mounted) return;

    if (widget.onSuccessResult != null) {
      widget.onSuccessResult!(result);
    } else if (widget.onSuccess != null) {
      widget.onSuccess!(result.message);
    } else {
      await _showDefaultSuccessDialog(widget.parentContext, result, widget.amount);
    }
  }

  Future<void> _showDefaultSuccessDialog(
    BuildContext ctx,
    LoanActionResult result,
    double fallbackAmount,
  ) {
    final outcome = result.outcome;
    final paidAmt = outcome != null && outcome.amountPaid > 0
        ? outcome.amountPaid
        : fallbackAmount;
    return showDialog<void>(
      context: ctx,
      builder: (dialogCtx) => AlertDialog(
        icon: const Icon(
          Icons.check_circle,
          color: AppColors.success,
          size: 44,
        ),
        title: Text(
          outcome?.loanClosed == true ? 'Loan Paid Off' : 'EMI Payment Successful',
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(result.message),
            const SizedBox(height: AppSpacing.md),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.sm + 4),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                children: [
                  _receiptLine('Amount Paid', formatInr(paidAmt, decimals: 2)),
                  if (outcome != null && outcome.paymentMethod.isNotEmpty)
                    _receiptLine('Method', outcome.paymentMethod),
                  if (outcome != null && outcome.receiptNumber.isNotEmpty)
                    _receiptLine('Receipt / Ref', outcome.receiptNumber),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  Widget _receiptLine(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: AppTextStyles.caption),
          const SizedBox(width: AppSpacing.sm),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: AppTextStyles.caption.copyWith(
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final busy = ref.watch(loanActionsProvider);
    final balance = ref.watch(dashboardProvider).value?.accountBalance;
    // The balance only matters when paying from the account balance.
    final insufficient = !_useCard && balance != null && balance < widget.amount;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return PopScope(
      canPop: !busy,
      child: SafeArea(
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
                  Expanded(child: Text(widget.title, style: AppTextStyles.subheading)),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: busy ? null : () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              if (widget.detail.isNotEmpty)
                Text(widget.detail, style: AppTextStyles.bodySecondary),
              const SizedBox(height: AppSpacing.md),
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
                      'Amount to pay',
                      style: AppTextStyles.caption.copyWith(color: Colors.white70),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      formatInr(widget.amount, decimals: 2),
                      style: AppTextStyles.heading.copyWith(color: Colors.white),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text('Payment Method', style: AppTextStyles.subheading),
              const SizedBox(height: AppSpacing.sm),
              _method(
                icon: Icons.account_balance_wallet_outlined,
                title: 'Auto-Debit Bank Balance',
                subtitle: balance != null
                    ? 'Available: ${formatInr(balance, decimals: 2)}'
                    : 'Pay directly from your Flowly savings account',
                selected: !_useCard,
                enabled: true,
                onTap: busy ? null : () => setState(() => _useCard = false),
              ),
              const SizedBox(height: AppSpacing.sm),
              _method(
                icon: Icons.credit_card_outlined,
                title: 'Debit / Credit Card (Stripe)',
                subtitle: _cardAvailable
                    ? 'Pay securely via Stripe Card Gateway'
                    : 'Not available right now',
                selected: _useCard,
                enabled: _cardAvailable,
                onTap: (busy || !_cardAvailable)
                    ? null
                    : () => setState(() => _useCard = true),
              ),
              if (insufficient) ...[
                const SizedBox(height: AppSpacing.md),
                MessageBanner(
                  type: MessageType.warning,
                  message: _cardAvailable
                      ? 'Your savings balance is lower than this amount. Switch to Debit / Credit Card or add money first.'
                      : 'Your account balance is lower than this amount. Add funds and try again.',
                ),
              ],
              if (busy) ...[
                const SizedBox(height: AppSpacing.md),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                    border: Border.all(
                      color: AppColors.primary.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    children: [
                      const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      const SizedBox(width: AppSpacing.sm + 2),
                      Expanded(
                        child: Text(
                          _useCard
                              ? 'Initiating secure Stripe payment and verifying status...'
                              : 'Processing auto-debit from your savings account...',
                          style: AppTextStyles.body.copyWith(
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: AppSpacing.md),
                MessageBanner(type: MessageType.error, message: _error!),
              ],
              const SizedBox(height: AppSpacing.lg),
              AppButton(
                label: _error != null
                    ? 'Retry Payment (${formatInr(widget.amount, decimals: 2)})'
                    : 'Pay ${formatInr(widget.amount, decimals: 2)}',
                isLoading: busy,
                onPressed: insufficient ? null : _pay,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _method({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool selected,
    required bool enabled,
    VoidCallback? onTap,
  }) {
    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          width: double.infinity,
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
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: AppColors.primary, size: 20),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(subtitle, style: AppTextStyles.caption),
                  ],
                ),
              ),
              Icon(
                selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                color: selected ? AppColors.primary : AppColors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}