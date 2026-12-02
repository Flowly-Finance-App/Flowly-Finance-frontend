import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/storage/secure_session_storage.dart';
import '../../../../core/utils/api_error.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/error_success_widget.dart';
import '../../../auth/data/repository/auth_repository_impl.dart';
import '../../../auth/presentation/controllers/login_controller.dart';
import '../../data/repository/more_repository_impl.dart';
import '../providers/more_data_providers.dart';

enum CredentialKind { mpin, password }

/// Change the MPIN or the password of the signed-in customer.
///
/// 1. "Send Verification Code" e-mails a 6-digit code to the account address
///    (`POST /auth/otp/send`, purpose `reset_mpin` / `reset_password`).
/// 2. "Verify Code" (or submit if not yet verified) verifies the code with
///    `POST /auth/otp/verify`.
/// 3. The verified code and new credential are submitted to
///    `POST /auth/mpin/reset` or `POST /auth/password/reset`.
class ChangeCredentialScreen extends ConsumerStatefulWidget {
  final CredentialKind kind;
  final String? email;

  const ChangeCredentialScreen({
    super.key,
    required this.kind,
    this.email,
  });

  @override
  ConsumerState<ChangeCredentialScreen> createState() => _ChangeCredentialScreenState();
}

class _ChangeCredentialScreenState extends ConsumerState<ChangeCredentialScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();
  final _newCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();

  bool _otpSent = false;
  bool _otpVerified = false;
  bool _sending = false;
  bool _verifying = false;
  bool _submitting = false;
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  int _countdown = 0;
  Timer? _timer;
  String? _error;
  String? _success;

  bool get _isMpin => widget.kind == CredentialKind.mpin;
  String get _purpose => _isMpin ? 'reset_mpin' : 'reset_password';
  String get _noun => _isMpin ? 'MPIN' : 'password';

  String _resolveEmail({String? profileEmail, String? userEmail}) {
    for (final candidate in [
      _emailCtrl.text,
      widget.email,
      profileEmail,
      userEmail,
    ]) {
      final trimmed = candidate?.trim().toLowerCase() ?? '';
      if (trimmed.isNotEmpty) return trimmed;
    }
    return '';
  }

  Future<String> _ensureEmail() async {
    final profileEmail = ref.read(profileProvider).value?.email;
    final userEmail = ref.read(currentUserProvider)?.email;
    var resolved = _resolveEmail(profileEmail: profileEmail, userEmail: userEmail);
    if (resolved.isNotEmpty) return resolved;

    try {
      final profile = await ref.read(moreRepositoryProvider).fetchProfile();
      resolved = profile.email.trim().toLowerCase();
    } catch (_) {}
    return resolved;
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _otpCtrl.dispose();
    _newCtrl.dispose();
    _confirmCtrl.dispose();
    _timer?.cancel();
    super.dispose();
  }

  void _startTimer() {
    setState(() => _countdown = 30);
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_countdown <= 1) {
        timer.cancel();
        if (mounted) setState(() => _countdown = 0);
      } else if (mounted) {
        setState(() => _countdown--);
      }
    });
  }

  Future<void> _sendOtp() async {
    setState(() {
      _sending = true;
      _error = null;
      _success = null;
    });

    final email = await _ensureEmail();
    if (!mounted) return;
    if (email.isEmpty || !email.contains('@')) {
      setState(() {
        _sending = false;
        _error = 'Please enter your registered e-mail address to receive a code.';
      });
      return;
    }

    try {
      await ref.read(authRepositoryProvider).sendEmailOtp(email: email, purpose: _purpose);
      if (!mounted) return;
      setState(() {
        _otpSent = true;
        _otpVerified = false;
        _sending = false;
        _success = 'Verification code sent to $email. Please check your inbox and spam folder.';
      });
      _startTimer();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = apiErrorMessage(e);
      });
    }
  }

  Future<void> _verifyOtp() async {
    final otp = _otpCtrl.text.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(otp)) {
      setState(() {
        _error = 'Please enter the 6-digit verification code first.';
        _success = null;
      });
      return;
    }

    final email = await _ensureEmail();
    if (!mounted) return;
    if (email.isEmpty) {
      setState(() => _error = 'Registered e-mail address is missing.');
      return;
    }

    setState(() {
      _verifying = true;
      _error = null;
      _success = null;
    });

    try {
      await ref.read(authRepositoryProvider).verifyEmailOtp(
            email: email,
            otp: otp,
            purpose: _purpose,
          );
      if (!mounted) return;
      setState(() {
        _verifying = false;
        _otpVerified = true;
        _success = 'Verification code verified. Now enter your new $_noun.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _verifying = false;
        _otpVerified = false;
        _error = apiErrorMessage(e);
      });
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _submitting = true;
      _error = null;
      _success = null;
    });
    try {
      final email = await _ensureEmail();
      if (!mounted) return;
      if (email.isEmpty) {
        setState(() {
          _submitting = false;
          _error = 'Your account has no e-mail address. Please contact support.';
        });
        return;
      }

      final repo = ref.read(authRepositoryProvider);
      final otp = _otpCtrl.text.trim();

      if (!_otpVerified) {
        await repo.verifyEmailOtp(email: email, otp: otp, purpose: _purpose);
        if (!mounted) return;
        _otpVerified = true;
      }

      if (_isMpin) {
        final newMpin = _newCtrl.text.trim();
        await repo.resetMpin(email: email, otp: otp, newMpin: newMpin);
        await ref.read(secureSessionStorageProvider).saveMpin(newMpin);
      } else {
        await repo.resetPassword(
          email: email,
          otp: otp,
          newPassword: _newCtrl.text.trim(),
        );
      }
      if (!mounted) return;
      ref.invalidate(profileProvider);
      showAppSnackBar(
        context,
        message: _isMpin ? 'Your MPIN was changed.' : 'Your password was changed.',
        type: MessageType.success,
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = apiErrorMessage(e);
      });
    }
  }

  String? _validateNew(String? value) {
    final text = (value ?? '').trim();
    if (_isMpin) {
      return RegExp(r'^\d{4,6}$').hasMatch(text) ? null : 'MPIN must be 4 to 6 digits';
    }
    return text.length >= 6 ? null : 'Password must be at least 6 characters';
  }

  @override
  Widget build(BuildContext context) {
    final profileEmail = ref.watch(profileProvider).value?.email;
    final userEmail = ref.watch(currentUserProvider)?.email;
    final effectiveEmail = _resolveEmail(
      profileEmail: profileEmail,
      userEmail: userEmail,
    );
    final hasKnownEmail = effectiveEmail.isNotEmpty;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        centerTitle: true,
        title: Text(_isMpin ? 'Change MPIN' : 'Change Password', style: AppTextStyles.subheading),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: AppColors.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      color: AppColors.primaryLight,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(
                      _isMpin ? Icons.pin_outlined : Icons.lock_reset_rounded,
                      color: AppColors.primary,
                      size: 30,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  !hasKnownEmail
                      ? 'Enter your registered e-mail address to receive a 6-digit verification code.'
                      : _otpSent
                          ? 'Enter the 6-digit code sent to $effectiveEmail and choose a new $_noun.'
                          : 'We will e-mail a 6-digit verification code to $effectiveEmail.',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.bodySecondary,
                ),
                const SizedBox(height: AppSpacing.lg),
                if (_error != null) ...[
                  MessageBanner(type: MessageType.error, message: _error!),
                  const SizedBox(height: AppSpacing.md),
                ],
                if (_success != null) ...[
                  MessageBanner(type: MessageType.success, message: _success!),
                  const SizedBox(height: AppSpacing.md),
                ],
                if (!hasKnownEmail && !_otpSent) ...[
                  AppTextField(
                    label: 'Registered E-mail',
                    controller: _emailCtrl,
                    hintText: 'name@example.com',
                    keyboardType: TextInputType.emailAddress,
                    prefixIcon: Icons.mail_outline_rounded,
                    enabled: !_sending,
                    validator: (v) {
                      final trimmed = (v ?? '').trim();
                      if (trimmed.isEmpty || !trimmed.contains('@')) {
                        return 'Enter a valid registered e-mail address';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                if (!_otpSent)
                  AppButton(
                    label: 'Send Verification Code',
                    isLoading: _sending,
                    onPressed: _sendOtp,
                  )
                else ...[
                  Text('6-digit verification code', style: AppTextStyles.body),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _otpCtrl,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    enabled: !_submitting && !_verifying,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    onChanged: (_) {
                      if (_otpVerified) {
                        setState(() => _otpVerified = false);
                      }
                    },
                    validator: (v) =>
                        RegExp(r'^\d{6}$').hasMatch((v ?? '').trim())
                            ? null
                            : 'Enter the 6-digit code',
                    decoration: InputDecoration(
                      counterText: '',
                      hintText: 'e.g. 123456',
                      prefixIcon: const Icon(
                        Icons.key_rounded,
                        color: AppColors.textSecondary,
                        size: 20,
                      ),
                      suffixIcon: TextButton(
                        onPressed: (_verifying || _submitting || _otpVerified)
                            ? null
                            : _verifyOtp,
                        child: Text(
                          _verifying
                              ? 'Verifying...'
                              : (_otpVerified ? 'Verified ✓' : 'Verify'),
                          style: TextStyle(
                            color: _otpVerified
                                ? AppColors.success
                                : AppColors.primary,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: (_countdown > 0 || _sending || _submitting)
                          ? null
                          : _sendOtp,
                      child: Text(
                        _countdown > 0 ? 'Resend in ${_countdown}s' : 'Resend code',
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    _isMpin ? 'New MPIN (4-6 digits)' : 'New password',
                    style: AppTextStyles.body,
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _newCtrl,
                    obscureText: _obscureNew,
                    keyboardType: _isMpin ? TextInputType.number : TextInputType.text,
                    maxLength: _isMpin ? 6 : null,
                    inputFormatters:
                        _isMpin ? [FilteringTextInputFormatter.digitsOnly] : null,
                    enabled: !_submitting,
                    validator: _validateNew,
                    decoration: InputDecoration(
                      counterText: _isMpin ? '' : null,
                      hintText: _isMpin ? 'Enter 4-6 digits' : 'At least 6 characters',
                      prefixIcon: const Icon(
                        Icons.lock_outline,
                        color: AppColors.textSecondary,
                        size: 20,
                      ),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscureNew ? Icons.visibility_off : Icons.visibility,
                          color: AppColors.textSecondary,
                        ),
                        onPressed: () => setState(() => _obscureNew = !_obscureNew),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    _isMpin ? 'Confirm new MPIN' : 'Confirm new password',
                    style: AppTextStyles.body,
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _confirmCtrl,
                    obscureText: _obscureConfirm,
                    keyboardType: _isMpin ? TextInputType.number : TextInputType.text,
                    maxLength: _isMpin ? 6 : null,
                    inputFormatters:
                        _isMpin ? [FilteringTextInputFormatter.digitsOnly] : null,
                    enabled: !_submitting,
                    validator: (v) {
                      final trimmed = (v ?? '').trim();
                      if (trimmed.isEmpty) return 'Please re-enter it';
                      final target =
                          _isMpin ? _newCtrl.text.trim() : _newCtrl.text.trim();
                      return trimmed == target ? null : 'They do not match';
                    },
                    decoration: InputDecoration(
                      counterText: _isMpin ? '' : null,
                      hintText: _isMpin ? 'Re-enter the MPIN' : 'Re-enter the password',
                      prefixIcon: const Icon(
                        Icons.lock_outline,
                        color: AppColors.textSecondary,
                        size: 20,
                      ),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscureConfirm ? Icons.visibility_off : Icons.visibility,
                          color: AppColors.textSecondary,
                        ),
                        onPressed: () =>
                            setState(() => _obscureConfirm = !_obscureConfirm),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  AppButton(
                    label: _isMpin ? 'Change MPIN' : 'Change Password',
                    isLoading: _submitting,
                    onPressed: _submit,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}