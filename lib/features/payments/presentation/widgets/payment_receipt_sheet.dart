import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/utils/json_utils.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/error_success_widget.dart';
import '../../domain/entities/payment_entity.dart';
import 'payment_tile.dart';

String _dateTime(DateTime? date) {
  if (date == null) return '-';
  return DateFormat('dd MMM yyyy, hh:mm a').format(date);
}

/// The receipt as plain text (what "Copy receipt" puts on the clipboard).
String buildReceiptText(PaymentEntity p, String loanName) {
  final subtitle = loanName.isNotEmpty ? loanName : p.displaySubtitle;
  final isEmi = p.category == PaymentCategory.emi;
  final lines = <String>[
    'Flowly Finance - Transaction Receipt',
    'Title: ${p.displayTitle}',
    'Type: ${p.category.label}',
    'Receipt No: ${p.receiptNumber.isEmpty ? '-' : p.receiptNumber}',
    if (p.stripeReference.isNotEmpty && p.stripeReference != p.receiptNumber)
      'Stripe Reference: ${p.stripeReference}',
    'Status: ${p.statusLabel}',
    if (subtitle.isNotEmpty && subtitle != p.displayTitle)
      '${isEmi ? 'Loan' : 'Details'}: $subtitle',
    if (p.installmentNo > 0) 'Installment: EMI #${p.installmentNo}',
    if (p.accountNumber.isNotEmpty) 'Account No: ${p.accountNumber}',
    if (p.branch.isNotEmpty) 'Branch: ${p.branch}',
    'Amount: ${p.effectiveIsCredit ? '+' : '-'}${formatInr(p.amount, decimals: 2)}',
    if (p.balanceAfter != null)
      'Balance After: ${formatInr(p.balanceAfter!, decimals: 2)}',
    if (p.lateFee > 0) 'Late fee included: ${formatInr(p.lateFee, decimals: 2)}',
    'Payment method: ${p.methodLabel}',
    'Date: ${_dateTime(p.displayDate)}',
    if (isEmi) 'Due date: ${formatDate(p.dueDate)}',
    if (p.failureReason.isNotEmpty) 'Failure reason: ${p.failureReason}',
  ];
  return lines.join('\n');
}

Future<void> showPaymentReceiptSheet(
  BuildContext context, {
  required PaymentEntity payment,
  required String loanName,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.background,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => _ReceiptSheet(payment: payment, loanName: loanName),
  );
}

class _ReceiptSheet extends StatelessWidget {
  final PaymentEntity payment;
  final String loanName;

  const _ReceiptSheet({required this.payment, required this.loanName});

  @override
  Widget build(BuildContext context) {
    final state = payment.state;
    final color = paymentStateColor(state);
    final name = loanName.isNotEmpty ? loanName : payment.displaySubtitle;
    final isEmi = payment.category == PaymentCategory.emi;
    final isReceipt = state == PaymentState.success;

    final rows = <List<String>>[
      ['Title', payment.displayTitle],
      ['Category', payment.category.label],
      ['Receipt No.', payment.receiptNumber.isEmpty ? '-' : payment.receiptNumber],
      if (payment.stripeReference.isNotEmpty &&
          payment.stripeReference != payment.receiptNumber)
        ['Stripe Reference', payment.stripeReference],
      if (name.isNotEmpty && name != payment.displayTitle)
        [isEmi ? 'Loan' : 'Details', name],
      if (payment.installmentNo > 0) ['Installment', 'EMI #${payment.installmentNo}'],
      if (payment.accountNumber.isNotEmpty) ['Account No.', payment.accountNumber],
      if (payment.branch.isNotEmpty) ['Branch', payment.branch],
      ['Payment Method', payment.methodLabel],
      ['Date & Time', _dateTime(payment.displayDate)],
      if (isEmi) ['Due Date', formatDate(payment.dueDate)],
      if (payment.balanceAfter != null)
        ['Balance After', formatInr(payment.balanceAfter!, decimals: 2)],
      if (payment.lateFee > 0)
        ['Late Fee Included', formatInr(payment.lateFee, decimals: 2)],
    ];

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(paymentStateIcon(state), color: color, size: 30),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              isReceipt ? 'Official Payment Receipt' : 'Transaction Details',
              style: AppTextStyles.subheading,
            ),
            const SizedBox(height: 4),
            Text(
              '${payment.effectiveIsCredit ? '+' : '-'}${formatInr(payment.amount, decimals: 2)}',
              style: AppTextStyles.heading.copyWith(color: color),
            ),
            const SizedBox(height: 4),
            Text(
              state == PaymentState.success
                  ? '${payment.statusLabel} & settled'
                  : state == PaymentState.pending
                      ? 'Transaction is being processed'
                      : 'Transaction failed',
              style: AppTextStyles.bodySecondary,
            ),
            if (state == PaymentState.failed &&
                payment.failureReason.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.md),
              MessageBanner(
                type: MessageType.error,
                message: payment.failureReason,
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            Container(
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
                              style: AppTextStyles.body.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (i != rows.length - 1)
                      const Divider(color: AppColors.divider, height: 1),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            AppButton(
              label: isReceipt ? 'Copy Receipt' : 'Copy Details',
              onPressed: () async {
                await Clipboard.setData(
                  ClipboardData(text: buildReceiptText(payment, name)),
                );
                if (!context.mounted) return;
                showAppSnackBar(
                  context,
                  message: 'Copied to clipboard.',
                  type: MessageType.success,
                );
              },
            ),
            const SizedBox(height: AppSpacing.sm),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Close'),
            ),
          ],
        ),
      ),
    );
  }
}