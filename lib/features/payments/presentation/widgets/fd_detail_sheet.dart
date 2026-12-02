import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/utils/json_utils.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/error_success_widget.dart';
import '../../domain/entities/fixed_deposit_entity.dart';
import '../providers/savings_fd_actions_provider.dart';
import 'sf_common_widgets.dart';

/// Colour used for an FD's status chip.
Color fdKindColor(FdKind kind) {
  switch (kind) {
    case FdKind.active:
      return AppColors.success;
    case FdKind.pending:
    case FdKind.needsInfo:
      return AppColors.warning;
    case FdKind.rejected:
      return AppColors.error;
    case FdKind.closed:
      return AppColors.textSecondary;
  }
}

/// Details of one FD, with Close early (POST /deposits/fd/:id/close) and, when
/// the reviewer asked for more details, Send information
/// (POST /deposits/fd/:id/submit-info).
Future<void> showFdDetailSheet(BuildContext parentContext, FixedDepositEntity fd) {
  return showSfSheet(
    parentContext,
    builder: (_) => _FdDetailSheet(parentContext: parentContext, fd: fd),
  );
}

class _FdDetailSheet extends ConsumerStatefulWidget {
  final BuildContext parentContext;
  final FixedDepositEntity fd;

  const _FdDetailSheet({required this.parentContext, required this.fd});

  @override
  ConsumerState<_FdDetailSheet> createState() => _FdDetailSheetState();
}

class _FdDetailSheetState extends ConsumerState<_FdDetailSheet> {
  final _infoCtrl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _infoCtrl.dispose();
    super.dispose();
  }

  Future<void> _finish(SavingsFdActionResult result) async {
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

  Future<void> _close() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Close this FD?'),
        content: const Text(
          'Closing before maturity may change the interest you receive. '
          'This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Keep FD'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Close FD'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _error = null);
    final result =
        await ref.read(savingsFdActionsProvider.notifier).closeFd(widget.fd.id);
    await _finish(result);
  }

  Future<void> _sendInfo() async {
    final text = _infoCtrl.text.trim();
    if (text.isEmpty) {
      setState(() => _error = 'Please write the information to send.');
      return;
    }
    setState(() => _error = null);
    final result = await ref
        .read(savingsFdActionsProvider.notifier)
        .submitFdInfo(id: widget.fd.id, message: text);
    await _finish(result);
  }

  @override
  Widget build(BuildContext context) {
    final fd = widget.fd;
    final busy = ref.watch(savingsFdActionsProvider);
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
                Expanded(child: Text(fd.schemeName, style: AppTextStyles.subheading)),
                SfStatusChip(label: fd.kindLabel, color: fdKindColor(fd.kind)),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: busy ? null : () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            SfCard(
              child: Column(
                children: [
                  SfInfoRow(
                    label: 'Deposit amount',
                    value: formatInr(fd.principal, decimals: 2),
                    bold: true,
                  ),
                  if (fd.interestRate > 0)
                    SfInfoRow(
                      label: 'Interest rate',
                      value: '${fd.interestRate.toStringAsFixed(2)}% p.a.',
                    ),
                  if (fd.tenureMonths > 0)
                    SfInfoRow(label: 'Tenure', value: tenureLabel(fd.tenureMonths)),
                  if (fd.maturityAmount > 0)
                    SfInfoRow(
                      label: 'Maturity amount',
                      value: formatInr(fd.maturityAmount, decimals: 2),
                    ),
                  SfInfoRow(label: 'Start date', value: formatDate(fd.startDate)),
                  SfInfoRow(label: 'Maturity date', value: formatDate(fd.maturityDate)),
                ],
              ),
            ),
            if (fd.canSubmitInfo) ...[
              if (fd.infoNote.isNotEmpty) ...[
                MessageBanner(type: MessageType.warning, message: fd.infoNote),
                const SizedBox(height: AppSpacing.md),
              ],
              AppTextField(
                label: 'Send the requested information',
                hintText: 'Type your reply to the reviewer',
                controller: _infoCtrl,
                maxLines: 4,
                enabled: !busy,
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.md),
              MessageBanner(type: MessageType.error, message: _error!),
            ],
            if (fd.canSubmitInfo) ...[
              const SizedBox(height: AppSpacing.lg),
              AppButton(label: 'Send information', isLoading: busy, onPressed: _sendInfo),
            ],
            if (fd.canClose) ...[
              const SizedBox(height: AppSpacing.lg),
              AppButton(
                label: 'Close FD early',
                isOutlined: true,
                isLoading: busy,
                onPressed: _close,
              ),
            ],
          ],
        ),
      ),
    );
  }
}