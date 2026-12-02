import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/utils/json_utils.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/error_success_widget.dart';
import '../../../../core/widgets/pdf_actions.dart';
import '../../../loan/data/repository/loan_management_repository_impl.dart';
import '../../../loan/domain/entities/loan_application_entity.dart';
import '../../../loan/presentation/providers/loan_actions_provider.dart';
import '../../../loan/presentation/providers/loan_management_providers.dart';

/// Displays the full No Due Certificate (NOC) workflow for a closed / fully paid loan:
/// - `notRequested`: prompt & apply modal (with optional requestNote)
/// - `requested`: verification in progress banner
/// - `rejected`: rejection reason + re-apply button
/// - `approved`: official certificate summary, full certificate modal, and PDF download/share
class NocSectionCard extends ConsumerWidget {
  final LoanApplicationEntity loan;

  const NocSectionCard({super.key, required this.loan});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nocAsync = ref.watch(nocDetailsProvider(loan.id));
    final busy = ref.watch(loanActionsProvider);
    final noc = nocAsync.value ?? loan.nocCertificate;

    switch (noc.status) {
      case NocStatus.approved:
        return _approvedCard(context, ref, noc);
      case NocStatus.requested:
        return _requestedCard(noc);
      case NocStatus.rejected:
        return _rejectedCard(context, ref, noc, busy);
      case NocStatus.notRequested:
        return _applyCard(context, ref, noc, busy, isReapply: false);
    }
  }

  Widget _applyCard(
    BuildContext context,
    WidgetRef ref,
    NocCertificateEntity noc,
    bool busy, {
    required bool isReapply,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.successLight,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        border: Border.all(color: AppColors.success.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.verified_outlined, color: AppColors.success, size: 22),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'Loan Fully Paid & Closed!',
                  style: AppTextStyles.subheading.copyWith(color: AppColors.success),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'All EMIs for ${loan.productName} (${loan.applicationNumber}) are completely settled. '
            'You can now apply for your official No Due Certificate (NOC).',
            style: AppTextStyles.bodySecondary,
          ),
          const SizedBox(height: AppSpacing.md),
          AppButton(
            label: isReapply
                ? 'Re-Apply for NOC'
                : 'Apply for No Due Certificate (NOC)',
            isLoading: busy,
            onPressed: busy ? null : () => _openApplyDialog(context, ref),
          ),
        ],
      ),
    );
  }

  Widget _requestedCard(NocCertificateEntity noc) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        border: Border.all(color: AppColors.warning, width: 1.3),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.hourglass_top_rounded, color: AppColors.warning, size: 22),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'NOC Application Under Review',
                  style: AppTextStyles.subheading.copyWith(color: AppColors.warning),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.warningLight,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'Verification in Progress',
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.warning,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Your request for a No Due Certificate is awaiting Admin verification and issuance.',
            style: AppTextStyles.bodySecondary,
          ),
          if (noc.requestedAt != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Requested on: ${formatDate(noc.requestedAt)}',
              style: AppTextStyles.caption,
            ),
          ],
          if (noc.requestNote.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Remarks: ${noc.requestNote}',
              style: AppTextStyles.caption,
            ),
          ],
        ],
      ),
    );
  }

  Widget _rejectedCard(
    BuildContext context,
    WidgetRef ref,
    NocCertificateEntity noc,
    bool busy,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.errorLight,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.warning_amber_rounded, color: AppColors.error, size: 22),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'NOC Application Not Approved',
                  style: AppTextStyles.subheading.copyWith(color: AppColors.error),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            noc.rejectionReason.isNotEmpty
                ? noc.rejectionReason
                : 'Dues reconciliation required or documentation pending.',
            style: AppTextStyles.bodySecondary,
          ),
          const SizedBox(height: AppSpacing.md),
          AppButton(
            label: 'Re-Apply for NOC',
            isLoading: busy,
            onPressed: busy ? null : () => _openApplyDialog(context, ref),
          ),
        ],
      ),
    );
  }

  Widget _approvedCard(
    BuildContext context,
    WidgetRef ref,
    NocCertificateEntity noc,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        border: Border.all(color: AppColors.success, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.workspace_premium_outlined,
                  color: AppColors.success, size: 24),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'Official No Due Certificate (NOC) Approved!',
                  style: AppTextStyles.subheading.copyWith(color: AppColors.success),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          if (noc.certificateNumber.isNotEmpty)
            Text(
              'Certificate Ref: ${noc.certificateNumber}',
              style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w700),
            ),
          if (noc.approvedAt != null)
            Text(
              'Issued on ${formatDate(noc.approvedAt)}',
              style: AppTextStyles.caption,
            ),
          const SizedBox(height: AppSpacing.md),
          AppButton(
            label: 'View Official NOC Certificate',
            isOutlined: true,
            onPressed: () => _showCertificateDialog(context, ref, noc),
          ),
          const SizedBox(height: AppSpacing.sm),
          PdfActions(
            download: () => ref
                .read(loanManagementRepositoryProvider)
                .downloadNocPdf(
                  loan.id,
                  certificateNumber: noc.certificateNumber,
                ),
            shareText:
                'Flowly Finance - Official No Due Certificate (${noc.certificateNumber.isNotEmpty ? noc.certificateNumber : loan.applicationNumber})',
            shareSubject: 'No Due Certificate (NOC)',
          ),
        ],
      ),
    );
  }

  Future<void> _openApplyDialog(BuildContext parentContext, WidgetRef ref) async {
    final controller = TextEditingController();
    final submitted = await showDialog<String?>(
      context: parentContext,
      builder: (dialogCtx) => AlertDialog(
        scrollable: true,
        title: const Text('Apply for No Due Certificate (NOC)'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _infoRow('Loan Account', loan.applicationNumber),
            _infoRow('Facility', loan.productName),
            _infoRow('Sanctioned Principal', formatInr(loan.principal, decimals: 2)),
            _infoRow('Outstanding Dues', '₹0.00 (Zero Due)', highlight: true),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Purpose / Customer Remarks (Optional)',
              style: AppTextStyles.caption.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: AppSpacing.xs),
            TextField(
              controller: controller,
              maxLines: 3,
              decoration: const InputDecoration(
                hintText: 'e.g. Required for vehicle hypothecation release or personal records',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(null),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogCtx).pop(controller.text.trim()),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              minimumSize: const Size(0, 42),
            ),
            child: const Text('Submit NOC Request'),
          ),
        ],
      ),
    );
    controller.dispose();

    if (submitted == null || !parentContext.mounted) return;

    final result = await ref.read(loanActionsProvider.notifier).applyForNoc(
          loan.id,
          requestNote: submitted,
        );
    if (!parentContext.mounted) return;

    showAppSnackBar(
      parentContext,
      message: result.message,
      type: result.ok ? MessageType.success : MessageType.error,
    );
  }

  Future<void> _showCertificateDialog(
    BuildContext parentContext,
    WidgetRef ref,
    NocCertificateEntity noc,
  ) {
    return showDialog<void>(
      context: parentContext,
      builder: (dialogCtx) => AlertDialog(
        scrollable: true,
        title: const Text('Flowly Finance Bank — Official NOC'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.successLight,
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                border: Border.all(color: AppColors.success.withValues(alpha: 0.4)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'NO DUE CERTIFICATE (NOC)',
                    style: AppTextStyles.bodyBold.copyWith(color: AppColors.success),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Certified that the loan facility below has been fully repaid with zero outstanding dues.',
                    style: AppTextStyles.caption,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            if (noc.certificateNumber.isNotEmpty)
              _infoRow('Certificate Ref', noc.certificateNumber),
            _infoRow('Issue Date', formatDate(noc.approvedAt)),
            if (noc.customerName.isNotEmpty)
              _infoRow('Borrower Name', noc.customerName),
            _infoRow('Loan Facility No', loan.applicationNumber),
            _infoRow(
              'Sanctioned Principal',
              formatInr(
                noc.loanAmount > 0 ? noc.loanAmount : loan.principal,
                decimals: 2,
              ),
            ),
            if (noc.fullyPaidAt != null)
              _infoRow('Closure Date', formatDate(noc.fullyPaidAt)),
            _infoRow('Balance Due', '₹0.00 (NIL / ZERO DUE)', highlight: true),
            if (noc.approvedByName.isNotEmpty)
              _infoRow('Approved By', noc.approvedByName),
            if (noc.adminRemarks.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              Text('Admin Remarks', style: AppTextStyles.caption),
              const SizedBox(height: 2),
              Text(noc.adminRemarks, style: AppTextStyles.bodySecondary),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _infoRow(String label, String value, {bool highlight = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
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
                color: highlight ? AppColors.success : AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
