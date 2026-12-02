import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/utils/json_utils.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/error_success_widget.dart';
import '../providers/wallet_topup_provider.dart';
import 'sf_common_widgets.dart';

/// Add money to the savings account by card with the Stripe PaymentSheet
/// (POST /wallet/topup/intent, then GET /wallet/topups/:id/status).
Future<void> showAddMoneySheet(BuildContext parentContext) {
  return showSfSheet(
    parentContext,
    builder: (_) => const _AddMoneySheet(),
  );
}

class _AddMoneySheet extends ConsumerStatefulWidget {
  const _AddMoneySheet();

  @override
  ConsumerState<_AddMoneySheet> createState() => _AddMoneySheetState();
}

class _AddMoneySheetState extends ConsumerState<_AddMoneySheet> {
  static const List<int> _quickAmounts = [500, 1000, 2000, 5000];

  final _amountCtrl = TextEditingController();
  String? _error;

  @override
  void initState() {
    super.initState();
    // Start from a clean form (a flow that is still running is left alone).
    Future.microtask(() => ref.read(walletTopUpProvider.notifier).reset());
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  String? _validate(String raw) {
    final text = raw.replaceAll(',', '').trim();
    if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(text)) {
      return 'Enter a valid amount (up to 2 decimal places).';
    }
    if ((double.tryParse(text) ?? 0) <= 0) return 'Enter an amount greater than zero.';
    return null;
  }

  Future<void> _continue() async {
    final problem = _validate(_amountCtrl.text);
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() => _error = null);
    final amount = double.parse(_amountCtrl.text.replaceAll(',', '').trim());
    await ref.read(walletTopUpProvider.notifier).start(amount);
  }

  void _done() {
    ref.read(walletTopUpProvider.notifier).reset();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final flow = ref.watch(walletTopUpProvider);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    final Widget body;
    switch (flow.phase) {
      case TopUpPhase.succeeded:
        body = _resultPanel(
          icon: Icons.check_circle_outline,
          color: AppColors.success,
          title: 'Money added',
          message: '${formatInr(flow.amount, decimals: 2)} has been added to your '
              'savings account.',
        );
      case TopUpPhase.pendingConfirmation:
        body = _resultPanel(
          icon: Icons.schedule,
          color: AppColors.warning,
          title: 'Payment received',
          message: 'Your payment went through. Your balance will update in a '
              'moment - check Add Money History for the status.',
        );
      case TopUpPhase.verifying:
        body = _verifyingPanel();
      case TopUpPhase.idle:
      case TopUpPhase.creatingIntent:
      case TopUpPhase.awaitingPayment:
      case TopUpPhase.failed:
      case TopUpPhase.cancelled:
        body = _form(flow);
    }

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.lg + bottomInset,
        ),
        child: body,
      ),
    );
  }

  // ---------- form ----------

  Widget _form(TopUpFlowState flow) {
    final busy = flow.isBusy;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text('Add Money', style: AppTextStyles.subheading)),
            IconButton(
              icon: const Icon(Icons.close),
              onPressed: busy ? null : () => Navigator.of(context).pop(),
            ),
          ],
        ),
        Text(
          'Add money to your savings account by card. Payments are '
          'processed securely by Stripe.',
          style: AppTextStyles.bodySecondary,
        ),
        const SizedBox(height: AppSpacing.lg),
        AppTextField(
          label: 'Amount',
          hintText: 'Enter amount',
          controller: _amountCtrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          prefixIcon: Icons.currency_rupee,
          enabled: !busy,
        ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          children: [
            for (final value in _quickAmounts)
              ActionChip(
                label: Text(formatInr(value)),
                onPressed: busy ? null : () => _amountCtrl.text = '$value',
                backgroundColor: AppColors.surface,
                side: const BorderSide(color: AppColors.border),
                labelStyle: AppTextStyles.caption.copyWith(
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
          ],
        ),
        if (_error != null) ...[
          const SizedBox(height: AppSpacing.md),
          MessageBanner(type: MessageType.error, message: _error!),
        ] else if (flow.phase == TopUpPhase.failed && flow.message != null) ...[
          const SizedBox(height: AppSpacing.md),
          MessageBanner(type: MessageType.error, message: flow.message!),
        ] else if (flow.phase == TopUpPhase.cancelled) ...[
          const SizedBox(height: AppSpacing.md),
          const MessageBanner(
            type: MessageType.warning,
            message: 'Payment cancelled. You can try again whenever you like.',
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        AppButton(
          label: 'Continue to payment',
          isLoading: busy,
          onPressed: _continue,
        ),
        if (busy) ...[
          const SizedBox(height: AppSpacing.sm),
          Center(
            child: Text(
              flow.phase == TopUpPhase.creatingIntent
                  ? 'Preparing secure payment...'
                  : 'Complete the payment in the Stripe window...',
              style: AppTextStyles.caption,
            ),
          ),
        ],
      ],
    );
  }

  // ---------- result panels ----------

  Widget _verifyingPanel() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(color: AppColors.primary),
          const SizedBox(height: AppSpacing.lg),
          Text('Confirming your payment...', style: AppTextStyles.subheading),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Please wait a moment while we add the money to your account.',
            textAlign: TextAlign.center,
            style: AppTextStyles.bodySecondary,
          ),
        ],
      ),
    );
  }

  Widget _resultPanel({
    required IconData icon,
    required Color color,
    required String title,
    required String message,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: AppSpacing.md),
        Icon(icon, size: 64, color: color),
        const SizedBox(height: AppSpacing.md),
        Text(title, style: AppTextStyles.heading),
        const SizedBox(height: AppSpacing.xs),
        Text(
          message,
          textAlign: TextAlign.center,
          style: AppTextStyles.bodySecondary,
        ),
        const SizedBox(height: AppSpacing.lg),
        AppButton(label: 'Done', onPressed: _done),
      ],
    );
  }
}