import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/utils/json_utils.dart';
import '../../../../core/utils/multipart_utils.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/error_success_widget.dart';
import '../../../../core/widgets/loading_indicator.dart';
import '../../../auth/presentation/controllers/login_controller.dart';
import '../../domain/entities/profile_entity.dart';
import '../providers/more_actions_provider.dart';
import '../providers/more_data_providers.dart';
import '../widgets/more_widgets.dart';

/// Profile: view and edit the personal details (PUT /auth/profile), change or
/// remove the profile photo (POST / DELETE /auth/profile/avatar) and see the
/// account details that cannot be edited here.
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _picker = ImagePicker();

  bool _filled = false;
  String _originalPhone = '';
  int _photoVersion = 0;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  void _fill(ProfileEntity p) {
    if (_filled) return;
    _filled = true;
    _nameCtrl.text = p.name;
    _emailCtrl.text = p.email;
    _phoneCtrl.text = p.phone;
    _originalPhone = p.phone;
  }

  void _toast(MoreActionResult result) {
    if (!mounted) return;
    showAppSnackBar(
      context,
      message: result.message,
      type: result.ok ? MessageType.success : MessageType.error,
    );
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final phone = _phoneCtrl.text.trim();
    final result = await ref.read(moreActionsProvider.notifier).updateProfile(
          name: _nameCtrl.text.trim(),
          phone: phone,
        );
    if (!mounted) return;
    if (result.ok) {
      setState(() {
        _originalPhone = phone;
      });
    }
    _toast(result);
  }

  Future<void> _refresh() async {
    _filled = false;
    ref.invalidate(profileProvider);
    try {
      await ref.read(profileProvider.future);
    } catch (_) {}
  }

  void _choosePhotoSource() {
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
                _pickPhoto(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _pickPhoto(ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 1024,
      );
      if (picked == null || !mounted) return;
      // A brand-new file path per pick, so an old picture can never be shown.
      final path = await makeUniqueCopy(picked.path, label: 'avatar');
      if (!mounted) return;
      final result = await ref.read(moreActionsProvider.notifier).uploadAvatar(path);
      if (!mounted) return;
      if (result.ok) {
        setState(() {
          _photoVersion++;
        });
      }
      _toast(result);
    } catch (_) {
      if (!mounted) return;
      showAppSnackBar(
        context,
        message: 'Could not open the camera or gallery.',
        type: MessageType.error,
      );
    }
  }

  Future<void> _removePhoto() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remove profile photo?'),
        content: const Text('Your photo will be removed from your profile.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final result = await ref.read(moreActionsProvider.notifier).removeAvatar();
    if (!mounted) return;
    if (result.ok) {
      setState(() {
        _photoVersion++;
      });
    }
    _toast(result);
  }

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(profileProvider);
    final busy = ref.watch(moreActionsProvider);

    // Keep the name / KYC chip on the More page in step with the server.
    ref.listen<AsyncValue<ProfileEntity>>(profileProvider, (previous, next) {
      next.whenData((p) {
        final user = ref.read(currentUserProvider);
        if (user == null) return;
        ref.read(currentUserProvider.notifier).setUser(
              user.copyWith(
                name: p.name,
                phone: p.phone,
                kycStatus: p.kycStatus,
                isMpinSet: p.isMpinSet,
                isEmailVerified: p.isEmailVerified,
              ),
            );
      });
    });

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        centerTitle: true,
        title: Text('Profile', style: AppTextStyles.subheading),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: AppColors.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: profileAsync.when(
          loading: () => const LoadingIndicator(message: 'Loading your profile...'),
          error: (error, _) => Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              children: [
                MessageBanner(
                  type: MessageType.error,
                  message: 'Could not load your profile: $error',
                ),
                const SizedBox(height: AppSpacing.md),
                AppButton(
                  label: 'Try Again',
                  onPressed: () => ref.invalidate(profileProvider),
                ),
              ],
            ),
          ),
          data: (profile) {
            _fill(profile);
            return _body(profile, busy);
          },
        ),
      ),
    );
  }

  Widget _body(ProfileEntity p, bool busy) {
    final int globalVersion = ref.watch(avatarVersionProvider);
    final int avatarVersion = _photoVersion + globalVersion;
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          Center(
            child: ProfileAvatar(
              name: p.name,
              avatarUrl: p.avatarUrl,
              size: 96,
              version: avatarVersion,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TextButton.icon(
                onPressed: busy ? null : _choosePhotoSource,
                icon: const Icon(Icons.photo_camera_outlined, size: 18),
                label: Text(p.hasAvatar ? 'Change photo' : 'Add photo'),
              ),
              if (p.hasAvatar)
                TextButton.icon(
                  onPressed: busy ? null : _removePhoto,
                  icon: const Icon(Icons.delete_outline, size: 18, color: AppColors.error),
                  label: const Text('Remove', style: TextStyle(color: AppColors.error)),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Form(
            key: _formKey,
            child: Column(
              children: [
                AppTextField(
                  label: 'Full name',
                  controller: _nameCtrl,
                  hintText: 'Your full name',
                  prefixIcon: Icons.person_outline,
                  enabled: !busy,
                  validator: (v) {
                    if (v == null || v.trim().length < 2) return 'Enter your full name';
                    return null;
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                AppTextField(
                  label: 'Email',
                  controller: _emailCtrl,
                  prefixIcon: Icons.mail_outline,
                  enabled: false,
                ),
                const SizedBox(height: AppSpacing.md),
                AppTextField(
                  label: 'Mobile number',
                  controller: _phoneCtrl,
                  hintText: '10-digit mobile number',
                  keyboardType: TextInputType.phone,
                  prefixIcon: Icons.phone_outlined,
                  enabled: !busy,
                  validator: (v) {
                    final text = (v ?? '').trim();
                    // An existing number that was saved earlier stays valid.
                    if (text == _originalPhone && text.isNotEmpty) return null;
                    if (!RegExp(r'^\d{10}$').hasMatch(text)) {
                      return 'Enter a valid 10-digit phone number';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: AppSpacing.lg),
                AppButton(label: 'Save Changes', isLoading: busy, onPressed: _save),
              ],
            ),
          ),
          const MoreSectionTitle('Account'),
          MoreCard(
            child: Column(
              children: [
                MoreInfoRow(
                  label: 'KYC status',
                  value: p.isKycVerified ? 'Verified' : _titleCase(p.kycStatus),
                  valueColor: p.isKycVerified ? AppColors.success : AppColors.warning,
                ),
                MoreInfoRow(
                  label: 'Email',
                  value: p.isEmailVerified ? 'Verified' : 'Not verified',
                  valueColor: p.isEmailVerified ? AppColors.success : AppColors.warning,
                ),
                if (p.accountNumber.isNotEmpty)
                  MoreInfoRow(label: 'Account number', value: p.accountNumber),
                if (p.ifsc.isNotEmpty) MoreInfoRow(label: 'IFSC', value: p.ifsc),
                if (p.branch.isNotEmpty) MoreInfoRow(label: 'Branch', value: p.branch),
                if (p.memberSince != null)
                  MoreInfoRow(label: 'Member since', value: formatDate(p.memberSince)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _titleCase(String text) {
    final clean = text.replaceAll('_', ' ').trim();
    if (clean.isEmpty) return 'Pending';
    return '${clean[0].toUpperCase()}${clean.substring(1)}';
  }
}