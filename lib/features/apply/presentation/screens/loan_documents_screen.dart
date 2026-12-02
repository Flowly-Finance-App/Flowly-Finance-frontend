import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/utils/multipart_utils.dart';
import '../../../../core/widgets/app_button.dart';
import '../providers/apply_loan_form_provider.dart';
import '../widgets/apply_step_header.dart';
import 'review_submit_apply_screen.dart';

/// Step 5 - "Documents": the customer uploads every document the chosen loan
/// product asks for (the list comes from the backend product).
class LoanDocumentsScreen extends ConsumerStatefulWidget {
  const LoanDocumentsScreen({super.key});

  @override
  ConsumerState<LoanDocumentsScreen> createState() => _LoanDocumentsScreenState();
}

class _LoanDocumentsScreenState extends ConsumerState<LoanDocumentsScreen> {
  final ImagePicker _picker = ImagePicker();

  void _snack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _pick(String label, ImageSource source) async {
    try {
      final file = await _picker.pickImage(
        source: source,
        imageQuality: 80,
        maxWidth: 1800,
      );
      if (file == null || !mounted) return;

      if (await file.length() > kMaxUploadBytes) {
        if (!mounted) return;
        _snack('That file is larger than 8 MB. Please choose a smaller one.');
        return;
      }

      // Always work with a brand-new file path: the picker may return the same
      // path for a different picture, which would keep showing (and uploading)
      // the old one.
      final freshPath = await makeUniqueCopy(file.path, label: label);
      if (!mounted) return;

      final previousPath = ref.read(applyLoanFormProvider).documents[label];
      ref.read(applyLoanFormProvider.notifier).setDocument(label, freshPath);

      // Forget the cached preview of the replaced picture.
      if (previousPath != null && previousPath.isNotEmpty) {
        FileImage(File(previousPath)).evict();
      }
    } catch (_) {
      if (!mounted) return;
      _snack('Could not open the camera or gallery. Check the app permissions.');
    }
  }

  void _chooseSource(String label) {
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
                _pick(label, ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _pick(label, ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }

  void _next() {
    final missing = ref.read(applyLoanFormProvider).missingDocuments;
    if (missing.isNotEmpty) {
      _snack('Please upload: ${missing.join(', ')}');
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(builder: (context) => const ReviewSubmitApplyScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final form = ref.watch(applyLoanFormProvider);
    final labels = form.effectiveRequiredDocuments;
    final uploaded = labels.where((l) => (form.documents[l] ?? '').isNotEmpty).length;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        title: Text('Documents', style: AppTextStyles.subheading),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: AppColors.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.lg),
                children: [
                  const ApplyStepHeader(step: 5),
                  Text('Upload required documents', style: AppTextStyles.subheading),
                  const SizedBox(height: 4),
                  Text(
                    'Use clear photos (JPG or PNG, up to 8 MB each). '
                    '$uploaded of ${labels.length} uploaded.',
                    style: AppTextStyles.bodySecondary,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  for (final label in labels) _docCard(label, form.documents[label] ?? ''),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: AppButton(label: 'Next', onPressed: _next),
            ),
          ],
        ),
      ),
    );
  }

  Widget _docCard(String label, String path) {
    final hasFile = path.isNotEmpty;
    final fileName = path.split(RegExp(r'[/\\]')).last;
    final isImage = hasFile &&
        !path.toLowerCase().endsWith('.pdf');

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(
          color: hasFile ? AppColors.success : AppColors.border,
        ),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            child: SizedBox(
              width: 48,
              height: 48,
              child: isImage
                  ? Image.file(
                      File(path),
                      key: ValueKey(path),
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stack) => _fileIcon(hasFile),
                    )
                  : _fileIcon(hasFile),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                Text(
                  hasFile ? fileName : 'Required',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.caption.copyWith(
                    color: hasFile ? AppColors.success : AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          if (hasFile) ...[
            IconButton(
              tooltip: 'Replace',
              icon: const Icon(Icons.refresh, size: 20),
              onPressed: () => _chooseSource(label),
            ),
            IconButton(
              tooltip: 'Remove',
              icon: const Icon(Icons.close, size: 20),
              onPressed: () =>
                  ref.read(applyLoanFormProvider.notifier).removeDocument(label),
            ),
          ] else
            OutlinedButton(
              onPressed: () => _chooseSource(label),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 40),
                foregroundColor: AppColors.primary,
                side: const BorderSide(color: AppColors.primary),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              child: const Text('Upload'),
            ),
        ],
      ),
    );
  }

  Widget _fileIcon(bool hasFile) {
    return Container(
      color: AppColors.primary.withValues(alpha: 0.1),
      child: Icon(
        hasFile ? Icons.check_circle : Icons.description_outlined,
        color: hasFile ? AppColors.success : AppColors.primary,
      ),
    );
  }
}