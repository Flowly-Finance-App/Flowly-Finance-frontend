import 'package:flowly_finance_app/features/payments/presentation/widgets/add_money_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/utils/api_error.dart';
import '../../../../core/utils/json_utils.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../home/domain/entities/dashboard_entity.dart';
import '../../../home/presentation/providers/dashboard_provider.dart';
import '../../domain/entities/savings_account_entity.dart';
import '../providers/account_transactions_provider.dart';
import '../providers/savings_fd_provider.dart';
import 'sf_common_widgets.dart';

/// The "Savings" tab of the Payments page: balance, accounts, Add Money
/// and its history, and recent account activity.
class SavingsTab extends ConsumerWidget {
  const SavingsTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashboard = ref.watch(dashboardProvider).value;
    final accountsAsync = ref.watch(walletAccountsProvider);
    final topUpsAsync = ref.watch(topUpsProvider);
    final txAsync = ref.watch(accountTransactionsProvider);

    final accounts = accountsAsync.value ?? const <SavingsAccountEntity>[];
    final balance = dashboard?.accountBalance ??
        accounts.fold<double>(0, (sum, a) => sum + a.balance);
    final activity = dashboard?.recentActivity ?? const [];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _balanceCard(balance),
        const SizedBox(height: AppSpacing.md),
        AppButton(
          label: 'Add Money',
          isOutlined: true,
          onPressed: () => showAddMoneySheet(context),
        ),
        const SizedBox(height: AppSpacing.lg),

        const SfSectionTitle('Your Accounts'),
        accountsAsync.when<Widget>(
          loading: () => const SfLoadingRow(),
          error: (e, _) => SfInlineError(
            message: 'Could not load accounts: ${apiErrorMessage(e)}',
            onRetry: () => ref.invalidate(walletAccountsProvider),
          ),
          data: (list) => list.isEmpty
              ? Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.md),
                  child: Text(
                    'No savings account yet. It is created once your KYC is verified.',
                    style: AppTextStyles.bodySecondary,
                  ),
                )
              : Column(children: [for (final a in list) _accountCard(a)]),
        ),

        const SizedBox(height: AppSpacing.sm),
        const SfSectionTitle('Add Money History'),
        topUpsAsync.when<Widget>(
          loading: () => const SfLoadingRow(),
          error: (e, _) => SfInlineError(
            message: 'Could not load top-ups: ${apiErrorMessage(e)}',
            onRetry: () => ref.invalidate(topUpsProvider),
          ),
          data: (list) => list.isEmpty
              ? Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.md),
                  child: Text('No top-ups yet.', style: AppTextStyles.bodySecondary),
                )
              : Column(children: [for (final t in list.take(10)) _topUpTile(t)]),
        ),

        const SizedBox(height: AppSpacing.sm),
        const SfSectionTitle('Transaction History'),
        txAsync.when<Widget>(
          loading: () => const SfLoadingRow(),
          error: (e, _) => activity.isNotEmpty
              // The full history could not load: still show the recent items.
              ? Column(children: [for (final item in activity.take(5)) _activityTile(item)])
              : SfInlineError(
                  message: 'Could not load transactions: ${apiErrorMessage(e)}',
                  onRetry: () => ref.invalidate(accountTransactionsProvider),
                ),
          data: (tx) {
            if (tx.items.isEmpty) {
              return Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.md),
                child: Text('No transactions yet.', style: AppTextStyles.bodySecondary),
              );
            }
            return Column(
              children: [
                for (final item in tx.items) _activityTile(item),
                if (tx.hasMore)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.md),
                    child: tx.loadingMore
                        ? const SfLoadingRow()
                        : TextButton(
                            onPressed: () =>
                                ref.read(accountTransactionsProvider.notifier).loadMore(),
                            child: const Text('Load more'),
                          ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _activityTile(RecentActivityItemEntity item) {
    final status = item.status.toLowerCase();
    final failed = status.contains('fail') || status.contains('reject') || status.contains('cancel');
    final pending = status.contains('pend') || status.contains('process');
    return SfCard(
      child: Row(
        children: [
          Icon(
            item.isCredit ? Icons.south_west : Icons.north_east,
            size: 20,
            color: item.isCredit ? AppColors.success : AppColors.error,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600),
                ),
                Text(
                  [
                    formatDate(toDate(item.date)),
                    if (failed) 'Failed' else if (pending) 'Pending',
                  ].join('  \u2022  '),
                  style: AppTextStyles.caption.copyWith(
                    color: failed
                        ? AppColors.error
                        : pending
                            ? AppColors.warning
                            : AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Text(
            '${item.isCredit ? '+' : '-'}${formatInr(item.amount, decimals: 2)}',
            style: AppTextStyles.body.copyWith(
              fontWeight: FontWeight.w700,
              color: failed
                  ? AppColors.textSecondary
                  : item.isCredit
                      ? AppColors.success
                      : AppColors.error,
            ),
          ),
        ],
      ),
    );
  }

  Widget _balanceCard(double balance) {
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
            'Savings balance',
            style: AppTextStyles.caption.copyWith(color: Colors.white70),
          ),
          const SizedBox(height: 4),
          Text(
            formatInr(balance, decimals: 2),
            style: AppTextStyles.largeTitle.copyWith(color: Colors.white),
          ),
        ],
      ),
    );
  }

  Widget _accountCard(SavingsAccountEntity a) {
    return SfCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  a.type,
                  style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              SfStatusChip(
                label: a.isActive ? 'Active' : a.status,
                color: a.isActive ? AppColors.success : AppColors.warning,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          if (a.accountNumber.isNotEmpty)
            SfInfoRow(label: 'Account number', value: a.accountNumber),
          if (a.ifsc.isNotEmpty) SfInfoRow(label: 'IFSC', value: a.ifsc),
          if (a.branch.isNotEmpty) SfInfoRow(label: 'Branch', value: a.branch),
          SfInfoRow(
            label: 'Balance',
            value: formatInr(a.balance, decimals: 2),
            bold: true,
          ),
        ],
      ),
    );
  }

  Widget _topUpTile(TopUpEntity t) {
    final color = t.isSuccess
        ? AppColors.success
        : t.isFailed
            ? AppColors.error
            : AppColors.warning;
    final label = t.isSuccess
        ? 'Added'
        : t.isFailed
            ? 'Failed'
            : 'Pending';
    return SfCard(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  formatInr(t.amount, decimals: 2),
                  style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600),
                ),
                Text(formatDate(t.createdAt), style: AppTextStyles.caption),
              ],
            ),
          ),
          SfStatusChip(label: label, color: color),
        ],
      ),
    );
  }
}