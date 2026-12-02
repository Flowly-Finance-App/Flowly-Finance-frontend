import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/utils/json_utils.dart';
import '../../../../core/utils/multipart_utils.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/error_success_widget.dart';
import '../../../../core/widgets/loading_indicator.dart';
import '../../domain/entities/loan_application_entity.dart';
import '../../domain/entities/loan_document_upload.dart';
import '../providers/loan_actions_provider.dart';
import '../providers/loan_management_providers.dart';
import '../widgets/esign_dialog.dart';
import '../widgets/loan_status_chip.dart';
import 'loan_details_screen.dart';

/// Tracks one loan application and lets the customer do whatever the current
/// stage needs: upload documents, accept the sanction letter, e-sign.
class LoanApplicationTrackerScreen extends ConsumerStatefulWidget {
  final String applicationId;
  const LoanApplicationTrackerScreen({super.key, required this.applicationId});

  @override
  ConsumerState<LoanApplicationTrackerScreen> createState() =>
      _LoanApplicationTrackerScreenState();
}

class _LoanApplicationTrackerScreenState
    extends ConsumerState<LoanApplicationTrackerScreen> {
  final ImagePicker _picker = ImagePicker();
  final List<LoanDocumentUpload> _picked = [];

  static const _steps = [
    'Applied',
    'Review',
    'Sanction',
    'E-Sign',
    'Disbursal',
    'Active',
  ];

  int _stepIndex(LoanStage stage) {
    switch (stage) {
      case LoanStage.underReview:
      case LoanStage.documentsRequired:
        return 1;
      case LoanStage.approved:
      case LoanStage.sanctioned:
        return 2;
      case LoanStage.awaitingEsign:
        return 3;
      case LoanStage.awaitingDisbursal:
        return 4;
      case LoanStage.active:
      case LoanStage.closed:
        return 5;
      case LoanStage.rejected:
      case LoanStage.cancelled:
        return 1;
    }
  }

  Future<void> _pickDocument(ImageSource source) async {
    try {
      final file = await _picker.pickImage(source: source, imageQuality: 85);
      if (file == null || !mounted) return;
      final label = 'Document ${_picked.length + 1}';
      // New unique path per pick, so a picture can never be mistaken for an
      // earlier one that had the same temporary path or file name.
      final freshPath = await makeUniqueCopy(file.path, label: label);
      if (!mounted) return;
      setState(() {
        _picked.add(LoanDocumentUpload(label: label, filePath: freshPath));
      });
    } catch (_) {
      if (!mounted) return;
      showAppSnackBar(context, message: 'Could not open the camera or gallery.');
    }
  }

  void _chooseSource() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      builder: (sheetContext) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take a photo'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _pickDocument(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _pickDocument(ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _upload(LoanApplicationEntity app) async {
    final result = await ref.read(loanActionsProvider.notifier).uploadDocuments(
          applicationId: app.id,
          files: List<LoanDocumentUpload>.from(_picked),
          isResubmission: app.canUploadDocuments,
        );
    if (!mounted) return;
    if (result.ok) setState(() => _picked.clear());
    showAppSnackBar(
      context,
      message: result.message,
      type: result.ok ? MessageType.success : MessageType.error,
    );
  }

  Future<void> _accept(LoanApplicationEntity app) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Accept sanction letter?'),
        content: Text(
          'You are accepting a loan of ${formatInr(app.principal)}'
          '${app.interestRate > 0 ? ' at ${app.interestRate.toStringAsFixed(2)}% p.a.' : ''}'
          '${app.tenureMonths > 0 ? ' for ${app.tenureMonths} months' : ''}.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Accept'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final result =
        await ref.read(loanActionsProvider.notifier).acceptSanction(app.id);
    if (!mounted) return;
    showAppSnackBar(
      context,
      message: result.message,
      type: result.ok ? MessageType.success : MessageType.error,
    );
  }

  /// Guards against a double tap opening two e-sign dialogs at once.
  bool _signing = false;

  Future<void> _esign(LoanApplicationEntity app) async {
    if (_signing) return;
    _signing = true;
    try {
      // Returns only after the dialog has completely closed.
      final name = await showEsignDialog(context);
      if (name == null || !mounted) return;

      final result = await ref
          .read(loanActionsProvider.notifier)
          .esign(applicationId: app.id, signerName: name);
      if (!mounted) return;
      showAppSnackBar(
        context,
        message: result.message,
        type: result.ok ? MessageType.success : MessageType.error,
      );
    } finally {
      _signing = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final appsAsync = ref.watch(loanApplicationsProvider);
    final busy = ref.watch(loanActionsProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        centerTitle: true,
        title: Text('Application Status', style: AppTextStyles.subheading),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: AppColors.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: appsAsync.when(
          loading: () => const LoadingIndicator(message: 'Loading application...'),
          error: (error, _) => Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: MessageBanner(
              type: MessageType.error,
              message: 'Could not load application: $error',
            ),
          ),
          data: (apps) {
            LoanApplicationEntity? app;
            for (final item in apps) {
              if (item.id == widget.applicationId) app = item;
            }
            if (app == null) {
              return Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: const MessageBanner(
                  type: MessageType.warning,
                  message: 'This application could not be found.',
                ),
              );
            }
            return RefreshIndicator(
              onRefresh: () => ref.read(loanApplicationsProvider.notifier).refresh(),
              child: _body(app, busy),
            );
          },
        ),
      ),
    );
  }

  Widget _body(LoanApplicationEntity app, bool busy) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        _summaryCard(app),
        const SizedBox(height: AppSpacing.lg),
        if (app.stage == LoanStage.rejected || app.stage == LoanStage.cancelled)
          MessageBanner(
            type: MessageType.error,
            message: app.remarks.isNotEmpty
                ? app.remarks
                : 'This application was ${app.stage.label.toLowerCase()}.',
          )
        else ...[
          Text('Progress', style: AppTextStyles.subheading),
          const SizedBox(height: AppSpacing.sm),
          _timeline(_stepIndex(app.stage)),
        ],
        const SizedBox(height: AppSpacing.lg),
        ..._actions(app, busy),
      ],
    );
  }

  Widget _summaryCard(LoanApplicationEntity app) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  app.productName,
                  style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              LoanStatusChip(stage: app.stage),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          _row('Application No.', app.applicationNumber),
          _row('Applied On', formatDate(app.appliedOn)),
          _row('Requested Amount', formatInr(app.requestedAmount)),
          if (app.sanctionedAmount > 0)
            _row('Sanctioned Amount', formatInr(app.sanctionedAmount)),
          if (app.interestRate > 0)
            _row('Interest Rate', '${app.interestRate.toStringAsFixed(2)}% p.a.'),
          if (app.tenureMonths > 0) _row('Tenure', '${app.tenureMonths} months'),
          if (app.emiAmount > 0) _row('EMI', formatInr(app.emiAmount)),
        ],
      ),
    );
  }

  Widget _timeline(int current) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          for (var i = 0; i < _steps.length; i++)
            Row(
              children: [
                Column(
                  children: [
                    Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i <= current ? AppColors.primary : AppColors.divider,
                      ),
                      child: Icon(
                        i < current ? Icons.check : Icons.circle,
                        size: i < current ? 14 : 8,
                        color: i <= current ? Colors.white : AppColors.textHint,
                      ),
                    ),
                    if (i != _steps.length - 1)
                      Container(
                        width: 2,
                        height: 22,
                        color: i < current ? AppColors.primary : AppColors.divider,
                      ),
                  ],
                ),
                const SizedBox(width: AppSpacing.md),
                Padding(
                  padding: EdgeInsets.only(
                    bottom: i == _steps.length - 1 ? 0 : 22,
                  ),
                  child: Text(
                    _steps[i],
                    style: AppTextStyles.body.copyWith(
                      fontWeight: i == current ? FontWeight.w700 : FontWeight.w400,
                      color: i <= current
                          ? AppColors.textPrimary
                          : AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  List<Widget> _actions(LoanApplicationEntity app, bool busy) {
    switch (app.stage) {
      case LoanStage.underReview:
        return [
          const MessageBanner(
            type: MessageType.warning,
            message: 'Your application is being reviewed. We will notify you '
                'as soon as there is an update.',
          ),
        ];
      case LoanStage.documentsRequired:
        return [
          MessageBanner(
            type: MessageType.warning,
            message: app.remarks.isNotEmpty
                ? app.remarks
                : 'More documents are needed to continue your application.',
          ),
          if (app.requestedDocuments.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Text('Requested documents', style: AppTextStyles.bodyBold),
            for (final doc in app.requestedDocuments)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('\u2022 $doc', style: AppTextStyles.body),
              ),
          ],
          const SizedBox(height: AppSpacing.md),
          ..._uploadSection(app, busy),
        ];
      case LoanStage.approved:
        return [
          const MessageBanner(
            type: MessageType.success,
            message: 'Your application has been approved. We are preparing your '
                'sanction letter - you will be able to accept it here as soon '
                'as it is ready.',
          ),
        ];
      case LoanStage.sanctioned:
        return [
          const MessageBanner(
            type: MessageType.success,
            message: 'Good news! Your loan has been sanctioned. Review the '
                'terms above and accept the sanction letter to continue.',
          ),
          const SizedBox(height: AppSpacing.md),
          AppButton(
            label: 'Accept Sanction Letter',
            isLoading: busy,
            onPressed: () => _accept(app),
          ),
        ];
      case LoanStage.awaitingEsign:
        return [
          const MessageBanner(
            type: MessageType.warning,
            message: 'Sign the loan agreement electronically to get your '
                'loan disbursed.',
          ),
          const SizedBox(height: AppSpacing.md),
          AppButton(
            label: 'E-Sign Agreement',
            isLoading: busy,
            onPressed: () => _esign(app),
          ),
        ];
      case LoanStage.awaitingDisbursal:
        return [
          const MessageBanner(
            type: MessageType.success,
            message: 'Agreement signed. Your loan will be disbursed to your '
                'account shortly.',
          ),
        ];
      case LoanStage.active:
      case LoanStage.closed:
        return [
          AppButton(
            label: 'View Loan & EMI Details',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => LoanDetailsScreen(loanId: app.id),
              ),
            ),
          ),
        ];
      case LoanStage.rejected:
      case LoanStage.cancelled:
        return const [];
    }
  }

  List<Widget> _uploadSection(LoanApplicationEntity app, bool busy) {
    return [
      Text('Your documents', style: AppTextStyles.subheading),
      const SizedBox(height: AppSpacing.sm),
      for (var i = 0; i < _picked.length; i++)
        Container(
          margin: const EdgeInsets.only(bottom: AppSpacing.sm),
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              const Icon(Icons.description_outlined, color: AppColors.textSecondary),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  _picked[i].filePath.split(RegExp(r'[/\\]')).last,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.body,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close, size: 18),
                onPressed: busy ? null : () => setState(() => _picked.removeAt(i)),
              ),
            ],
          ),
        ),
      OutlinedButton.icon(
        onPressed: busy ? null : _chooseSource,
        icon: const Icon(Icons.add_a_photo_outlined),
        label: const Text('Add document'),
        style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
      ),
      const SizedBox(height: AppSpacing.md),
      AppButton(
        label: 'Upload Documents',
        isLoading: busy,
        onPressed: _picked.isEmpty ? null : () => _upload(app),
      ),
    ];
  }

  Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: AppTextStyles.bodySecondary),
          const SizedBox(width: AppSpacing.sm),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}