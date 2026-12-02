import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/error_success_widget.dart';
import '../providers/more_actions_provider.dart';

/// Raise a support ticket (POST /support-tickets).
Future<void> showNewTicketSheet(BuildContext parentContext) {
  return showModalBottomSheet<void>(
    context: parentContext,
    isScrollControlled: true,
    backgroundColor: AppColors.background,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => _NewTicketSheet(parentContext: parentContext),
  );
}

class _NewTicketSheet extends ConsumerStatefulWidget {
  final BuildContext parentContext;
  const _NewTicketSheet({required this.parentContext});

  @override
  ConsumerState<_NewTicketSheet> createState() => _NewTicketSheetState();
}

class _NewTicketSheetState extends ConsumerState<_NewTicketSheet> {
  final _formKey = GlobalKey<FormState>();
  final _subjectCtrl = TextEditingController();
  final _messageCtrl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _subjectCtrl.dispose();
    _messageCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _error = null);

    final result = await ref.read(moreActionsProvider.notifier).createTicket(
          subject: _subjectCtrl.text.trim(),
          message: _messageCtrl.text.trim(),
        );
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

  @override
  Widget build(BuildContext context) {
    final busy = ref.watch(moreActionsProvider);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.lg + bottomInset,
        ),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text('Raise a Support Ticket', style: AppTextStyles.subheading),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: busy ? null : () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              Text(
                'Tell us what went wrong. Our team will reply here.',
                style: AppTextStyles.bodySecondary,
              ),
              const SizedBox(height: AppSpacing.lg),
              AppTextField(
                label: 'Subject',
                controller: _subjectCtrl,
                hintText: 'Short summary of the problem',
                prefixIcon: Icons.subject,
                enabled: !busy,
                validator: (v) =>
                    (v ?? '').trim().length < 3 ? 'Enter a subject (at least 3 characters)' : null,
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                label: 'Describe your issue',
                controller: _messageCtrl,
                hintText: 'Give as much detail as you can',
                maxLines: 5,
                enabled: !busy,
                validator: (v) =>
                    (v ?? '').trim().length < 10 ? 'Please describe the issue (at least 10 characters)' : null,
              ),
              if (_error != null) ...[
                const SizedBox(height: AppSpacing.md),
                MessageBanner(type: MessageType.error, message: _error!),
              ],
              const SizedBox(height: AppSpacing.lg),
              AppButton(label: 'Submit Ticket', isLoading: busy, onPressed: _submit),
            ],
          ),
        ),
      ),
    );
  }
}