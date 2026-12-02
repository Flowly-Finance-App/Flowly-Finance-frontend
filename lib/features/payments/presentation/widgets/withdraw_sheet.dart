// import 'package:flutter/material.dart';
// import 'package:flutter_riverpod/flutter_riverpod.dart';
// import '../../../../core/constants/app_colors.dart';
// import '../../../../core/constants/app_spacing.dart';
// import '../../../../core/constants/app_text_styles.dart';
// import '../../../../core/utils/json_utils.dart';
// import '../../../../core/widgets/app_button.dart';
// import '../../../../core/widgets/app_text_field.dart';
// import '../../../../core/widgets/error_success_widget.dart';
// import '../../domain/entities/savings_account_entity.dart';
// import '../providers/savings_fd_actions_provider.dart';
// import 'sf_common_widgets.dart';

// /// Withdraw money from the savings account (POST /wallet/withdraw).
// Future<void> showWithdrawSheet(
//   BuildContext parentContext, {
//   required double balance,
//   WalletConfigEntity? config,
// }) {
//   return showSfSheet(
//     parentContext,
//     builder: (_) => _WithdrawSheet(
//       parentContext: parentContext,
//       balance: balance,
//       config: config,
//     ),
//   );
// }

// class _WithdrawSheet extends ConsumerStatefulWidget {
//   final BuildContext parentContext;
//   final double balance;
//   final WalletConfigEntity? config;

//   const _WithdrawSheet({
//     required this.parentContext,
//     required this.balance,
//     required this.config,
//   });

//   @override
//   ConsumerState<_WithdrawSheet> createState() => _WithdrawSheetState();
// }

// class _WithdrawSheetState extends ConsumerState<_WithdrawSheet> {
//   final _amountCtrl = TextEditingController();
//   final _mpinCtrl = TextEditingController();
//   String? _error;

//   @override
//   void dispose() {
//     _amountCtrl.dispose();
//     _mpinCtrl.dispose();
//     super.dispose();
//   }

//   String? _validate() {
//     final text = _amountCtrl.text.replaceAll(',', '').trim();
//     if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(text)) {
//       return 'Enter a valid amount (up to 2 decimal places).';
//     }
//     final amount = double.tryParse(text);
//     if (amount == null || amount <= 0) return 'Enter an amount greater than zero.';
//     if (amount > widget.balance) {
//       return 'Amount is more than your balance '
//           '(${formatInr(widget.balance, decimals: 2)}).';
//     }
//     final cfg = widget.config;
//     if (cfg != null) {
//       if (cfg.minWithdraw > 0 && amount < cfg.minWithdraw) {
//         return 'Minimum withdrawal is ${formatInr(cfg.minWithdraw)}.';
//       }
//       if (cfg.maxWithdraw > 0 && amount > cfg.maxWithdraw) {
//         return 'Maximum withdrawal is ${formatInr(cfg.maxWithdraw)}.';
//       }
//     }
//     final mpin = _mpinCtrl.text.trim();
//     if (mpin.isNotEmpty && !RegExp(r'^\d{4,6}$').hasMatch(mpin)) {
//       return 'Your MPIN is 4 to 6 digits.';
//     }
//     return null;
//   }

//   Future<void> _submit() async {
//     final problem = _validate();
//     if (problem != null) {
//       setState(() => _error = problem);
//       return;
//     }
//     setState(() => _error = null);

//     final amount = double.parse(_amountCtrl.text.replaceAll(',', '').trim());
//     final result = await ref.read(savingsFdActionsProvider.notifier).withdraw(
//           amount: amount,
//           mpin: _mpinCtrl.text.trim(),
//         );
//     if (!mounted) return;

//     if (!result.ok) {
//       setState(() => _error = result.message);
//       return;
//     }

//     Navigator.of(context).pop();
//     if (widget.parentContext.mounted) {
//       showAppSnackBar(
//         widget.parentContext,
//         message: result.message,
//         type: MessageType.success,
//       );
//     }
//   }

//   @override
//   Widget build(BuildContext context) {
//     final busy = ref.watch(savingsFdActionsProvider);
//     final cfg = widget.config;
//     final bottomInset = MediaQuery.of(context).viewInsets.bottom;

//     return SafeArea(
//       child: SingleChildScrollView(
//         padding: EdgeInsets.fromLTRB(
//           AppSpacing.lg,
//           AppSpacing.lg,
//           AppSpacing.lg,
//           AppSpacing.lg + bottomInset,
//         ),
//         child: Column(
//           mainAxisSize: MainAxisSize.min,
//           crossAxisAlignment: CrossAxisAlignment.start,
//           children: [
//             Row(
//               children: [
//                 Expanded(child: Text('Withdraw', style: AppTextStyles.subheading)),
//                 IconButton(
//                   icon: const Icon(Icons.close),
//                   onPressed: busy ? null : () => Navigator.of(context).pop(),
//                 ),
//               ],
//             ),
//             Text(
//               'Available: ${formatInr(widget.balance, decimals: 2)}',
//               style: AppTextStyles.bodySecondary,
//             ),
//             if (cfg != null && cfg.hasLimits) ...[
//               const SizedBox(height: AppSpacing.xs),
//               Text(
//                 [
//                   if (cfg.minWithdraw > 0) 'Min ${formatInr(cfg.minWithdraw)}',
//                   if (cfg.maxWithdraw > 0) 'Max ${formatInr(cfg.maxWithdraw)}',
//                   if (cfg.dailyLimit > 0) 'Daily ${formatInr(cfg.dailyLimit)}',
//                 ].join('  \u2022  '),
//                 style: AppTextStyles.caption,
//               ),
//             ],
//             const SizedBox(height: AppSpacing.lg),
//             AppTextField(
//               label: 'Amount',
//               hintText: 'Enter amount',
//               controller: _amountCtrl,
//               keyboardType: const TextInputType.numberWithOptions(decimal: true),
//               prefixIcon: Icons.currency_rupee,
//               enabled: !busy,
//             ),
//             const SizedBox(height: AppSpacing.md),
//             AppTextField(
//               label: 'MPIN (if asked)',
//               hintText: 'Your MPIN',
//               controller: _mpinCtrl,
//               isPassword: true,
//               keyboardType: TextInputType.number,
//               prefixIcon: Icons.lock_outline,
//               enabled: !busy,
//             ),
//             if (_error != null) ...[
//               const SizedBox(height: AppSpacing.md),
//               MessageBanner(type: MessageType.error, message: _error!),
//             ],
//             const SizedBox(height: AppSpacing.lg),
//             AppButton(label: 'Withdraw', isLoading: busy, onPressed: _submit),
//             const SizedBox(height: AppSpacing.sm),
//             Text(
//               'The amount is taken from your Flowly savings account.',
//               style: AppTextStyles.caption.copyWith(color: AppColors.textSecondary),
//             ),
//           ],
//         ),
//       ),
//     );
//   }
// }