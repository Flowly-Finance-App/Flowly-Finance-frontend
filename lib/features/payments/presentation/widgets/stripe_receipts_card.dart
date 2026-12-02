import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/utils/api_error.dart';
import '../../../loan/domain/entities/repayment_record_entity.dart';
import '../../../loan/presentation/providers/loan_management_providers.dart';
import '../../domain/entities/card_payment_receipt.dart';
import '../../domain/entities/due_overview.dart';
import '../../domain/entities/payment_entity.dart';
import '../providers/payments_provider.dart';
import 'payment_receipt_sheet.dart';
import 'payment_tile.dart';

/// "Digital Payments & Receipts": shows Stripe card payments (Verified, Pending,
/// Failed) for one loan, reading GET /repayments/payments?loanId=...&purpose=loan_repayment
/// and merging any foreclosure card records from GET /repayments/history/:loanId.
class StripeReceiptsCard extends ConsumerStatefulWidget {
  final LoanDue due;

  const StripeReceiptsCard({super.key, required this.due});

  @override
  ConsumerState<StripeReceiptsCard> createState() => _StripeReceiptsCardState();
}

class _StripeReceiptsCardState extends ConsumerState<StripeReceiptsCard> {
  static const int _collapsedCount = 5;
  bool _showAll = false;

  String get _loanName =>
      '${widget.due.loan.productName} (${widget.due.loan.applicationNumber})';

  List<PaymentEntity> _mergeReceipts(
    List<PaymentEntity> digital,
    List<RepaymentRecordEntity> history,
  ) {
    final dueDates = {
      for (final emi in widget.due.schedule) emi.installmentNo: emi.dueDate,
    };

    final byKey = <String, PaymentEntity>{};
    for (final p in digital) {
      final key = p.stripeReference.isNotEmpty
          ? p.stripeReference
          : (p.receiptNumber.isNotEmpty ? p.receiptNumber : p.id);
      byKey[key] = p;
    }

    for (final r in history) {
      if (!r.isCardPayment) continue;
      final key = r.transactionId.isNotEmpty
          ? r.transactionId
          : (r.reference.isNotEmpty ? r.reference : r.id);
      if (!byKey.containsKey(key)) {
        byKey[key] = r.toPaymentEntity(
          loanId: widget.due.loan.id,
          loanName: _loanName,
          dueDate: dueDates[r.installmentNo],
        );
      }
    }

    final merged = byKey.values.toList()
      ..sort((a, b) => b.displayDate.compareTo(a.displayDate));
    return merged;
  }

  @override
  Widget build(BuildContext context) {
    final loanId = widget.due.loan.id;
    final digitalAsync = ref.watch(digitalLoanPaymentsProvider(loanId));
    final historyAsync = ref.watch(repaymentHistoryProvider(loanId));

    final isLoading = digitalAsync.isLoading && historyAsync.isLoading;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.credit_card_outlined,
                  size: 18, color: AppColors.primary),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'Digital Payments & Receipts',
                  style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              TextButton.icon(
                onPressed: isLoading
                    ? null
                    : () {
                        ref.invalidate(digitalLoanPaymentsProvider(loanId));
                        ref.invalidate(repaymentHistoryProvider(loanId));
                      },
                icon: const Icon(Icons.refresh, size: 16),
                label: const Text('Refresh'),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  foregroundColor: AppColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            'Stripe card payments, verification status, and official receipts.',
            style: AppTextStyles.caption,
          ),
          const SizedBox(height: AppSpacing.md),
          if (isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
              child: Center(
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                ),
              ),
            )
          else if (digitalAsync.hasError && !historyAsync.hasValue)
            _message(
              icon: Icons.error_outline,
              color: AppColors.error,
              text:
                  'Could not load card payments: ${apiErrorMessage(digitalAsync.error!)}',
            )
          else
            Builder(
              builder: (_) {
                final receipts = _mergeReceipts(
                  digitalAsync.value ?? const <PaymentEntity>[],
                  historyAsync.value ?? const <RepaymentRecordEntity>[],
                );
                if (receipts.isEmpty) {
                  return _message(
                    icon: Icons.verified_user_outlined,
                    color: AppColors.textHint,
                    text: 'No digital card payments recorded yet for this loan.',
                  );
                }
                final shown = _showAll
                    ? receipts
                    : receipts.take(_collapsedCount).toList();
                return Column(
                  children: [
                    for (final payment in shown)
                      PaymentTile(
                        payment: payment,
                        loanName: _loanName,
                        onTap: () => showPaymentReceiptSheet(
                          context,
                          payment: payment,
                          loanName: _loanName,
                        ),
                      ),
                    if (receipts.length > _collapsedCount)
                      TextButton(
                        onPressed: () => setState(() => _showAll = !_showAll),
                        child: Text(
                          _showAll
                              ? 'Show fewer'
                              : 'Show all ${receipts.length} payments',
                        ),
                      ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _message({
    required IconData icon,
    required Color color,
    required String text,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.lg,
      ),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Icon(icon, size: 28, color: color),
          const SizedBox(height: AppSpacing.sm),
          Text(
            text,
            textAlign: TextAlign.center,
            style: AppTextStyles.bodySecondary,
          ),
        ],
      ),
    );
  }
}