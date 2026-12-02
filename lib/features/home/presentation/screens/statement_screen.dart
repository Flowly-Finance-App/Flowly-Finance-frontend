import 'package:flowly_finance_app/features/home/presentation/widgets/satatement_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/utils/api_error.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/error_success_widget.dart';
import '../../../../core/widgets/loading_indicator.dart';
import '../../../home/presentation/providers/dashboard_provider.dart';
import '../../domain/entities/statement_entity.dart';
import '../providers/statement_provider.dart';

/// Statements: the account's statement PDFs from the backend. Tap one to open
/// it, share it or have it e-mailed.
class StatementScreen extends ConsumerWidget {
  const StatementScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statementsAsync = ref.watch(statementsProvider);
    final dashboard = ref.watch(dashboardProvider).value;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        centerTitle: true,
        title: Text('Statements', style: AppTextStyles.subheading),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: AppColors.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async => ref.invalidate(statementsProvider),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              Container(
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
                    Text('Account statement', style: AppTextStyles.subheading),
                    if (dashboard != null && dashboard.accountNumber.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        'A/C: ${dashboard.accountNumber}',
                        style: AppTextStyles.bodySecondary,
                      ),
                    ],
                    const SizedBox(height: AppSpacing.md),
                    AppButton(
                      label: 'Latest statement',
                      onPressed: () => showStatementSheet(context),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text('Monthly statements', style: AppTextStyles.subheading),
              const SizedBox(height: AppSpacing.sm),
              statementsAsync.when<Widget>(
                loading: () => const SizedBox(
                  height: 160,
                  child: LoadingIndicator(message: 'Loading statements...'),
                ),
                error: (e, _) => Column(
                  children: [
                    MessageBanner(
                      type: MessageType.error,
                      message: 'Could not load statements: ${apiErrorMessage(e)}',
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    AppButton(
                      label: 'Try Again',
                      isOutlined: true,
                      onPressed: () => ref.invalidate(statementsProvider),
                    ),
                  ],
                ),
                data: (list) {
                  if (list.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                      child: Text(
                        'No monthly statements have been generated yet. They '
                        'appear here as soon as the bank creates them.',
                        style: AppTextStyles.bodySecondary,
                      ),
                    );
                  }
                  return Column(
                    children: [for (final s in list) _tile(context, s)],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tile(BuildContext context, StatementEntity s) {
    return GestureDetector(
      onTap: () => showStatementSheet(context, statement: s),
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: AppSpacing.sm),
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.primaryLight,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.description_outlined, color: AppColors.primary),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.label,
                    style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600),
                  ),
                  if (s.subtitle.isNotEmpty)
                    Text(s.subtitle, style: AppTextStyles.caption),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: AppColors.textSecondary),
          ],
        ),
      ),
    );
  }
}