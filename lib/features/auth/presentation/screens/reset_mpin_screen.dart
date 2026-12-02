import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/widgets/app_button.dart';
import '../../data/repository/auth_repository_impl.dart';
import 'login_screen.dart';

class ResetMpinScreen extends ConsumerStatefulWidget {
  final String email;

  const ResetMpinScreen({super.key, required this.email});

  @override
  ConsumerState<ResetMpinScreen> createState() => _ResetMpinScreenState();
}

class _ResetMpinScreenState extends ConsumerState<ResetMpinScreen> {
  final _formKey = GlobalKey<FormState>();

  final _otpController = TextEditingController();
  final _newMpinController = TextEditingController();
  final _confirmMpinController = TextEditingController();

  bool _obscureMpin = true;
  bool _obscureConfirmMpin = true;
  bool _isSubmitting = false;
  int _countdown = 30;
  Timer? _timer;

  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  @override
  void dispose() {
    _otpController.dispose();
    _newMpinController.dispose();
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

  Future<void> _handleResendOtp() async {
    if (_countdown > 0) return;
    try {
      final repo = ref.read(authRepositoryProvider);
      await repo.sendEmailOtp(email: widget.email, purpose: 'reset_mpin');
      _startTimer();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Reset OTP resent to ${widget.email}')),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to resend OTP: $e')),
      );
    }
  }

  Future<void> _handleResetSubmit() async {
    if (!_formKey.currentState!.validate()) return;

    final otp = _otpController.text.trim();
    final newMpin = _newMpinController.text.trim();
    final confirm = _confirmMpinController.text.trim();

    if (otp.length != 6) {
      setState(() => _errorMessage = 'Please enter the 6-digit OTP code.');
      return;
    }

    if (newMpin != confirm) {
      setState(() => _errorMessage = 'New MPIN and Confirm MPIN do not match.');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final repo = ref.read(authRepositoryProvider);
      await repo.resetMpin(
        email: widget.email,
        otp: otp,
        newMpin: newMpin,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('MPIN reset successfully! Please sign in.'),
          backgroundColor: AppColors.success,
        ),
      );

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (context) => const LoginScreen()),
        (route) => false,
      );
    } on DioException catch (e) {
      final data = e.response?.data;
      String msg = 'Failed to reset MPIN. Please verify your OTP code.';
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
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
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
                    child: const Icon(Icons.pin_outlined, color: AppColors.primary, size: 30),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Center(
                  child: Text(
                    'Set New Security MPIN',
                    style: AppTextStyles.heading.copyWith(fontSize: 22),
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: 6),
                Center(
                  child: Text(
                    'Verification code sent to ${widget.email}',
                    style: AppTextStyles.bodySecondary.copyWith(fontSize: 13),
                    textAlign: TextAlign.center,
                  ),
                ),

                const SizedBox(height: AppSpacing.xl),

                if (_errorMessage != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    margin: const EdgeInsets.only(bottom: AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.errorLight,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
                    ),
                    child: Text(
                      _errorMessage!,
                      style: const TextStyle(color: AppColors.error, fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                  ),

                // OTP Input
                Text('6-Digit Verification Code', style: AppTextStyles.body),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _otpController,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  validator: (v) => (v == null || v.trim().length != 6) ? 'Enter 6-digit OTP' : null,
                  decoration: InputDecoration(
                    counterText: '',
                    hintText: '123456',
                    prefixIcon: const Icon(Icons.key_rounded, color: AppColors.textSecondary, size: 20),
                    suffixIcon: TextButton(
                      onPressed: _countdown > 0 ? null : _handleResendOtp,
                      child: Text(
                        _countdown > 0 ? '${_countdown}s' : 'Resend',
                        style: TextStyle(
                          color: _countdown > 0 ? AppColors.textSecondary : AppColors.primary,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: AppSpacing.md),

                // New MPIN
                Text('New Security MPIN (4-6 Digits)', style: AppTextStyles.body),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _newMpinController,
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
                    prefixIcon: const Icon(Icons.lock_outline, color: AppColors.textSecondary, size: 20),
                    suffixIcon: IconButton(
                      icon: Icon(_obscureMpin ? Icons.visibility_off : Icons.visibility, color: AppColors.textSecondary, size: 20),
                      onPressed: () => setState(() => _obscureMpin = !_obscureMpin),
                    ),
                  ),
                ),

                const SizedBox(height: AppSpacing.md),

                // Confirm MPIN
                Text('Confirm New Security MPIN', style: AppTextStyles.body),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _confirmMpinController,
                  obscureText: _obscureConfirmMpin,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Please re-enter MPIN';
                    if (v != _newMpinController.text) return 'MPINs do not match';
                    return null;
                  },
                  decoration: InputDecoration(
                    counterText: '',
                    hintText: 'Re-enter new MPIN',
                    prefixIcon: const Icon(Icons.lock_outline, color: AppColors.textSecondary, size: 20),
                    suffixIcon: IconButton(
                      icon: Icon(_obscureConfirmMpin ? Icons.visibility_off : Icons.visibility, color: AppColors.textSecondary, size: 20),
                      onPressed: () => setState(() => _obscureConfirmMpin = !_obscureConfirmMpin),
                    ),
                  ),
                ),

                const SizedBox(height: AppSpacing.xl),

                AppButton(
                  label: 'Reset MPIN & Proceed to Login',
                  onPressed: _handleResetSubmit,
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
