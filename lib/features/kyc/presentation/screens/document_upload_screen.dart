import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/widgets/app_button.dart';
import '../../domain/entities/kyc_entity.dart';
import '../providers/document_upload_provider.dart';
import '../providers/kyc_form_provider.dart';
import '../../../../core/widgets/app_text_field.dart';
import 'review_submit_screen.dart';

class DocumentUploadScreen extends ConsumerStatefulWidget {
  const DocumentUploadScreen({super.key});

  @override
  ConsumerState<DocumentUploadScreen> createState() => _DocumentUploadScreenState();
}

class _DocumentUploadScreenState extends ConsumerState<DocumentUploadScreen> {
  final ImagePicker _picker = ImagePicker();
  final TextEditingController _idNumberController = TextEditingController();
  final TextEditingController _panNumberController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _idNumberController.text = ref.read(kycFormProvider).idNumber;
    _idNumberController.addListener(() {
      ref.read(kycFormProvider.notifier).updateIdNumber(_idNumberController.text);
    });
    _panNumberController.text = ref.read(kycFormProvider).panNumber;
    _panNumberController.addListener(() {
      ref.read(kycFormProvider.notifier).updatePanNumber(_panNumberController.text);
    });
  }

  @override
  void dispose() {
    _idNumberController.dispose();
    _panNumberController.dispose();
    super.dispose();
  }

  String _idNumberLabel(IdentityDocType type) {
    switch (type) {
      case IdentityDocType.aadhaar:
        return 'Aadhaar number';
      case IdentityDocType.pan:
        return 'PAN number';
      case IdentityDocType.passport:
        return 'Passport number';
      case IdentityDocType.drivingLicence:
        return 'Licence number';
    }
  }

  String _idNumberHint(IdentityDocType type) {
    switch (type) {
      case IdentityDocType.aadhaar:
        return '12-digit number';
      case IdentityDocType.pan:
        return 'ABCDE1234F';
      case IdentityDocType.passport:
        return 'A1234567';
      case IdentityDocType.drivingLicence:
        return 'Licence number';
    }
  }

  /// Returns an error message, or null when the number looks valid.
  String? _validateIdNumber(IdentityDocType type, String raw) {
    final value = raw.replaceAll(' ', '').toUpperCase();
    switch (type) {
      case IdentityDocType.aadhaar:
        return RegExp(r'^\d{12}$').hasMatch(value)
            ? null
            : 'Enter a valid 12-digit Aadhaar number';
      case IdentityDocType.pan:
        return RegExp(r'^[A-Z]{5}[0-9]{4}[A-Z]$').hasMatch(value)
            ? null
            : 'Enter a valid PAN number (e.g. ABCDE1234F)';
      case IdentityDocType.passport:
        return RegExp(r'^[A-Z][0-9]{7}$').hasMatch(value)
            ? null
            : 'Enter a valid passport number (e.g. A1234567)';
      case IdentityDocType.drivingLicence:
        return 'Driving licence is not supported yet. Please choose Aadhaar, PAN or Passport.';
    }
  }

  String _docLabel(IdentityDocType type) {
    switch (type) {
      case IdentityDocType.aadhaar:
        return 'Aadhaar';
      case IdentityDocType.pan:
        return 'PAN';
      case IdentityDocType.passport:
        return 'Passport';
      case IdentityDocType.drivingLicence:
        return 'Driving licence';
    }
  }

  Future<void> _pickImage({
    required bool isFront,
    required bool isBack,
    required bool isSelfie,
    bool isPan = false,
  }) async {
    ImageSource? source;

    if (isSelfie) {
      source = ImageSource.camera;
    } else {
      source = await showModalBottomSheet<ImageSource>(
        context: context,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (context) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: AppSpacing.md),
              Text('Select Image Source', style: AppTextStyles.subheading),
              const SizedBox(height: AppSpacing.md),
              ListTile(
                leading: const Icon(Icons.camera_alt_outlined, color: AppColors.primary),
                title: const Text('Camera'),
                onTap: () => Navigator.of(context).pop(ImageSource.camera),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined, color: AppColors.primary),
                title: const Text('Gallery'),
                onTap: () => Navigator.of(context).pop(ImageSource.gallery),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
          ),
        ),
      );
    }

    if (source == null) return;

    final pickedFile = await _picker.pickImage(
      source: source,
      preferredCameraDevice: isSelfie ? CameraDevice.front : CameraDevice.rear,
      imageQuality: 80,
      maxWidth: 1920,
      maxHeight: 1920,
    );

    if (pickedFile == null) return;

    final file = File(pickedFile.path);
    if (!await file.exists() || await file.length() == 0) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Selected image is invalid or empty. Please try again.')),
      );
      return;
    }
    final notifier = ref.read(documentUploadProvider.notifier);

    if (isPan) {
      notifier.setPanImage(file);
    } else if (isFront) {
      notifier.setFrontImage(file);
    } else if (isBack) {
      notifier.setBackImage(file);
    } else if (isSelfie) {
      notifier.setSelfieImage(file);
    }
  }

   void _handleContinue() {
    final doc = ref.read(documentUploadProvider).value;
    if (doc == null) return;

    final missingBack = doc.needsBackSide && doc.backImage == null;

    final idError = _validateIdNumber(doc.docType, _idNumberController.text);
    if (idError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(idError)),
      );
      return;
    }

    if (doc.needsPanCard) {
      final panError = _validateIdNumber(
        IdentityDocType.pan,
        _panNumberController.text,
      );
      if (panError != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(panError)),
        );
        return;
      }
      ref.read(kycFormProvider.notifier).updatePanNumber(
            _panNumberController.text.replaceAll(' ', '').toUpperCase(),
          );
    }

    // Store the cleaned number (no spaces, upper case) for the API call.
    ref.read(kycFormProvider.notifier).updateIdNumber(
          _idNumberController.text.replaceAll(' ', '').toUpperCase(),
        );

    final missingPan = doc.needsPanCard && doc.panImage == null;

    if (doc.frontImage == null || missingBack || missingPan || doc.selfieImage == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please complete all required uploads')),
      );
      return;
    }

    Navigator.of(context).push(
      MaterialPageRoute(builder: (context) => const ReviewSubmitScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final docAsync = ref.watch(documentUploadProvider);
    final doc = docAsync.value ?? const DocumentUploadState();
    final isLoading = docAsync.isLoading;
    final label = _docLabel(doc.docType);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        title: Text('Upload documents', style: AppTextStyles.subheading),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: AppColors.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppTextField(
                label: _idNumberLabel(doc.docType),
                hintText: _idNumberHint(doc.docType),
                controller: _idNumberController,
                keyboardType: TextInputType.text,
              ),
              if (doc.needsPanCard) ...[
                const SizedBox(height: AppSpacing.md),
                AppTextField(
                  label: 'PAN number',
                  hintText: 'ABCDE1234F',
                  controller: _panNumberController,
                  keyboardType: TextInputType.text,
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              _buildUploadTile(
                title: '$label - front side',
                image: doc.frontImage,
                onTap: () => _pickImage(isFront: true, isBack: false, isSelfie: false),
                onRemove: () => ref.read(documentUploadProvider.notifier).removeFrontImage(),
                icon: Icons.badge_outlined,
              ),
              if (doc.needsBackSide) ...[
                const SizedBox(height: AppSpacing.md),
                _buildUploadTile(
                  title: '$label - back side',
                  image: doc.backImage,
                  onTap: () => _pickImage(isFront: false, isBack: true, isSelfie: false),
                  onRemove: () => ref.read(documentUploadProvider.notifier).removeBackImage(),
                  icon: Icons.badge_outlined,
                ),
              ],
              if (doc.needsPanCard) ...[
                const SizedBox(height: AppSpacing.md),
                _buildUploadTile(
                  title: 'PAN card',
                  image: doc.panImage,
                  onTap: () => _pickImage(
                    isFront: false,
                    isBack: false,
                    isSelfie: false,
                    isPan: true,
                  ),
                  onRemove: () => ref.read(documentUploadProvider.notifier).removePanImage(),
                  icon: Icons.credit_card_outlined,
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              _buildUploadTile(
                title: 'Live selfie',
                subtitleWhenEmpty: 'Tap to open camera',
                image: doc.selfieImage,
                onTap: () => _pickImage(isFront: false, isBack: false, isSelfie: true),
                onRemove: () => ref.read(documentUploadProvider.notifier).removeSelfieImage(),
                icon: Icons.camera_alt_outlined,
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                'Make sure all four corners of the document are visible and text is readable. Your selfie is used only to match your face against the ID Photo.',
                style: AppTextStyles.caption,
              ),
              const SizedBox(height: AppSpacing.xl),
              AppButton(
                label: 'Continue',
                onPressed: _handleContinue,
                isLoading: isLoading,
              ),
              const SizedBox(height: AppSpacing.lg),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildUploadTile({
    required String title,
    String? subtitleWhenEmpty,
    required File? image,
    required VoidCallback onTap,
    required VoidCallback onRemove,
    required IconData icon,
  }) {
    final isUploaded = image != null;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: isUploaded ? AppColors.success.withValues(alpha: 0.12) : AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(
          color: isUploaded ? AppColors.success.withValues(alpha: 0.4) : AppColors.divider,
        ),
      ),
      child: Row(
        children: [
          if (isUploaded)
            ClipRRect(
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
              child: Image.file(image, width: 44, height: 44, fit: BoxFit.cover),
            )
          else
            Icon(icon, color: AppColors.textSecondary, size: 22),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: GestureDetector(
              onTap: onTap,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTextStyles.body.copyWith(
                      fontWeight: FontWeight.w600,
                      color: isUploaded ? AppColors.success : AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    isUploaded ? 'Uploaded — tap to replace' : (subtitleWhenEmpty ?? 'Tap to upload'),
                    style: AppTextStyles.caption,
                  ),
                ],
              ),
            ),
          ),
          if (isUploaded)
            IconButton(
              icon: const Icon(Icons.close, color: AppColors.textSecondary, size: 20),
              onPressed: onRemove,
            ),
        ],
      ),
    );
  }
}