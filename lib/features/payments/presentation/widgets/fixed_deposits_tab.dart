import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/utils/api_error.dart';
import '../../../../core/utils/json_utils.dart';
import '../../../../core/widgets/app_button.dart';
import '../../domain/entities/fixed_deposit_entity.dart';
import '../providers/savings_fd_provider.dart';
import 'fd_detail_sheet.dart';
import 'new_fd_sheet.dart';
import 'sf_common_widgets.dart';

/// The "Fixed Deposits" tab of the Payments page: totals, open a new FD, and
/// the customer's FDs with their status.
class FixedDepositsTab extends ConsumerWidget {
  const FixedDepositsTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final depositsAsync = ref.watch(myDepositsProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppButton(
          label: 'Open New Fixed Deposit',
          onPressed: () => showNewFdSheet(context),
        ),
        const SizedBox(height: AppSpacing.lg),
        depositsAsync.when<Widget>(
          loading: () => const SizedBox(
            height: 200,
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (e, _) => SfInlineError(
            message: 'Could not load your fixed deposits: ${apiErrorMessage(e)}',
            onRetry: () => ref.invalidate(myDepositsProvider),
          ),
          data: (list) {
            if (list.isEmpty) {
              return const SfEmptyState(
                icon: Icons.savings_outlined,
                title: 'No fixed deposits yet',
                message: 'Open a fixed deposit to grow your savings. It will '
                    'appear here with its status.',
              );
            }

            final active = list.where((f) => f.isActive).toList();
            final activeTotal =
                active.fold<double>(0, (sum, f) => sum + f.principal);
            final maturityTotal =
                active.fold<double>(0, (sum, f) => sum + f.maturityAmount);

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _summaryCard(active.length, activeTotal, maturityTotal),
                const SizedBox(height: AppSpacing.lg),
                const SfSectionTitle('Your Deposits'),
                for (final fd in list) _fdCard(context, fd),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _summaryCard(int count, double total, double maturity) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Active fixed deposits ($count)',
            style: AppTextStyles.caption.copyWith(color: Colors.white70),
          ),
          const SizedBox(height: 4),
          Text(
            formatInr(total, decimals: 2),
            style: AppTextStyles.largeTitle.copyWith(color: Colors.white),
          ),
          if (maturity > 0) ...[
            const SizedBox(height: 4),
            Text(
              'Expected at maturity: ${formatInr(maturity, decimals: 2)}',
              style: AppTextStyles.caption.copyWith(color: Colors.white70),
            ),
          ],
        ],
      ),
    );
  }

  Widget _fdCard(BuildContext context, FixedDepositEntity fd) {
    return SfCard(
      onTap: () => showFdDetailSheet(context, fd),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  fd.schemeName,
                  style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              SfStatusChip(label: fd.kindLabel, color: fdKindColor(fd.kind)),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          SfInfoRow(
            label: 'Deposit',
            value: formatInr(fd.principal, decimals: 2),
            bold: true,
          ),
          if (fd.interestRate > 0 || fd.tenureMonths > 0)
            SfInfoRow(
              label: 'Rate / Tenure',
              value: [
                if (fd.interestRate > 0) '${fd.interestRate.toStringAsFixed(2)}%',
                if (fd.tenureMonths > 0) tenureLabel(fd.tenureMonths),
              ].join(' \u2022 '),
            ),
          if (fd.maturityDate != null)
            SfInfoRow(label: 'Matures on', value: formatDate(fd.maturityDate)),
          if (fd.canSubmitInfo) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              'More information is needed. Tap to reply.',
              style: AppTextStyles.caption.copyWith(color: AppColors.warning),
            ),
          ],
        ],
      ),
    );
  }
}