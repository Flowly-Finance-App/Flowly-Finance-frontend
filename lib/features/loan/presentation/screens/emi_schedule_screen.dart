
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/utils/json_utils.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/error_success_widget.dart';
import '../../../../core/widgets/loading_indicator.dart';
import '../../../payments/domain/entities/card_payment_receipt.dart';
import '../../../payments/domain/entities/due_overview.dart';
import '../../../payments/presentation/widgets/noc_section_card.dart';
import '../../../payments/presentation/widgets/payment_method_sheet.dart';
import '../../../payments/presentation/widgets/payment_receipt_sheet.dart';
import '../../domain/entities/emi_installment_entity.dart';
import '../../domain/entities/loan_application_entity.dart';
import '../../domain/entities/repayment_record_entity.dart';
import '../providers/loan_actions_provider.dart';
import '../providers/loan_management_providers.dart';

/// EMI schedule + payment history + NOC management of one loan.
class EmiScheduleScreen extends ConsumerWidget {
  final String loanId;
  final String loanTitle;

  const EmiScheduleScreen({
    super.key,
    required this.loanId,
    this.loanTitle = 'Repayments',
  });

  /// Pay one EMI.
  Future<void> _pay(
    BuildContext context,
    WidgetRef ref,
    EmiInstallmentEntity emi,
  ) {
    return showPaymentMethodSheet(
      context,
      title: 'Pay EMI #${emi.installmentNo}',
      detail: '$loanTitle • due ${formatDate(emi.dueDate)}',
      amount: emi.payable,
      onPay: (r) => r.read(loanActionsProvider.notifier).payInstallment(
            loanId: loanId,
            installmentNo: emi.installmentNo,
          ),
      onPayByCard: (r) =>
          r.read(loanActionsProvider.notifier).payInstallmentByCard(
            loanId: loanId,
            installmentNo: emi.installmentNo,
          ),
    );
  }

  /// Pay all pending EMIs.
  Future<void> _payAll(
    BuildContext context,
    WidgetRef ref,
    double total,
    int count,
  ) {
    return showPaymentMethodSheet(
      context,
      title: 'Pay all pending EMIs',
      detail: '$loanTitle • $count EMIs',
      amount: total,
      onPay: (r) => r.read(loanActionsProvider.notifier).payAllDues(loanId),
      onPayByCard: (r) =>
          r.read(loanActionsProvider.notifier).payAllDuesByCard(
            loanId: loanId,
            amount: total,
          ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheduleAsync = ref.watch(emiScheduleProvider(loanId));
    final historyAsync = ref.watch(repaymentHistoryProvider(loanId));
    final apps = ref.watch(loanApplicationsProvider).value ??
        const <LoanApplicationEntity>[];
    final loan = apps.cast<LoanApplicationEntity?>().firstWhere(
          (a) => a?.id == loanId,
          orElse: () => null,
        ) ??
        LoanApplicationEntity(
          id: loanId,
          applicationNumber: loanId,
          productName: loanTitle,
          status: 'closed',
          stage: LoanStage.closed,
          requestedAmount: 0,
          sanctionedAmount: 0,
          interestRate: 0,
          tenureMonths: 0,
          emiAmount: 0,
          outstandingAmount: 0,
          installmentsPaid: 0,
          appliedOn: null,
          nextDueDate: null,
          remarks: '',
          requestedDocuments: const [],
          documents: const [],
        );
    final busy = ref.watch(loanActionsProvider);

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.background,
          elevation: 0,
          centerTitle: true,
          title: Text(
            loanTitle,
            style: AppTextStyles.subheading,
          ),
          leading: IconButton(
            icon: const Icon(
              Icons.arrow_back_ios_new,
              color: AppColors.textPrimary,
            ),
            onPressed: () => Navigator.of(context).pop(),
          ),
          bottom: const TabBar(
            labelColor: AppColors.primary,
            unselectedLabelColor: AppColors.textSecondary,
            indicatorColor: AppColors.primary,
            tabs: [
              Tab(text: 'EMI Schedule'),
              Tab(text: 'Payments'),
            ],
          ),
        ),
        body: SafeArea(
          child: TabBarView(
            children: [
              _scheduleTab(
                context,
                ref,
                scheduleAsync,
                loan,
                busy,
              ),
              _historyTab(context, ref, historyAsync, scheduleAsync.value),
            ],
          ),
        ),
      ),
    );
  }

  Widget _scheduleTab(
    BuildContext context,
    WidgetRef ref,
    AsyncValue<List<EmiInstallmentEntity>> async,
    LoanApplicationEntity loan,
    bool busy,
  ) {
    return async.when(
      loading: () => const LoadingIndicator(
        message: 'Loading EMI schedule...',
      ),
      error: (error, _) => Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: MessageBanner(
          type: MessageType.error,
          message: 'Could not load EMI schedule: $error',
        ),
      ),
      data: (emis) {
        if (emis.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Text(
                'No EMI schedule yet. It appears after your loan is disbursed.',
                textAlign: TextAlign.center,
                style: AppTextStyles.bodySecondary,
              ),
            ),
          );
        }

        final unpaid = emis.where((e) => !e.isPaid).toList();
        final paidCount = emis.length - unpaid.length;
        final overdue = unpaid.where((e) => e.isOverdue()).toList();
        final nextEmi = unpaid.isEmpty ? null : unpaid.first;

        final totalDue = unpaid.fold<double>(
          0,
          (sum, e) => sum + e.payable,
        );

        return RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(emiScheduleDetailsProvider(loanId));
            ref.invalidate(emiScheduleProvider(loanId));
            ref.invalidate(repaymentHistoryProvider(loanId));
            ref.invalidate(nocDetailsProvider(loanId));
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              _progressCard(
                paidCount,
                emis.length,
                totalDue,
              ),
              const SizedBox(height: AppSpacing.md),

              if (overdue.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(
                    bottom: AppSpacing.md,
                  ),
                  child: MessageBanner(
                    type: MessageType.error,
                    message: '${overdue.length} EMI(s) overdue. Pay now to avoid '
                        'additional daily late fees.',
                  ),
                ),

              if (nextEmi != null) ...[
                AppButton(
                  label: nextEmi.isOverdue()
                      ? 'Pay Overdue EMI #${nextEmi.installmentNo} • '
                          '${formatInr(nextEmi.payable, decimals: 2)}'
                      : 'Pay EMI #${nextEmi.installmentNo} • '
                          '${formatInr(nextEmi.payable, decimals: 2)}',
                  isLoading: busy,
                  onPressed: () => _pay(
                    context,
                    ref,
                    nextEmi,
                  ),
                ),

                if (unpaid.length > 1) ...[
                  const SizedBox(height: AppSpacing.sm),
                  AppButton(
                    label: 'Close All Dues • '
                        '${formatInr(totalDue, decimals: 2)}',
                    isOutlined: true,
                    isLoading: busy,
                    onPressed: () => _payAll(
                      context,
                      ref,
                      totalDue,
                      unpaid.length,
                    ),
                  ),
                ],
              ] else
                NocSectionCard(loan: loan),

              const SizedBox(height: AppSpacing.lg),

              Text(
                'All Installments',
                style: AppTextStyles.subheading,
              ),

              const SizedBox(height: AppSpacing.sm),

              for (final emi in emis)
                _emiTile(context, ref, emi, emi == nextEmi, busy),
            ],
          ),
        );
      },
    );
  }

  Widget _progressCard(
    int paid,
    int total,
    double totalDue,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$paid of $total EMIs paid',
            style: AppTextStyles.bodyBold,
          ),
          const SizedBox(height: AppSpacing.sm),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            child: LinearProgressIndicator(
              value: total > 0 ? paid / total : 0,
              minHeight: 8,
              backgroundColor: AppColors.divider,
              valueColor: const AlwaysStoppedAnimation(
                AppColors.primary,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Remaining to pay: ${formatInr(totalDue, decimals: 2)}',
            style: AppTextStyles.bodySecondary,
          ),
        ],
      ),
    );
  }

  Widget _emiTile(
    BuildContext context,
    WidgetRef ref,
    EmiInstallmentEntity emi,
    bool isNext,
    bool busy,
  ) {
    final state = emi.state();
    final days = daysUntilDue(emi.dueDate);

    final Color color;
    final String label;

    switch (state) {
      case EmiState.paid:
        color = AppColors.success;
        label = 'Paid';
        break;

      case EmiState.overdue:
        color = AppColors.error;
        final overdueDays = emi.daysOverdue > 0
            ? emi.daysOverdue
            : (days != null && days < 0 ? -days : 0);
        label = overdueDays > 0 ? 'Overdue (${overdueDays}d)' : 'Overdue';
        break;

      case EmiState.partiallyPaid:
        color = AppColors.warning;
        label = 'Partial';
        break;

      case EmiState.upcoming:
        color = isNext ? AppColors.primary : AppColors.warning;
        if (days == 0) {
          label = 'Due today';
        } else if (isNext) {
          label = 'Next due';
        } else {
          label = 'Upcoming';
        }
        break;
    }

    return Container(
      margin: const EdgeInsets.only(
        bottom: AppSpacing.sm,
      ),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(
          color: isNext
              ? (state == EmiState.overdue ? AppColors.error : AppColors.primary)
              : AppColors.border,
          width: isNext ? 1.5 : 1,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Text(
              '${emi.installmentNo}',
              style: AppTextStyles.body.copyWith(
                color: color,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),

          const SizedBox(width: AppSpacing.md),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  emi.isPaid
                      ? formatInr(emi.emiAmount, decimals: 2)
                      : formatInr(emi.payable, decimals: 2),
                  style: AppTextStyles.body.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  emi.isPaid && emi.paidOn != null
                      ? 'Paid on ${formatDate(emi.paidOn)}'
                      : 'Due ${formatDate(emi.dueDate)}',
                  style: AppTextStyles.caption,
                ),
                if (emi.principal > 0 || emi.interest > 0)
                  Text(
                    'Prin ${formatInr(emi.principal)} • Int ${formatInr(emi.interest)}',
                    style: AppTextStyles.caption,
                  ),
                if (emi.paidAmount > 0 && !emi.isPaid)
                  Text(
                    'Paid ${formatInr(emi.paidAmount, decimals: 2)} of ${formatInr(emi.emiAmount, decimals: 2)}',
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.success,
                    ),
                  ),
                if (emi.lateFee > 0)
                  Text(
                    'Late fee ${formatInr(emi.lateFee, decimals: 2)} included',
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.error,
                    ),
                  ),
              ],
            ),
          ),

          const SizedBox(width: AppSpacing.sm),

          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  label,
                  style: AppTextStyles.caption.copyWith(
                    color: color,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (!emi.isPaid && (isNext || state == EmiState.overdue)) ...[
                const SizedBox(height: 6),
                TextButton(
                  onPressed: busy ? null : () => _pay(context, ref, emi),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    foregroundColor: AppColors.primary,
                  ),
                  child: const Text(
                    'Pay Now',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _historyTab(
    BuildContext context,
    WidgetRef ref,
    AsyncValue<List<RepaymentRecordEntity>> async,
    List<EmiInstallmentEntity>? schedule,
  ) {
    final dueDates = {
      for (final emi in schedule ?? const <EmiInstallmentEntity>[])
        emi.installmentNo: emi.dueDate,
    };

    return async.when(
      loading: () => const LoadingIndicator(
        message: 'Loading payments...',
      ),
      error: (error, _) => Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: MessageBanner(
          type: MessageType.error,
          message: 'Could not load payments: $error',
        ),
      ),
      data: (records) {
        if (records.isEmpty) {
          return Center(
            child: Text(
              'No payments made yet.',
              style: AppTextStyles.bodySecondary,
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(repaymentHistoryProvider(loanId));
          },
          child: ListView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(AppSpacing.lg),
            itemCount: records.length,
            itemBuilder: (context, index) {
              final r = records[index];

              return InkWell(
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                onTap: () => showPaymentReceiptSheet(
                  context,
                  payment: r.toPaymentEntity(
                    loanId: loanId,
                    loanName: loanTitle,
                    dueDate: dueDates[r.installmentNo],
                  ),
                  loanName: loanTitle,
                ),
                child: Container(
                  margin: const EdgeInsets.only(
                    bottom: AppSpacing.sm,
                  ),
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.check_circle_outline,
                        color: AppColors.success,
                      ),
                      const SizedBox(width: AppSpacing.md),

                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              r.installmentNo > 0
                                  ? 'EMI #${r.installmentNo}'
                                  : 'EMI payment',
                              style: AppTextStyles.body.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${formatDate(r.paidOn)} • ${r.methodLabel}',
                              style: AppTextStyles.caption,
                            ),
                            if (r.reference.isNotEmpty)
                              Text(
                                'Ref: ${r.reference}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.caption,
                              ),
                          ],
                        ),
                      ),

                      Text(
                        formatInr(r.amount, decimals: 2),
                        style: AppTextStyles.body.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}
