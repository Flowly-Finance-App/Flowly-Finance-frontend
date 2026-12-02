import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/storage/secure_session_storage.dart';
import '../../../../core/widgets/app_button.dart';

import '../../../auth/data/repository/auth_repository_impl.dart';
import '../../../auth/presentation/controllers/login_controller.dart';
import '../../../kyc/presentation/screens/kyc_screen.dart';
import '../../../main/presentation/screens/main_navigation_screen.dart';

class CreateMpinScreen extends ConsumerStatefulWidget {
  final String? email;
  final String? phone;

  const CreateMpinScreen({
    super.key,
    this.email,
    this.phone,
  });

  @override
  ConsumerState<CreateMpinScreen> createState() => _CreateMpinScreenState();
}

class _CreateMpinScreenState extends ConsumerState<CreateMpinScreen> {
  final _formKey = GlobalKey<FormState>();

  final _otpController = TextEditingController();
  final _mpinController = TextEditingController();
  final _confirmMpinController = TextEditingController();

  bool _obscureMpin = true;
  bool _obscureConfirmMpin = true;

  bool _otpSent = false;
  bool _isSendingOtp = false;
  bool _isSubmitting = false;
  int _countdown = 0;
  Timer? _timer;

  String? _errorMessage;
  String? _successMessage;

  String get _targetEmail {
    if (widget.email != null && widget.email!.isNotEmpty) {
      return widget.email!;
    }
    final currentUser = ref.read(currentUserProvider);
    return currentUser?.email ?? '';
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_targetEmail.isNotEmpty) {
        _handleSendOtp();
      }
    });
  }

  @override
  void dispose() {
    _otpController.dispose();
    _mpinController.dispose();
    _confirmMpinController.dispose();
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
      } else {
        if (mounted) setState(() => _countdown--);
      }
    });
  }

  Future<void> _handleSendOtp() async {
    final email = _targetEmail;
    if (email.isEmpty) {
      setState(() => _errorMessage = 'No registered email found. Please re-login.');
      return;
    }

    setState(() {
      _isSendingOtp = true;
      _errorMessage = null;
      _successMessage = null;
    });

    try {
      final repo = ref.read(authRepositoryProvider);
      await repo.sendEmailOtp(email: email, purpose: 'generate_mpin');

      setState(() {
        _otpSent = true;
        _isSendingOtp = false;
        _successMessage = 'Verification code sent to $email';
      });
      _startTimer();
    } on DioException catch (e) {
      final data = e.response?.data;
      String msg = 'Failed to send OTP code.';
      if (data is Map && data['message'] != null) {
        msg = data['message'].toString();
        if (data['error'] != null) {
          msg = '$msg (${data['error']})';
        }
      }
      setState(() {
        _isSendingOtp = false;
        _errorMessage = msg;
      });
    } catch (e) {
      setState(() {
        _isSendingOtp = false;
        _errorMessage = e.toString();
      });
    }
  }

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate()) return;

    final mpin = _mpinController.text.trim();
    final confirm = _confirmMpinController.text.trim();
    final otp = _otpController.text.trim();

    if (otp.length != 6) {
      setState(() => _errorMessage = 'Please enter the 6-digit OTP code sent to your email.');
      return;
    }

    if (mpin != confirm) {
      setState(() => _errorMessage = 'MPIN and Confirm MPIN do not match.');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final repo = ref.read(authRepositoryProvider);
      final session = await repo.generateMpin(
        email: _targetEmail,
        phone: widget.phone,
        otp: otp,
        mpin: mpin,
      );

      // Save MPIN locally
      final storage = ref.read(secureSessionStorageProvider);
      await storage.saveMpin(mpin);

      // Save token if returned
      if (session.token.isNotEmpty) {
        await storage.saveToken(session.token);
      }

      if (session.user != null) {
        ref.read(currentUserProvider.notifier).setUser(session.user);
      } else {
        // Refresh profile to update isMpinSet
        try {
          final user = await repo.getMe();
          ref.read(currentUserProvider.notifier).setUser(user);
        } catch (_) {}
      }

      setState(() {
        _isSubmitting = false;
        _successMessage = 'Security MPIN generated successfully!';
      });

      if (!mounted) return;

      // Navigate to KYC or Main Navigation
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Security MPIN successfully set!'),
          backgroundColor: AppColors.success,
        ),
      );

      final currentUser = ref.read(currentUserProvider);
      if (currentUser?.kycStatus != 'verified') {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (context) => const KycScreen()),
        );
      } else {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (context) => const MainNavigationScreen()),
          (route) => false,
        );
      }
    } on DioException catch (e) {
      final data = e.response?.data;
      String msg = 'MPIN generation failed.';
      if (data is Map && data['message'] != null) {
        msg = data['message'].toString();
        if (data['error'] != null) {
          msg = '$msg (${data['error']})';
        }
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
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: AppColors.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (context) => const MainNavigationScreen()),
                (route) => false,
              );
            },
            child: Text(
              'Skip for Now',
              style: AppTextStyles.caption.copyWith(
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Icon Header
                Center(
                  child: Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: AppColors.primaryLight,
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primary.withValues(alpha: 0.15),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.shield_outlined,
                      color: AppColors.primary,
                      size: 32,
                    ),
                  ),
                ),

                const SizedBox(height: AppSpacing.md),

                Center(
                  child: Text(
                    'Generate Security MPIN',
                    style: AppTextStyles.heading.copyWith(fontSize: 22),
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: 6),
                Center(
                  child: Text(
                    'Set up your 4-6 digit Security MPIN via 2-step OTP email verification.',
                    style: AppTextStyles.bodySecondary.copyWith(fontSize: 13),
                    textAlign: TextAlign.center,
                  ),
                ),

                const SizedBox(height: AppSpacing.xl),

                // Error Banner
                if (_errorMessage != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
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
                          child: Text(
                            _errorMessage!,
                            style: const TextStyle(
                              color: AppColors.error,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                // Success Banner
                if (_successMessage != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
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
                          child: Text(
                            _successMessage!,
                            style: const TextStyle(
                              color: AppColors.success,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                // Registered Email display + Resend OTP button
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.mail_outline_rounded, color: AppColors.textSecondary, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Registered Email',
                              style: AppTextStyles.caption.copyWith(fontSize: 11),
                            ),
                            Text(
                              _targetEmail.isNotEmpty ? _targetEmail : 'Loading email...',
                              style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: (_isSendingOtp || _countdown > 0) ? null : _handleSendOtp,
                        child: Text(
                          _countdown > 0 ? '${_countdown}s' : (_otpSent ? 'Resend' : 'Send OTP'),
                          style: TextStyle(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: AppSpacing.md),

                // Step 2: 6-Digit OTP Input
                Text('6-Digit Verification Code', style: AppTextStyles.body),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _otpController,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  validator: (v) {
                    if (v == null || v.trim().length != 6) {
                      return 'Please enter 6-digit OTP';
                    }
                    return null;
                  },
                  decoration: const InputDecoration(
                    counterText: '',
                    hintText: 'e.g. 123456',
                    prefixIcon: Icon(Icons.pin_outlined, color: AppColors.textSecondary, size: 20),
                  ),
                ),

                const SizedBox(height: AppSpacing.md),

                // Step 3: Set MPIN (4-6 digits)
                Text('Set Security MPIN (4-6 Digits)', style: AppTextStyles.body),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _mpinController,
                  obscureText: _obscureMpin,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  validator: (v) {
                    if (v == null || v.length < 4 || v.length > 6) {
                      return 'MPIN must be 4 to 6 numeric digits';
                    }
                    return null;
                  },
                  decoration: InputDecoration(
                    counterText: '',
                    hintText: 'Enter 4-6 numeric digits',
                    prefixIcon: const Icon(Icons.lock_outline_rounded, color: AppColors.textSecondary, size: 20),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscureMpin ? Icons.visibility_off : Icons.visibility,
                        color: AppColors.textSecondary,
                        size: 20,
                      ),
                      onPressed: () => setState(() => _obscureMpin = !_obscureMpin),
                    ),
                  ),
                ),

                const SizedBox(height: AppSpacing.md),

                // Step 4: Confirm MPIN
                Text('Confirm Security MPIN', style: AppTextStyles.body),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _confirmMpinController,
                  obscureText: _obscureConfirmMpin,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Re-enter MPIN';
                    if (v != _mpinController.text) return 'MPINs do not match';
                    return null;
                  },
                  decoration: InputDecoration(
                    counterText: '',
                    hintText: 'Re-enter MPIN to confirm',
                    prefixIcon: const Icon(Icons.lock_outline_rounded, color: AppColors.textSecondary, size: 20),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscureConfirmMpin ? Icons.visibility_off : Icons.visibility,
                        color: AppColors.textSecondary,
                        size: 20,
                      ),
                      onPressed: () => setState(() => _obscureConfirmMpin = !_obscureConfirmMpin),
                    ),
                  ),
                ),

                const SizedBox(height: AppSpacing.xl),

                // Submit Button
                AppButton(
                  label: 'Confirm & Save Security MPIN',
                  onPressed: _handleSubmit,
                  isLoading: _isSubmitting,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
