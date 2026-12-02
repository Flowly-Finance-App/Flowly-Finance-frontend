import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/utils/api_error.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/error_success_widget.dart';
import '../../../../core/widgets/pdf_actions.dart';
import '../../data/datasource/statement_remote_datasource.dart';
import '../../domain/entities/statement_entity.dart';

/// What the customer can do with one statement: open the PDF, share it, or
/// have it e-mailed. [statement] null = "the latest statement".
Future<void> showStatementSheet(BuildContext context, {StatementEntity? statement}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.background,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => _StatementSheet(statement: statement),
  );
}

class _StatementSheet extends ConsumerStatefulWidget {
  final StatementEntity? statement;
  const _StatementSheet({required this.statement});

  @override
  ConsumerState<_StatementSheet> createState() => _StatementSheetState();
}

class _StatementSheetState extends ConsumerState<_StatementSheet> {
  bool _emailing = false;
  String? _emailMessage;
  String? _emailError;

  String get _title => widget.statement?.label ?? 'Latest statement';

  Future<void> _email() async {
    setState(() {
      _emailing = true;
      _emailMessage = null;
      _emailError = null;
    });
    try {
      final message = await ref
          .read(statementRemoteDataSourceProvider)
          .emailStatement(widget.statement);
      if (mounted) setState(() => _emailMessage = message);
    } catch (e) {
      if (mounted) setState(() => _emailError = apiErrorMessage(e));
    } finally {
      if (mounted) setState(() => _emailing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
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
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text(_title, style: AppTextStyles.subheading)),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            if ((widget.statement?.subtitle ?? '').isNotEmpty)
              Text(widget.statement!.subtitle, style: AppTextStyles.bodySecondary),
            const SizedBox(height: AppSpacing.lg),
            PdfActions(
              download: () =>
                  ref.read(statementRemoteDataSourceProvider).downloadPdf(widget.statement),
              shareText: 'Flowly Finance - account statement ($_title)',
              shareSubject: 'Flowly Finance statement',
            ),
            const SizedBox(height: AppSpacing.sm),
            AppButton(
              label: 'Email to me',
              isOutlined: true,
              isLoading: _emailing,
              onPressed: _emailing ? null : _email,
            ),
            if (_emailMessage != null) ...[
              const SizedBox(height: AppSpacing.md),
              MessageBanner(type: MessageType.success, message: _emailMessage!),
            ],
            if (_emailError != null) ...[
              const SizedBox(height: AppSpacing.md),
              MessageBanner(type: MessageType.error, message: _emailError!),
            ],
          ],
        ),
      ),
    );
  }
}