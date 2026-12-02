import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/utils/api_error.dart';
import '../../../../core/utils/json_utils.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/error_success_widget.dart';
import '../../../more/presentation/screens/change_credential_screen.dart';
import '../../data/repository/transfer_repository_impl.dart';
import '../../domain/entities/transfer_entities.dart';
import '../providers/dashboard_provider.dart';
import '../providers/transfer_data_providers.dart';
import '../providers/transfer_flow_provider.dart';
import '../widgets/transfer_receipt_sheet.dart';

/// Customer-to-customer transfer, step by step (same flow as the web app):
///
///   1. Beneficiary account number + Validate  (POST /transfers/validate-beneficiary)
///   2. Amount (quick "+" chips) and optional remarks
///   3. Security
///        below the limit  : Security MPIN
///        at / above it    : 6-digit e-mail OTP (POST /transfers/request-otp)
///                           + Security MPIN
///   4. "Pay & Transfer via Stripe"  (POST /transfers/stripe/intent, the Stripe
///      card sheet, GET /transfers/stripe/status, POST /transfers/stripe/confirm)
///   5. Receipt (GET /transfers/receipt/:no and its PDF) and the refreshed
///      balance / transactions.
///
/// Everything shown (balance, account, limits, beneficiary, history) comes from
/// the backend.
class TransferScreen extends ConsumerStatefulWidget {
  const TransferScreen({super.key});

  @override
  ConsumerState<TransferScreen> createState() => _TransferScreenState();
}

class _TransferScreenState extends ConsumerState<TransferScreen> {
  final _accountCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  final _remarksCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();
  final _mpinCtrl = TextEditingController();

  BeneficiaryEntity? _beneficiary;
  String _verifiedAccount = '';
  String _lastAccountText = '';

  bool _verifying = false;
  bool _sendingOtp = false;
  bool _otpSent = false;
  double? _otpAmount; // the amount the OTP was requested for
  int _countdown = 0;
  Timer? _timer;
  String? _error;

  /// Why the beneficiary could not be validated (shown under the account
  /// field until the number is edited or validated again).
  String? _beneficiaryError;

  static final RegExp _amountPattern = RegExp(r'^\d+(\.\d{1,2})?$');
  static const List<int> _quickAmounts = [500, 1000, 2000, 5000, 10000];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(transferFlowProvider.notifier).reset();
    });

    _accountCtrl.addListener(() {
      if (_accountCtrl.text == _lastAccountText) return;
      _lastAccountText = _accountCtrl.text;
      // A different account number must be validated again, and an old
      // validation error no longer applies to it.
      final changed = _accountCtrl.text.trim() != _verifiedAccount;
      if ((_beneficiary != null && changed) || _beneficiaryError != null) {
        setState(() {
          if (_beneficiary != null && changed) {
            _beneficiary = null;
            _resetOtp();
          }
          _beneficiaryError = null;
        });
      }
    });

    _amountCtrl.addListener(() {
      // An OTP belongs to the amount it was requested for.
      if (_otpSent && _otpAmount != null && _amount != _otpAmount) {
        _resetOtp();
      }
      setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _accountCtrl.dispose();
    _amountCtrl.dispose();
    _remarksCtrl.dispose();
    _otpCtrl.dispose();
    _mpinCtrl.dispose();
    super.dispose();
  }

  // ---------- helpers ----------

  double? get _amount {
    final text = _amountCtrl.text.replaceAll(RegExp(r'[,\s\u20B9]'), '');
    return _amountPattern.hasMatch(text) ? double.tryParse(text) : null;
  }

  /// MPIN only below the limit; MPIN + e-mail OTP at or above it. (If the
  /// server itself asks for an OTP, the OTP step is shown too.)
  bool _needsOtp(TransferConfigEntity config, TransferFlowState flow) {
    final amount = _amount;
    return flow.otpRequired || (amount != null && amount >= config.otpThreshold);
  }

  void _resetOtp() {
    _otpSent = false;
    _otpAmount = null;
    _otpCtrl.clear();
    _timer?.cancel();
    _countdown = 0;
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

  void _addAmount(int increment) {
    final total = (_amount ?? 0) + increment;
    final text = total == total.roundToDouble() ? total.toInt().toString() : total.toStringAsFixed(2);
    _amountCtrl.text = text;
    _amountCtrl.selection = TextSelection.collapsed(offset: text.length);
  }

  String? _accountProblem(String ownAccount) {
    final account = _accountCtrl.text.trim();
    if (account.isEmpty) return 'Enter the beneficiary account number.';
    if (!RegExp(r'^\d{6,20}$').hasMatch(account)) {
      return 'The account number must be 6 to 20 digits.';
    }
    if (ownAccount.isNotEmpty && account == ownAccount) {
      return 'You cannot transfer to your own account.';
    }
    return null;
  }

  // ---------- actions ----------

  /// Asks the bank to confirm the account (POST /transfers/validate-beneficiary).
  /// The account counts as validated ONLY when the bank's answer confirmed it:
  /// `_beneficiary` and `_verifiedAccount` are set together, here and nowhere
  /// else, and are cleared again by any failure or by editing the number.
  Future<void> _validate(String ownAccount) async {
    final problem = _accountProblem(ownAccount);
    if (problem != null) {
      setState(() {
        _beneficiary = null;
        _verifiedAccount = '';
        _beneficiaryError = problem;
        _error = null;
      });
      return;
    }

    final account = _accountCtrl.text.trim();
    setState(() {
      _verifying = true;
      _beneficiary = null;
      _verifiedAccount = '';
      _beneficiaryError = null;
      _error = null;
      _resetOtp();
    });

    try {
      final beneficiary = await ref.read(transferRepositoryProvider).validateBeneficiary(account);
      if (!mounted) return;
      // The number was edited while the bank was answering: that answer is
      // for another number, so it must not count.
      if (_accountCtrl.text.trim() != account) return;
      setState(() {
        _beneficiary = beneficiary;
        _verifiedAccount = account;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _beneficiary = null;
        _verifiedAccount = '';
        _beneficiaryError = apiErrorMessage(e);
      });
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  Future<void> _sendOtp() async {
    final amount = _amount;
    if (_beneficiary == null) {
      setState(() => _error = 'Validate the beneficiary account first.');
      return;
    }
    if (amount == null || amount <= 0) {
      setState(() => _error = 'Enter the amount first, then request the OTP.');
      return;
    }
    setState(() {
      _sendingOtp = true;
      _error = null;
    });
    try {
      final message = await ref.read(transferRepositoryProvider).requestOtp(
            amount: amount,
            toAccountNumber: _verifiedAccount,
          );
      if (!mounted) return;
      setState(() {
        _otpSent = true;
        _otpAmount = amount;
      });
      _startTimer();
      showAppSnackBar(context, message: message, type: MessageType.success);
    } catch (e) {
      if (mounted) setState(() => _error = apiErrorMessage(e));
    } finally {
      if (mounted) setState(() => _sendingOtp = false);
    }
  }

  void _forgotMpin() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => const ChangeCredentialScreen(kind: CredentialKind.mpin),
      ),
    );
  }

  String? _validateForm({
    required String ownAccount,
    required double balance,
    required TransferConfigEntity config,
    required TransferFlowState flow,
  }) {
    final accountProblem = _accountProblem(ownAccount);
    if (accountProblem != null) return accountProblem;
    if (_beneficiary == null || _verifiedAccount != _accountCtrl.text.trim()) {
      return 'Validate the beneficiary account first.';
    }

    if (_amountCtrl.text.trim().isEmpty) return 'Enter the transfer amount.';
    final amount = _amount;
    if (amount == null) return 'Enter a valid amount, for example 500 or 500.50.';
    if (amount <= 0) return 'The amount must be greater than zero.';
    if (amount > balance) {
      return 'Not enough balance. Available: ${formatInr(balance, decimals: 2)}.';
    }
    if (config.minAmount > 0 && amount < config.minAmount) {
      return 'The minimum transfer is ${formatInr(config.minAmount)}.';
    }
    if (config.maxAmount > 0 && amount > config.maxAmount) {
      return 'The maximum transfer is ${formatInr(config.maxAmount)}.';
    }

    if (_needsOtp(config, flow)) {
      if (!_otpSent) return 'Tap "Send Transfer OTP" to get your 6-digit code.';
      if (!RegExp(r'^\d{6}$').hasMatch(_otpCtrl.text.trim())) {
        return 'Enter the 6-digit OTP sent to your email.';
      }
    }

    if (!RegExp(r'^\d{4,6}$').hasMatch(_mpinCtrl.text.trim())) {
      return 'Enter your 4 to 6 digit Security MPIN.';
    }
    return null;
  }

  Future<void> _submit({
    required String ownAccount,
    required double balance,
    required TransferConfigEntity config,
    required TransferFlowState flow,
  }) async {
    final problem = _validateForm(
      ownAccount: ownAccount,
      balance: balance,
      config: config,
      flow: flow,
    );
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() => _error = null);

    final amount = _amount!;
    final name = _beneficiary!.name;
    final accountId = _beneficiary!.accountId;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Confirm transfer'),
        content: Text(
          'Pay ${formatInr(amount, decimals: 2)} by card and transfer it to '
          '${name.isNotEmpty ? name : 'account $_verifiedAccount'} '
          '(A/C $_verifiedAccount)?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Pay & Transfer'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    await ref.read(transferFlowProvider.notifier).start(
          toAccountNumber: _verifiedAccount,
          amount: amount,
          mpin: _mpinCtrl.text.trim(),
          otp: _needsOtp(config, flow) ? _otpCtrl.text.trim() : '',
          remarks: _remarksCtrl.text.trim(),
          toAccountId: accountId,
        );

    // The MPIN and the one-time code are single use: never keep them around.
    if (!mounted) return;
    _mpinCtrl.clear();
    _otpCtrl.clear();
    setState(() => _otpSent = false);
  }

  // ---------- build ----------

  @override
  Widget build(BuildContext context) {
    final flow = ref.watch(transferFlowProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        centerTitle: true,
        title: Text('Transfer', style: AppTextStyles.subheading),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: AppColors.textPrimary),
          onPressed: flow.isWorking ? null : () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: (flow.phase == TransferPhase.succeeded || flow.phase == TransferPhase.pending)
            ? _result(flow)
            : _form(flow),
      ),
    );
  }

  Widget _form(TransferFlowState flow) {
    final dashboard = ref.watch(dashboardProvider).value;
    final config = ref.watch(transferConfigProvider).value ?? const TransferConfigEntity();
    final ownAccount = dashboard?.accountNumber ?? '';
    final balance = dashboard?.accountBalance ?? 0;
    final suspended = dashboard?.accountStatus == 'suspended';
    final working = flow.isWorking;
    final locked = working || suspended;
    final needsOtp = _needsOtp(config, flow);
    final amount = _amount;
    final limitText = formatInr(config.otpThreshold);
    // Pay & Transfer is enabled only for an account the bank has confirmed.
    final validated = _beneficiary != null && _verifiedAccount == _accountCtrl.text.trim();

    final banner = _error ??
        (flow.phase == TransferPhase.failed ? flow.message : null) ??
        (flow.phase == TransferPhase.cancelled ? 'The transfer was cancelled. No money was sent.' : null);

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(dashboardProvider);
        ref.invalidate(transferHistoryProvider);
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          if (suspended) ...[
            const MessageBanner(
              type: MessageType.warning,
              message: 'Money transactions are temporarily blocked on your '
                  'account. Transfers are paused until the bank reviews it.',
            ),
            const SizedBox(height: AppSpacing.md),
          ],

          // From (real balance and account number)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('From savings account',
                    style: AppTextStyles.caption.copyWith(color: Colors.white70)),
                const SizedBox(height: 4),
                Text(
                  dashboard == null ? '...' : formatInr(balance, decimals: 2),
                  style: AppTextStyles.largeTitle.copyWith(color: Colors.white, fontSize: 26),
                ),
                if (ownAccount.isNotEmpty)
                  Text('A/C: $ownAccount',
                      style: AppTextStyles.caption.copyWith(color: Colors.white70)),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),

          // 1. Beneficiary + Validate
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: AppTextField(
                  label: 'Beneficiary Account Number *',
                  hintText: 'Enter account number',
                  controller: _accountCtrl,
                  keyboardType: TextInputType.number,
                  prefixIcon: Icons.account_balance_outlined,
                  enabled: !locked,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              SizedBox(
                height: 52,
                child: OutlinedButton.icon(
                  onPressed: (locked || _verifying) ? null : () => _validate(ownAccount),
                  icon: _verifying
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(validated ? Icons.check_circle_outline : Icons.search, size: 18),
                  label: Text(validated ? 'Validated' : 'Validate'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    side: const BorderSide(color: AppColors.primary),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                ),
              ),
            ],
          ),
          if (_beneficiaryError != null) ...[
            const SizedBox(height: AppSpacing.sm),
            MessageBanner(type: MessageType.error, message: _beneficiaryError!),
          ] else if (validated) ...[
            const SizedBox(height: AppSpacing.sm),
            _beneficiaryCard(_beneficiary!),
          ],
          const SizedBox(height: AppSpacing.md),

          // 2. Amount + quick chips
          AppTextField(
            label: 'Transfer Amount (\u20B9) *',
            hintText: 'Enter amount',
            controller: _amountCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            prefixIcon: Icons.currency_rupee,
            enabled: !locked,
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final value in _quickAmounts)
                GestureDetector(
                  onTap: locked ? null : () => _addAmount(value),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Text(
                      '+${formatInr(value.toDouble())}',
                      style: AppTextStyles.caption.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
            ],
          ),
          if (config.hasLimits)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                [
                  if (config.minAmount > 0) 'Min ${formatInr(config.minAmount)}',
                  if (config.maxAmount > 0) 'Max ${formatInr(config.maxAmount)} per transfer',
                  if (config.dailyLimit > 0) 'Daily ${formatInr(config.dailyLimit)}',
                ].join('  \u2022  '),
                style: AppTextStyles.caption,
              ),
            ),
          const SizedBox(height: AppSpacing.md),
          AppTextField(
            label: 'Transfer Remarks (Optional)',
            hintText: 'e.g. Rent',
            controller: _remarksCtrl,
            prefixIcon: Icons.notes_outlined,
            enabled: !locked,
          ),
          const SizedBox(height: AppSpacing.md),

          // 3. Security
          if (needsOtp) ...[
            _tierCard(limitText),
            const SizedBox(height: AppSpacing.md),
            _otpCard(locked),
            const SizedBox(height: AppSpacing.md),
          ] else
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: Text(
                'Transfers below $limitText need only your Security MPIN.',
                style: AppTextStyles.caption,
              ),
            ),
          Row(
            children: [
              Expanded(
                child: Text(
                  needsOtp ? 'Step 2: Enter Security MPIN *' : 'Enter Security MPIN *',
                  style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              GestureDetector(
                onTap: locked ? null : _forgotMpin,
                child: Text(
                  'Forgot MPIN?',
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          AppTextField(
            label: 'Security MPIN',
            hintText: 'Your 4-6 digit MPIN',
            controller: _mpinCtrl,
            isPassword: true,
            keyboardType: TextInputType.number,
            prefixIcon: Icons.lock_outline,
            enabled: !locked,
          ),

          if (banner != null && banner.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            MessageBanner(
              type: flow.phase == TransferPhase.cancelled && _error == null
                  ? MessageType.warning
                  : MessageType.error,
              message: banner,
            ),
          ],

          // 4. Pay
          const SizedBox(height: AppSpacing.lg),
          AppButton(
            label: amount != null && amount > 0
                ? 'Pay & Transfer ${formatInr(amount, decimals: 2)} via Stripe'
                : 'Pay & Transfer via Stripe',
            isLoading: working,
            onPressed: (locked || dashboard == null || !validated)
                ? null
                : () => _submit(
                      ownAccount: ownAccount,
                      balance: balance,
                      config: config,
                      flow: flow,
                    ),
          ),
          if (working)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              child: Text(
                switch (flow.phase) {
                  TransferPhase.creating => 'Starting your transfer...',
                  TransferPhase.awaitingPayment => 'Waiting for the card payment...',
                  _ => 'Confirming your transfer... please do not close the app.',
                },
                textAlign: TextAlign.center,
                style: AppTextStyles.caption,
              ),
            ),
          if (!validated && !working)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Validate the beneficiary account to enable Pay & Transfer.',
                textAlign: TextAlign.center,
                style: AppTextStyles.caption,
              ),
            ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Card details are entered on Stripe\u2019s secure screen. The app never sees or stores your card.',
            textAlign: TextAlign.center,
            style: AppTextStyles.caption,
          ),

          // Recent transfers
          const SizedBox(height: AppSpacing.xl),
          Text('Recent transfers', style: AppTextStyles.subheading),
          const SizedBox(height: AppSpacing.sm),
          _history(),
        ],
      ),
    );
  }

  // ---------- form pieces ----------

  Widget _beneficiaryCard(BeneficiaryEntity b) {
    final branchLine = [
      if (b.branch.isNotEmpty) 'Branch: ${b.branch}',
      if (b.ifsc.isNotEmpty) '(${b.ifsc})',
    ].join(' ');

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.primaryLight,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: AppColors.primary),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '\u2713 ${b.name.isNotEmpty ? b.name : 'Account validated'}',
                  style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w700),
                ),
                if (branchLine.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(branchLine, style: AppTextStyles.caption),
                  ),
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text('A/C ${b.accountNumber}', style: AppTextStyles.caption),
                ),
              ],
            ),
          ),
          if (b.transferType.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: AppColors.success.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                b.transferType,
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.success,
                  fontWeight: FontWeight.w700,
                  fontSize: 10,
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// "Dual-Factor Authorization" notice (amber), shown from the OTP limit up.
  Widget _tierCard(String limitText) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: AppColors.warning),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.shield_outlined, size: 18, color: AppColors.warning),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Dual-Factor Authorization (Tier 2: $limitText and above)',
                  style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Because this transfer is $limitText or more, bank protocol requires '
            'both your 6-digit email OTP and Security MPIN before the Stripe payment.',
            style: AppTextStyles.caption,
          ),
        ],
      ),
    );
  }

  Widget _otpCard(bool locked) {
    final buttonLabel = _otpSent
        ? (_countdown > 0 ? 'Resend in ${_countdown}s' : 'Resend OTP')
        : 'Send Transfer OTP';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.primaryLight,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Step 1: Enter 6-Digit Email OTP *',
                  style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              SizedBox(
                height: 36,
                child: OutlinedButton(
                  onPressed: (locked || _sendingOtp || _countdown > 0 || _beneficiary == null)
                      ? null
                      : _sendOtp,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    side: const BorderSide(color: AppColors.primary),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  child: _sendingOtp
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(buttonLabel, style: const TextStyle(fontSize: 12)),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          AppTextField(
            label: 'Email OTP',
            hintText: 'Enter 6-digit OTP code',
            controller: _otpCtrl,
            keyboardType: TextInputType.number,
            prefixIcon: Icons.mail_outline,
            enabled: !locked,
          ),
        ],
      ),
    );
  }

  // ---------- result ----------

  Widget _result(TransferFlowState flow) {
    final done = flow.phase == TransferPhase.succeeded;
    final color = done ? AppColors.success : AppColors.warning;
    final b = _beneficiary;

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        const SizedBox(height: AppSpacing.xl),
        Center(
          child: Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(
              done ? Icons.check_circle_outline : Icons.hourglass_top_rounded,
              color: color,
              size: 46,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          done ? 'Transfer successful' : 'Transfer is being processed',
          textAlign: TextAlign.center,
          style: AppTextStyles.heading,
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          formatInr(flow.amount, decimals: 2),
          textAlign: TextAlign.center,
          style: AppTextStyles.largeTitle,
        ),
        if (b != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'to ${b.name.isNotEmpty ? b.name : 'A/C ${b.accountNumber}'}',
              textAlign: TextAlign.center,
              style: AppTextStyles.bodySecondary,
            ),
          ),
        if (flow.receiptNumber.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'Receipt: ${flow.receiptNumber}',
              textAlign: TextAlign.center,
              style: AppTextStyles.caption,
            ),
          ),
        if (!done)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.md),
            child: Text(
              'We have not received the final confirmation yet. It will show in '
              'your transactions once the bank confirms it. Please do not send '
              'the same transfer again.',
              textAlign: TextAlign.center,
              style: AppTextStyles.bodySecondary,
            ),
          ),
        const SizedBox(height: AppSpacing.xl),
        if (flow.receiptNumber.isNotEmpty) ...[
          AppButton(
            label: 'View receipt',
            isOutlined: true,
            onPressed: () => showTransferReceiptSheet(
              context,
              receiptNumber: flow.receiptNumber,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        AppButton(label: 'Done', onPressed: () => Navigator.of(context).pop()),
      ],
    );
  }

  // ---------- history ----------

  Widget _history() {
    final async = ref.watch(transferHistoryProvider);
    final ownAccount = ref.watch(dashboardProvider).value?.accountNumber ?? '';
    return async.when<Widget>(
      loading: () => const Padding(
        padding: EdgeInsets.all(AppSpacing.md),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (e, _) => Column(
        children: [
          MessageBanner(
            type: MessageType.error,
            message: 'Could not load your transfers: ${apiErrorMessage(e)}',
          ),
          const SizedBox(height: AppSpacing.sm),
          AppButton(
            label: 'Try Again',
            isOutlined: true,
            onPressed: () => ref.invalidate(transferHistoryProvider),
          ),
        ],
      ),
      data: (list) {
        if (list.isEmpty) {
          return Text('No transfers yet.', style: AppTextStyles.bodySecondary);
        }
        return Column(children: [for (final r in list.take(10)) _historyTile(r, ownAccount)]);
      },
    );
  }

  Widget _historyTile(TransferRecordEntity r, String ownAccount) {
    final otherAccount = r.counterpartyAccount == ownAccount ? '' : r.counterpartyAccount;
    final failed = r.isFailed;
    final pending = r.isPending;
    final color = failed
        ? AppColors.textSecondary
        : r.isCredit
            ? AppColors.success
            : AppColors.error;

    return GestureDetector(
      onTap: r.receiptNumber.isEmpty
          ? null
          : () => showTransferReceiptSheet(
                context,
                receiptNumber: r.receiptNumber,
                record: r,
              ),
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: AppSpacing.sm),
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Icon(
              r.isCredit ? Icons.south_west : Icons.north_east,
              size: 20,
              color: r.isCredit ? AppColors.success : AppColors.error,
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    r.counterparty.isNotEmpty
                        ? r.counterparty
                        : (otherAccount.isNotEmpty ? 'A/C $otherAccount' : (r.isCredit ? 'Money received' : 'Transfer')),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600),
                  ),
                  Text(
                    [
                      formatDate(r.createdAt),
                      if (failed) 'Failed' else if (pending) 'Pending',
                    ].join('  \u2022  '),
                    style: AppTextStyles.caption.copyWith(
                      color: failed
                          ? AppColors.error
                          : pending
                              ? AppColors.warning
                              : AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              '${r.isCredit ? '+' : '-'}${formatInr(r.amount, decimals: 2)}',
              style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w700, color: color),
            ),
          ],
        ),
      ),
    );
  }
}