import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../auth/data/repository/auth_repository_impl.dart';
import '../../../auth/presentation/controllers/login_controller.dart';
import '../../../home/presentation/providers/dashboard_provider.dart';
import '../../data/datasource/kyc_remote_datasource.dart';
import '../providers/kyc_status_provider.dart';
import '../providers/video_kyc_provider.dart';
import '../widgets/kyc_formatters.dart';
import 'verification_progress_screen.dart';
import 'video_kyc_screen.dart';

class KycScreen extends ConsumerStatefulWidget {
  const KycScreen({super.key});

  @override
  ConsumerState<KycScreen> createState() => _KycScreenState();
}

class _KycScreenState extends ConsumerState<KycScreen> {
  final _formKey = GlobalKey<FormState>();

  String _kycStatus = 'pending';
  Map<String, dynamic>? _kycDetails;
  bool _isInitialLoading = true;
  bool _isRefreshing = false;
  bool _isSubmitting = false;
  bool _isEditingMode = false;

  final _addressController = TextEditingController();
  final _aadhaarController = TextEditingController();
  final _panController = TextEditingController();
  final _dobController = TextEditingController();
  String _gender = 'Male';
  String _idType = 'aadhaar';

  File? _aadhaarFile;
  File? _panFile;
  File? _selfieFile;

  final ImagePicker _picker = ImagePicker();

  String? _errorMessage;
  String? _successMessage;

  @override
  void initState() {
    super.initState();
    _fetchKycStatus(isInitial: true);
  }

  @override
  void dispose() {
    _addressController.dispose();
    _aadhaarController.dispose();
    _panController.dispose();
    _dobController.dispose();
    super.dispose();
  }

  Future<void> _fetchKycStatus({bool isInitial = false}) async {
    if (isInitial && _kycDetails == null) {
      setState(() {
        _isInitialLoading = true;
        _errorMessage = null;
      });
    } else {
      setState(() {
        _isRefreshing = true;
      });
    }

    try {
      final remote = ref.read(kycRemoteDataSourceProvider);
      final raw = await remote.fetchKycStatusRaw();

      final status = (raw['kycStatus'] ?? raw['status'] ?? 'pending').toString();
      final details = raw['kycDetails'] is Map ? Map<String, dynamic>.from(raw['kycDetails']) : raw;

      // Also trigger a refresh of videoKycProvider to fetch any active session
      ref.read(videoKycProvider.notifier).refresh(silent: true);

      if (!mounted) return;
      setState(() {
        _kycStatus = status;
        _kycDetails = details;
        _isInitialLoading = false;
        _isRefreshing = false;

        if (details.isNotEmpty) {
          // Preserve customer entered form data and prevent overwrites during refresh
          if (_addressController.text.trim().isEmpty && details['address'] != null) {
            _addressController.text = details['address'].toString();
          }
          if (_aadhaarController.text.trim().isEmpty && details['idNumber'] != null) {
            _aadhaarController.text = details['idNumber'].toString();
          }
          if (_panController.text.trim().isEmpty && details['extractedData'] is Map && details['extractedData']['panNumber'] != null) {
            _panController.text = details['extractedData']['panNumber'].toString();
          }
          if (_dobController.text.trim().isEmpty && details['dob'] != null) {
            _dobController.text = details['dob'].toString();
          }
          if (details['gender'] != null) {
            final rawGender = details['gender'].toString().trim().toLowerCase();
            if (rawGender == 'male') {
              _gender = 'Male';
            } else if (rawGender == 'female') {
              _gender = 'Female';
            } else if (rawGender == 'other') {
              _gender = 'Other';
            }
          }
          if (details['idType'] != null) {
            final rawType = details['idType'].toString().trim().toLowerCase();
            if (const ['aadhaar', 'pan', 'passport', 'voter_id'].contains(rawType)) {
              _idType = rawType;
            }
          }
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isInitialLoading = false;
        _isRefreshing = false;
        if (_kycDetails == null) {
          _errorMessage = 'Could not load current KYC status: $e';
        }
      });
      // Show non-destructive feedback for refresh failures so the screen remains intact
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text('Failed to update KYC status: $e'),
          backgroundColor: AppColors.error,
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  Future<void> _pickImage(ImageSource source, String type) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        preferredCameraDevice: type == 'selfie' ? CameraDevice.front : CameraDevice.rear,
        imageQuality: 80,
        maxWidth: 1920,
        maxHeight: 1920,
      );
      if (picked == null) return;

      final file = File(picked.path);
      if (!await file.exists() || await file.length() == 0) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Selected image is invalid or empty. Please try again.')),
        );
        return;
      }

      setState(() {
        if (type == 'aadhaar') _aadhaarFile = file;
        if (type == 'pan') _panFile = file;
        if (type == 'selfie') _selfieFile = file;
        _errorMessage = null;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to select file: $e')),
      );
    }
  }

  Future<void> _selectDob() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(now.year - 20, now.month, now.day),
      firstDate: DateTime(1940),
      lastDate: DateTime(now.year - 18, now.month, now.day),
    );
    if (picked != null) {
      setState(() {
        _dobController.text =
            "${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}";
      });
    }
  }

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate()) return;

    final hasExistingAadhaar = _kycDetails?['aadhaarUrl'] != null || _kycDetails?['documentUrl'] != null;
    final hasExistingPan = _kycDetails?['panUrl'] != null;
    final hasExistingSelfie = _kycDetails?['selfieUrl'] != null;

    if (_aadhaarFile == null && !hasExistingAadhaar) {
      setState(() => _errorMessage = 'Please upload your Aadhaar Card document image or PDF.');
      return;
    }

    if (_panFile == null && !hasExistingPan) {
      setState(() => _errorMessage = 'Please upload your PAN Card document image or PDF.');
      return;
    }

    if (_selfieFile == null && !hasExistingSelfie) {
      setState(() => _errorMessage = 'Please capture or upload a clear front-facing Selfie photo.');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
      _successMessage = null;
    });

    try {
      final remote = ref.read(kycRemoteDataSourceProvider);
      final fields = {
        'idType': _idType,
        'idNumber': _aadhaarController.text.replaceAll(' ', '').trim(),
        'panNumber': _panController.text.trim().toUpperCase(),
        'dob': _dobController.text.trim(),
        'gender': _gender,
        'address': _addressController.text.trim(),
      };

      await remote.submitKyc(
        fields: fields,
        aadhaar: _aadhaarFile,
        pan: _panFile,
        selfie: _selfieFile,
        document: _aadhaarFile,
      );

      // Refresh profile to synchronize state
      final user = await ref.read(authRepositoryProvider).getMe();
      ref.read(currentUserProvider.notifier).setUser(user);

      // Invalidate KYC and Dashboard providers
      ref.invalidate(kycDetailsProvider);
      ref.invalidate(kycStatusProvider);
      ref.invalidate(videoKycProvider);
      ref.invalidate(dashboardProvider);

      setState(() {
        _isSubmitting = false;
        _isEditingMode = false;
        _kycStatus = 'under_verification';
        _successMessage = 'KYC documents submitted successfully! Your account is now under review.';
      });

      await _fetchKycStatus(isInitial: false);
    } on DioException catch (e) {
      final data = e.response?.data;
      String msg = 'KYC submission failed. Please verify your details.';
      if (data is Map && data['message'] != null) {
        msg = data['message'].toString();
      }
      setState(() {
        _isSubmitting = false;
        _errorMessage = msg;
      });
    } catch (e) {
      setState(() {
        _isSubmitting = false;
        _errorMessage = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isInitialLoading || (_kycDetails == null && _errorMessage == null)) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.background,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new, color: AppColors.textPrimary),
            onPressed: () => Navigator.of(context).pop(true),
          ),
          title: Text('KYC Verification', style: AppTextStyles.subheading),
        ),
        body: const Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
      );
    }

    if (_kycDetails == null && _errorMessage != null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.background,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new, color: AppColors.textPrimary),
            onPressed: () => Navigator.of(context).pop(true),
          ),
          title: Text('KYC Verification', style: AppTextStyles.subheading),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.cloud_off_rounded, size: 56, color: AppColors.error),
                const SizedBox(height: 16),
                Text('Could Not Load KYC', style: AppTextStyles.heading),
                const SizedBox(height: 8),
                Text(
                  _errorMessage!,
                  textAlign: TextAlign.center,
                  style: AppTextStyles.bodySecondary,
                ),
                const SizedBox(height: 24),
                ElevatedButton.icon(
                  onPressed: () => _fetchKycStatus(isInitial: true),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Try Again'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(0, 48),
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final videoSession = _kycDetails?['videoKycSession'];
    final sessionFromProvider = ref.watch(videoKycProvider).value;
    final showForm = _kycStatus == 'pending' || _kycStatus == 'rejected' || _isEditingMode;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: AppColors.textPrimary),
          onPressed: () => Navigator.of(context).pop(true),
        ),
        title: Text('KYC Identity Verification', style: AppTextStyles.subheading),
        actions: [
          if (_isRefreshing)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.primary,
                  ),
                ),
              ),
            )
          else
            IconButton(
              icon: const Icon(Icons.refresh, color: AppColors.primary),
              tooltip: 'Refresh KYC Status',
              onPressed: () => _fetchKycStatus(isInitial: false),
            ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () => _fetchKycStatus(isInitial: false),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Top guidance note
                Text(
                  'Submit your identification documents to verify your identity, activate your Flowly savings account, and qualify for instant credit.',
                  style: AppTextStyles.bodySecondary.copyWith(fontSize: 13),
                ),

                const SizedBox(height: AppSpacing.md),

                // ---------------- STATUS SUMMARY CARD ----------------
                Container(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  decoration: BoxDecoration(
                    color: _kycStatus == 'verified'
                        ? const Color(0xFFF0FDF4)
                        : _kycStatus == 'rejected'
                            ? const Color(0xFFFEF2F2)
                            : _kycStatus == 'under_verification'
                                ? const Color(0xFFEFF6FF)
                                : const Color(0xFFFFFBEB),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: _kycStatus == 'verified'
                          ? const Color(0xFF86EFAC)
                          : _kycStatus == 'rejected'
                              ? const Color(0xFFFCA5A5)
                              : _kycStatus == 'under_verification'
                                  ? const Color(0xFF93C5FD)
                                  : const Color(0xFFFCD34D),
                      width: 1.2,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: _getStatusBadgeBg(),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              _getStatusIcon(),
                              color: _getStatusTextColor(),
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'VERIFICATION STATUS',
                                  style: AppTextStyles.caption.copyWith(
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.5,
                                    fontSize: 11,
                                  ),
                                ),
                                Text(
                                  _kycStatus.replaceAll('_', ' ').toUpperCase(),
                                  style: AppTextStyles.heading.copyWith(fontSize: 18),
                                  overflow: TextOverflow.ellipsis,
                                  maxLines: 1,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: _getStatusBadgeBg(),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              _getStatusBadgeText(),
                              style: TextStyle(
                                color: _getStatusTextColor(),
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),

                      // Rejection Alert
                      if (_kycStatus == 'rejected' && _kycDetails?['rejectionReason'] != null) ...[
                        const SizedBox(height: AppSpacing.md),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(Icons.info_outline, color: AppColors.error, size: 18),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Reason: ${_kycDetails!['rejectionReason']}',
                                  style: const TextStyle(color: AppColors.error, fontSize: 13, fontWeight: FontWeight.w600),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],

                      // Submitted Documents Chips
                      if (_kycDetails?['aadhaarUrl'] != null || _kycDetails?['panUrl'] != null || _kycDetails?['selfieUrl'] != null) ...[
                        const SizedBox(height: AppSpacing.md),
                        const Divider(color: AppColors.border),
                        const SizedBox(height: 6),
                        Text('Submitted Documents On Record:', style: AppTextStyles.caption.copyWith(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            if (_kycDetails?['aadhaarUrl'] != null || _kycDetails?['documentUrl'] != null)
                              Chip(
                                avatar: const Icon(Icons.check_circle, color: AppColors.success, size: 16),
                                label: const Text('Aadhaar Card', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                                backgroundColor: AppColors.primaryLight,
                              ),
                            if (_kycDetails?['panUrl'] != null)
                              Chip(
                                avatar: const Icon(Icons.check_circle, color: AppColors.success, size: 16),
                                label: const Text('PAN Card', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                                backgroundColor: AppColors.primaryLight,
                              ),
                            if (_kycDetails?['selfieUrl'] != null)
                              Chip(
                                avatar: const Icon(Icons.check_circle, color: AppColors.success, size: 16),
                                label: const Text('Selfie Photo', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                                backgroundColor: AppColors.primaryLight,
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),

                const SizedBox(height: AppSpacing.lg),

                // ---------------- STEPPER PROGRESS TRACKER ----------------
                _buildProgressStepper(),

                const SizedBox(height: AppSpacing.lg),

                // ---------------- VIDEO KYC SESSION CARD ----------------
                if ((videoSession != null && videoSession is Map) ||
                    (sessionFromProvider != null && sessionFromProvider.isActive)) ...[
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    margin: const EdgeInsets.only(bottom: AppSpacing.lg),
                    decoration: BoxDecoration(
                      color: AppColors.primaryLight,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.accent.withValues(alpha: 0.5)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.videocam_rounded, color: AppColors.primary, size: 28),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Video KYC Session Scheduled',
                                style: AppTextStyles.bodyBold.copyWith(color: AppColors.primary),
                                overflow: TextOverflow.ellipsis,
                                maxLines: 1,
                              ),
                              Text(
                                sessionFromProvider?.scheduledAt != null
                                    ? 'Time: ${formatKycDateTime(sessionFromProvider!.scheduledAt)}'
                                    : 'Status: ${(videoSession is Map ? videoSession['status'] : sessionFromProvider?.status ?? 'Scheduled').toString().toUpperCase()}',
                                style: AppTextStyles.caption,
                                overflow: TextOverflow.ellipsis,
                                maxLines: 1,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (context) => const VideoKycScreen(),
                              ),
                            );
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            // Theme sets minimumSize to Size.fromHeight(52) => infinite min width,
                            // which crashes inside a Row. Override it here.
                            minimumSize: const Size(0, 40),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          ),
                          child: const Text('Open Call', style: TextStyle(fontSize: 12, color: Colors.white)),
                        ),
                      ],
                    ),
                  ),
                ],

                // Error Message Banner
                if (_errorMessage != null)
                  Container(
                    padding: const EdgeInsets.all(12),
                    margin: const EdgeInsets.only(bottom: AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.errorLight,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.error_outline, color: AppColors.error, size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(_errorMessage!,
                              style: const TextStyle(color: AppColors.error, fontSize: 13, fontWeight: FontWeight.w600)),
                        ),
                      ],
                    ),
                  ),

                // Success Message Banner
                if (_successMessage != null)
                  Container(
                    padding: const EdgeInsets.all(12),
                    margin: const EdgeInsets.only(bottom: AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.successLight,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.success.withValues(alpha: 0.3)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.check_circle_outline, color: AppColors.success, size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(_successMessage!,
                              style: const TextStyle(color: AppColors.success, fontSize: 13, fontWeight: FontWeight.w600)),
                        ),
                      ],
                    ),
                  ),

                // ---------------- STATUS VIEW vs FORM VIEW ----------------
                if (_kycStatus == 'under_verification' && !_isEditingMode) ...[
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      children: [
                        const Icon(Icons.access_time_rounded, color: AppColors.primary, size: 48),
                        const SizedBox(height: 12),
                        Text(
                          'Documents Under Review',
                          style: AppTextStyles.heading.copyWith(fontSize: 20, color: AppColors.primary),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Our verification team is inspecting your submitted Aadhaar, PAN, and Selfie documents. Once approved, your bank account and loan facilities will activate immediately.',
                          style: AppTextStyles.bodySecondary.copyWith(fontSize: 13),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            OutlinedButton.icon(
                              onPressed: () => _fetchKycStatus(isInitial: false),
                              icon: const Icon(Icons.refresh, size: 16),
                              label: const Text('Refresh Status'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.primary,
                                side: const BorderSide(color: AppColors.primary),
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(builder: (context) => const VideoKycScreen()),
                                );
                              },
                              icon: const Icon(Icons.videocam_outlined, size: 16),
                              label: const Text('Video KYC'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.primary,
                                side: const BorderSide(color: AppColors.primary),
                              ),
                            ),
                            TextButton.icon(
                              onPressed: () => setState(() => _isEditingMode = true),
                              icon: const Icon(Icons.edit_outlined, size: 16),
                              label: const Text('Edit / Re-upload'),
                              style: TextButton.styleFrom(
                                foregroundColor: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(builder: (context) => const VerificationProgressScreen()),
                            );
                          },
                          icon: const Icon(Icons.timeline_rounded, size: 16),
                          label: const Text('Track Full Verification Journey'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.accent,
                            side: const BorderSide(color: AppColors.accent),
                          ),
                        ),
                      ],
                    ),
                  ),
                ] else if (_kycStatus == 'verified') ...[
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF0FDF4),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFF86EFAC)),
                    ),
                    child: Column(
                      children: [
                        const Icon(Icons.check_circle_rounded, color: AppColors.success, size: 52),
                        const SizedBox(height: 12),
                        Text(
                          'Identity Verified ✓',
                          style: AppTextStyles.heading.copyWith(fontSize: 20, color: AppColors.success),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Your Flowly account has passed KYC identity checks. All savings, transfer, deposit, and loan features are fully active.',
                          style: AppTextStyles.bodySecondary.copyWith(fontSize: 13),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ],

                // ---------------- KYC FORM ----------------
                if (showForm) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Required KYC Details', style: AppTextStyles.subheading.copyWith(fontSize: 16)),
                      if (_isEditingMode)
                        TextButton(
                          onPressed: () => setState(() => _isEditingMode = false),
                          child: const Text('Cancel Edit', style: TextStyle(color: AppColors.primary)),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),

                  Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Primary ID Type Selection
                        Text('Select Primary ID Document Type', style: AppTextStyles.body),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: const ['aadhaar', 'pan', 'passport', 'voter_id'].contains(_idType)
                                  ? _idType
                                  : 'aadhaar',
                              isExpanded: true,
                              items: const [
                                DropdownMenuItem(value: 'aadhaar', child: Text('Aadhaar Card (UIDAI)')),
                                DropdownMenuItem(value: 'pan', child: Text('PAN Card (Income Tax Dept)')),
                                DropdownMenuItem(value: 'passport', child: Text('Passport')),
                                DropdownMenuItem(value: 'voter_id', child: Text('Voter Identity Card')),
                              ],
                              onChanged: (v) {
                                if (v != null) setState(() => _idType = v);
                              },
                            ),
                          ),
                        ),

                        const SizedBox(height: AppSpacing.md),

                        // Aadhaar Card Number
                        AppTextField(
                          label: 'Aadhaar Card Number (12 Digits)',
                          hintText: 'e.g. 1234 5678 9012',
                          controller: _aadhaarController,
                          keyboardType: TextInputType.number,
                          prefixIcon: Icons.badge_outlined,
                          validator: (v) {
                            final clean = (v ?? '').replaceAll(RegExp(r'\s+'), '');
                            if (clean.length != 12 || !RegExp(r'^\d{12}$').hasMatch(clean)) {
                              return 'Aadhaar number must be exactly 12 numeric digits';
                            }
                            return null;
                          },
                        ),

                        const SizedBox(height: AppSpacing.md),

                        // PAN Card Number
                        AppTextField(
                          label: 'PAN Card Number (10 Characters)',
                          hintText: 'e.g. ABCDE1234F',
                          controller: _panController,
                          keyboardType: TextInputType.text,
                          prefixIcon: Icons.credit_card_outlined,
                          validator: (v) {
                            if (v == null || v.trim().isEmpty) return 'Enter your PAN number';
                            final clean = v.trim().toUpperCase();
                            if (!RegExp(r'^[A-Z]{5}[0-9]{4}[A-Z]$').hasMatch(clean)) {
                              return 'Enter valid 10-character PAN format (e.g. ABCDE1234F)';
                            }
                            return null;
                          },
                        ),

                        const SizedBox(height: AppSpacing.md),

                        // Date of Birth
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Date of Birth', style: AppTextStyles.body),
                            const SizedBox(height: 8),
                            TextFormField(
                              controller: _dobController,
                              readOnly: true,
                              onTap: _selectDob,
                              validator: (v) => (v == null || v.isEmpty) ? 'Please select Date of Birth' : null,
                              decoration: const InputDecoration(
                                hintText: 'YYYY-MM-DD',
                                prefixIcon: Icon(Icons.calendar_today_outlined, color: AppColors.textSecondary, size: 20),
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: AppSpacing.md),

                        // Gender Selector
                        Text('Gender', style: AppTextStyles.body),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 10,
                          runSpacing: 8,
                          children: ['Male', 'Female', 'Other'].map((g) {
                            final isSelected = _gender == g;
                            return ChoiceChip(
                              label: Text(g),
                              selected: isSelected,
                              selectedColor: AppColors.primary,
                              labelStyle: TextStyle(
                                color: isSelected ? Colors.white : AppColors.textPrimary,
                                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                              ),
                              onSelected: (_) => setState(() => _gender = g),
                            );
                          }).toList(),
                        ),

                        const SizedBox(height: AppSpacing.md),

                        // Full Residential Address
                        AppTextField(
                          label: 'Permanent Residential Address',
                          hintText: 'House/Flat No., Street, City, State and PIN Code',
                          controller: _addressController,
                          maxLines: 2,
                          prefixIcon: Icons.home_outlined,
                          validator: (v) => (v == null || v.trim().length < 8)
                              ? 'Please enter your complete address (at least 8 characters)'
                              : null,
                        ),

                        const SizedBox(height: AppSpacing.xl),

                        // Document Uploads Section
                        Text('Document Uploads & Selfie Verification',
                            style: AppTextStyles.subheading.copyWith(fontSize: 16)),
                        const SizedBox(height: 4),
                        Text(
                          'Upload clear official documents in JPG, PNG, WEBP, or PDF (max 8MB).',
                          style: AppTextStyles.caption,
                        ),
                        const SizedBox(height: AppSpacing.md),

                        // 1. Aadhaar Card File
                        _buildUploadTile(
                          title: 'Aadhaar Card Document',
                          subtitle: 'Upload front & back clear copy of Aadhaar Card',
                          icon: Icons.badge_outlined,
                          file: _aadhaarFile,
                          onCamera: () => _pickImage(ImageSource.camera, 'aadhaar'),
                          onGallery: () => _pickImage(ImageSource.gallery, 'aadhaar'),
                          onClear: () => setState(() => _aadhaarFile = null),
                        ),

                        const SizedBox(height: AppSpacing.md),

                        // 2. PAN Card File
                        _buildUploadTile(
                          title: 'PAN Card Document',
                          subtitle: 'Upload clear official PAN Card copy',
                          icon: Icons.credit_card_outlined,
                          file: _panFile,
                          onCamera: () => _pickImage(ImageSource.camera, 'pan'),
                          onGallery: () => _pickImage(ImageSource.gallery, 'pan'),
                          onClear: () => setState(() => _panFile = null),
                        ),

                        const SizedBox(height: AppSpacing.md),

                        // 3. Selfie Photo
                        _buildUploadTile(
                          title: 'Clear Face Selfie Photo',
                          subtitle: 'Capture front-facing selfie in well-lit room (no glasses/caps)',
                          icon: Icons.face_rounded,
                          file: _selfieFile,
                          onCamera: () => _pickImage(ImageSource.camera, 'selfie'),
                          onGallery: () => _pickImage(ImageSource.gallery, 'selfie'),
                          onClear: () => setState(() => _selfieFile = null),
                        ),

                        const SizedBox(height: AppSpacing.xl),

                        // Submit Button
                        AppButton(
                          label: _isSubmitting ? 'Uploading & Encrypting...' : 'Submit KYC for Verification',
                          onPressed: _handleSubmit,
                          isLoading: _isSubmitting,
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: AppSpacing.xxl),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProgressStepper() {
    int currentStep = 0;
    if (_kycStatus == 'under_verification') {
      currentStep = 1;
    } else if (_kycStatus == 'verified') {
      currentStep = 3;
    } else if (_kycStatus == 'rejected') {
      currentStep = 0;
    }

    final steps = [
      {'title': 'Documents Submitted', 'desc': 'Aadhaar, PAN & Selfie'},
      {'title': 'OCR & Data Review', 'desc': 'Automated checks'},
      {'title': 'Compliance Approval', 'desc': 'Officer verification'},
      {'title': 'Account Activated', 'desc': 'Full banking unlocked'},
    ];

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Verification Journey', style: AppTextStyles.bodyBold.copyWith(fontSize: 14)),
          const SizedBox(height: 12),
          for (int i = 0; i < steps.length; i++) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Column(
                  children: [
                    Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: i <= currentStep ? AppColors.primary : AppColors.surface,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: i <= currentStep ? AppColors.primary : AppColors.border,
                          width: 2,
                        ),
                      ),
                      child: Center(
                        child: i < currentStep
                            ? const Icon(Icons.check, size: 14, color: Colors.white)
                            : Text(
                                '${i + 1}',
                                style: TextStyle(
                                  color: i <= currentStep ? Colors.white : AppColors.textSecondary,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                      ),
                    ),
                    if (i < steps.length - 1)
                      Container(
                        width: 2,
                        height: 28,
                        color: i < currentStep ? AppColors.primary : AppColors.border,
                      ),
                  ],
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          steps[i]['title']!,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: i == currentStep ? FontWeight.w800 : FontWeight.w600,
                            color: i <= currentStep ? AppColors.textPrimary : AppColors.textSecondary,
                          ),
                        ),
                        Text(
                          steps[i]['desc']!,
                          style: AppTextStyles.caption.copyWith(fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  String _fileSizeStr(File file) {
    try {
      final bytes = file.lengthSync();
      if (bytes < 1024) return '$bytes B';
      if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    } catch (_) {
      return '';
    }
  }

  Widget _buildUploadTile({
    required String title,
    required String subtitle,
    required IconData icon,
    required File? file,
    required VoidCallback onCamera,
    required VoidCallback onGallery,
    required VoidCallback onClear,
  }) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: file != null ? AppColors.success : AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: file != null ? AppColors.successLight : AppColors.primaryLight,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: file != null ? AppColors.success : AppColors.primary, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppTextStyles.bodyBold.copyWith(fontSize: 13)),
                    const SizedBox(height: 2),
                    Text(subtitle, style: AppTextStyles.caption.copyWith(fontSize: 11)),
                  ],
                ),
              ),
              if (file != null)
                IconButton(
                  icon: const Icon(Icons.delete_outline, color: AppColors.error, size: 20),
                  onPressed: onClear,
                  tooltip: 'Remove document',
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (file != null) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Container(
                height: 120,
                width: double.infinity,
                color: AppColors.surface,
                child: file.path.toLowerCase().endsWith('.pdf')
                    ? Container(
                        color: AppColors.primaryLight,
                        child: Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.picture_as_pdf, color: AppColors.error, size: 40),
                              const SizedBox(height: 6),
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 12),
                                child: Text(
                                  file.path.split(RegExp(r'[/\\]')).last,
                                  style: AppTextStyles.caption.copyWith(fontWeight: FontWeight.w600),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : Image.file(
                        file,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) {
                          return Container(
                            color: AppColors.border.withValues(alpha: 0.2),
                            child: Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(Icons.insert_drive_file_outlined, color: AppColors.textSecondary, size: 36),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Document Preview',
                                    style: AppTextStyles.caption.copyWith(color: AppColors.textSecondary),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.check_circle, color: AppColors.success, size: 16),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Attached: ${file.path.split(RegExp(r"[/\\]")).last} (${_fileSizeStr(file)})',
                    style: AppTextStyles.caption.copyWith(fontWeight: FontWeight.w600),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ] else ...[
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onCamera,
                    icon: const Icon(Icons.camera_alt_outlined, size: 18),
                    label: const Text('Camera', style: TextStyle(fontSize: 13)),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primary,
                      side: const BorderSide(color: AppColors.primaryLight),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onGallery,
                    icon: const Icon(Icons.upload_file_outlined, size: 18),
                    label: const Text('Upload File', style: TextStyle(fontSize: 13)),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primary,
                      side: const BorderSide(color: AppColors.primaryLight),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Color _getStatusBadgeBg() {
    switch (_kycStatus) {
      case 'verified':
        return AppColors.successLight;
      case 'under_verification':
        return AppColors.primaryLight;
      case 'rejected':
        return AppColors.errorLight;
      default:
        return AppColors.warningLight;
    }
  }

  Color _getStatusTextColor() {
    switch (_kycStatus) {
      case 'verified':
        return AppColors.success;
      case 'under_verification':
        return AppColors.primary;
      case 'rejected':
        return AppColors.error;
      default:
        return AppColors.warning;
    }
  }

  IconData _getStatusIcon() {
    switch (_kycStatus) {
      case 'verified':
        return Icons.check_circle_outline;
      case 'under_verification':
        return Icons.access_time_rounded;
      case 'rejected':
        return Icons.error_outline;
      default:
        return Icons.description_outlined;
    }
  }

  String _getStatusBadgeText() {
    switch (_kycStatus) {
      case 'verified':
        return 'Verified ✓';
      case 'under_verification':
        return 'Under Review';
      case 'rejected':
        return 'Action Required';
      default:
        return 'Not Verified';
    }
  }
}