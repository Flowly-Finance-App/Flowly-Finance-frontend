import 'package:flowly_finance_app/core/utils/api_error.dart';
import 'package:flowly_finance_app/core/utils/pdf_download_utils.dart';
import 'package:flowly_finance_app/features/home/data/services/ledger_receipt_service.dart';
import 'package:flowly_finance_app/features/home/presentation/screens/statement_screen.dart';
import 'package:flowly_finance_app/features/home/presentation/screens/transfer_screen.dart';
import 'package:flowly_finance_app/features/payments/presentation/widgets/add_money_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/widgets/error_success_widget.dart';
import '../../../../core/widgets/loading_indicator.dart';
import '../../../apply/presentation/screens/apply_loan_intro_screen.dart';
import '../../../kyc/presentation/screens/kyc_screen.dart';
import '../../../payments/presentation/screens/payments_screen.dart';
import '../../domain/entities/dashboard_entity.dart';
import '../providers/dashboard_provider.dart';
import '../widgets/notification_bell.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  bool _isBalanceVisible = true;
  final NumberFormat _currencyFormat = NumberFormat.currency(locale: 'en_IN', symbol: '₹');

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  void _showReceiptBottomSheet(
    RecentActivityItemEntity item, [
    DashboardEntity? dashboard,
  ]) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      backgroundColor: Colors.white,
      builder: (_) => _LedgerReceiptSheet(
        item: item,
        dashboard: dashboard,
        currencyFormat: _currencyFormat,
        parentContext: context,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dashboardAsync = ref.watch(dashboardProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () => ref.refresh(dashboardProvider.future),
          child: dashboardAsync.when(
            loading: () => const LoadingIndicator(message: 'Loading your Flowly overview...'),
            error: (error, _) => SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                children: [
                  MessageBanner(
                    type: MessageType.error,
                    message: 'Could not load real-time dashboard: $error',
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () => ref.refresh(dashboardProvider.future),
                    style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
                    child: const Text('Retry', style: TextStyle(color: Colors.white)),
                  ),
                ],
              ),
            ),
            data: (dashboard) => SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ---------------- SUSPENDED ACCOUNT BANNER ----------------
                  if (dashboard.accountStatus == 'suspended') ...[
                    Container(
                      padding: const EdgeInsets.all(14),
                      margin: const EdgeInsets.only(bottom: AppSpacing.md),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF2F2),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFFFCA5A5), width: 1.5),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEE2E2),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(Icons.shield_outlined, color: Color(0xFFDC2626), size: 20),
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Money Transactions Temporarily Blocked',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14,
                                    color: Color(0xFF991B1B),
                                  ),
                                ),
                                SizedBox(height: 2),
                                Text(
                                  'A reported debit transaction has placed a temporary security freeze on your account. Outgoing transfers and withdrawals are paused until reviewed.',
                                  style: TextStyle(fontSize: 12, color: Color(0xFF7F1D1D)),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  // ---------------- TOP GREETING HEADER ----------------
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${_greeting()}, ${dashboard.userName.isNotEmpty ? dashboard.userName : 'Customer'} 👋',
                              style: AppTextStyles.largeTitle.copyWith(fontSize: 22),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Here is your financial overview and banking activities',
                              style: AppTextStyles.bodySecondary.copyWith(fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      const NotificationBell(),
                    ],
                  ),

                  const SizedBox(height: AppSpacing.lg),

                  // ---------------- KYC STATUS & SUBMIT KYC BANNER ----------------
                  Container(
                    padding: const EdgeInsets.all(16),
                    margin: const EdgeInsets.only(bottom: AppSpacing.md),
                    decoration: BoxDecoration(
                      color: dashboard.kycStatus == 'verified'
                          ? const Color(0xFFF0FDF4)
                          : dashboard.kycStatus == 'rejected'
                              ? const Color(0xFFFEF2F2)
                              : dashboard.kycStatus == 'under_verification'
                                  ? const Color(0xFFEFF6FF)
                                  : const Color(0xFFFFFBEB),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: dashboard.kycStatus == 'verified'
                            ? const Color(0xFF86EFAC)
                            : dashboard.kycStatus == 'rejected'
                                ? const Color(0xFFFCA5A5)
                                : dashboard.kycStatus == 'under_verification'
                                    ? const Color(0xFF93C5FD)
                                    : const Color(0xFFFCD34D),
                        width: 1.2,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: dashboard.kycStatus == 'verified'
                                    ? const Color(0xFFDCFCE7)
                                    : dashboard.kycStatus == 'rejected'
                                        ? const Color(0xFFFEE2E2)
                                        : dashboard.kycStatus == 'under_verification'
                                            ? const Color(0xFFDBEAFE)
                                            : const Color(0xFFFEF3C7),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                dashboard.kycStatus == 'verified'
                                    ? Icons.verified_rounded
                                    : dashboard.kycStatus == 'rejected'
                                        ? Icons.error_outline_rounded
                                        : dashboard.kycStatus == 'under_verification'
                                            ? Icons.hourglass_top_rounded
                                            : Icons.assignment_late_outlined,
                                color: dashboard.kycStatus == 'verified'
                                    ? const Color(0xFF16A34A)
                                    : dashboard.kycStatus == 'rejected'
                                        ? const Color(0xFFDC2626)
                                        : dashboard.kycStatus == 'under_verification'
                                            ? const Color(0xFF2563EB)
                                            : const Color(0xFFD97706),
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    dashboard.kycStatus == 'verified'
                                        ? 'KYC Verified ✓ (Account Active)'
                                        : dashboard.kycStatus == 'under_verification'
                                            ? 'KYC Submitted & Under Review'
                                            : dashboard.kycStatus == 'rejected'
                                                ? 'KYC Verification Rejected'
                                                : 'Submit KYC Documents',
                                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: AppColors.textPrimary),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    dashboard.kycStatus == 'verified'
                                        ? 'Your identity documents are verified. All savings, transfer, and loan features are fully unlocked.'
                                        : dashboard.kycStatus == 'under_verification'
                                            ? 'Documents submitted. Compliance review is underway. Real-time status will reflect here.'
                                            : dashboard.kycStatus == 'rejected'
                                                ? 'Documents could not be verified. Tap to inspect rejection reason and re-submit.'
                                                : 'Upload your Aadhaar Card, PAN Card, and live Selfie to activate your bank account and loan facilities.',
                                    style: AppTextStyles.caption.copyWith(fontSize: 12),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            ElevatedButton.icon(
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(builder: (context) => const KycScreen()),
                                ).then((_) => ref.read(dashboardProvider.notifier).refresh());
                              },
                              icon: Icon(
                                dashboard.kycStatus == 'verified'
                                    ? Icons.check_circle_outline
                                    : dashboard.kycStatus == 'under_verification'
                                        ? Icons.track_changes_rounded
                                        : Icons.upload_file_rounded,
                                size: 16,
                                color: Colors.white,
                              ),
                              label: Text(
                                dashboard.kycStatus == 'verified'
                                    ? 'View KYC Details'
                                    : dashboard.kycStatus == 'under_verification'
                                        ? 'Track KYC Status'
                                        : dashboard.kycStatus == 'rejected'
                                            ? 'Re-submit KYC'
                                            : 'Submit KYC Now',
                                style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: dashboard.kycStatus == 'verified'
                                    ? const Color(0xFF16A34A)
                                    : dashboard.kycStatus == 'rejected'
                                        ? const Color(0xFFDC2626)
                                        : AppColors.primary,
                                // Theme's minimumSize is Size.fromHeight(52) => infinite min width,
                                // which breaks layout inside a Row. Override it.
                                minimumSize: const Size(0, 40),
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  // ---------------- HERO SAVINGS & ACCOUNT BANNER ----------------
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF241531), Color(0xFF5C187B)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primary.withValues(alpha: 0.3),
                          blurRadius: 18,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'SAVINGS ACCOUNT NET BALANCE',
                              style: TextStyle(
                                color: Color(0xFFC9C3DA),
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.5,
                              ),
                            ),
                            IconButton(
                              icon: Icon(
                                _isBalanceVisible ? Icons.visibility : Icons.visibility_off,
                                color: Colors.white70,
                                size: 20,
                              ),
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                              onPressed: () => setState(() => _isBalanceVisible = !_isBalanceVisible),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _isBalanceVisible
                              ? _currencyFormat.format(dashboard.accountBalance)
                              : '₹ ••••••',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 34,
                            fontWeight: FontWeight.w800,
                            fontFamily: 'Outfit',
                            letterSpacing: -0.5,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 12,
                          runSpacing: 4,
                          children: [
                            Text(
                              'A/C: ${dashboard.accountNumber}',
                              style: const TextStyle(color: Color(0xFFE9E4F0), fontSize: 12, fontWeight: FontWeight.w600),
                            ),
                            const Text('•', style: TextStyle(color: Color(0xFFC9C3DA), fontSize: 12)),
                            Text(
                              'IFSC: ${dashboard.ifscCode}',
                              style: const TextStyle(color: Color(0xFFE9E4F0), fontSize: 12),
                            ),
                            const Text('•', style: TextStyle(color: Color(0xFFC9C3DA), fontSize: 12)),
                            Text(
                              'Branch: ${dashboard.branch}',
                              style: const TextStyle(color: Color(0xFFE9E4F0), fontSize: 12),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        const Divider(color: Colors.white24),
                        const SizedBox(height: 8),

                        // Action chips inside Hero
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            _buildHeroAction(
                              icon: Icons.swap_horiz_rounded,
                              label: 'Transfer',
                              onTap: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(builder: (context) => const TransferScreen()),
                                ).then((_) => ref.read(dashboardProvider.notifier).refresh());
                              },
                            ),
                            _buildHeroAction(
                              icon: Icons.add_circle_outline_rounded,
                              label: 'Add Money',
                              onTap: () => showAddMoneySheet(context),
                            ),
                            _buildHeroAction(
                              icon: Icons.assignment_turned_in_outlined,
                              label: dashboard.kycStatus == 'verified' ? 'KYC Status' : 'Submit KYC',
                              onTap: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(builder: (context) => const KycScreen()),
                                ).then((_) => ref.read(dashboardProvider.notifier).refresh());
                              },
                            ),
                            _buildHeroAction(
                              icon: Icons.description_outlined,
                              label: 'Statement',
                              onTap: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(builder: (context) => const StatementScreen()),
                                );
                              },
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: AppSpacing.lg),

                  // ---------------- STATS METRICS GRID ----------------
                  Text('Financial Overview', style: AppTextStyles.subheading),
                  const SizedBox(height: AppSpacing.md),
                  GridView.count(
                    crossAxisCount: 2,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    childAspectRatio: 1.45,
                    children: [
                      _buildMetricCard(
                        title: 'Active Fixed Deposits',
                        value: _currencyFormat.format(dashboard.activeFdTotal),
                        caption: '${dashboard.activeFdCount} Active Deposit(s)',
                        icon: Icons.account_balance_outlined,
                        iconBg: AppColors.successLight,
                        iconColor: AppColors.success,
                      ),
                      _buildMetricCard(
                        title: 'Outstanding Loan',
                        value: _currencyFormat.format(dashboard.loanAmount),
                        caption: dashboard.activeLoan?.productName ?? 'No Active Loan',
                        icon: Icons.credit_card_outlined,
                        iconBg: AppColors.primaryLight,
                        iconColor: AppColors.primary,
                      ),
                      _buildMetricCard(
                        title: 'Next EMI Due',
                        value: _currencyFormat.format(dashboard.activeLoan?.nextEmiAmount ?? 0),
                        caption: dashboard.activeLoan?.nextDueDate.isNotEmpty == true
                            ? 'Due: ${dashboard.activeLoan!.nextDueDate.split('T').first}'
                            : 'No upcoming EMI',
                        icon: Icons.access_time_rounded,
                        iconBg: AppColors.warningLight,
                        iconColor: AppColors.warning,
                      ),
                      _buildMetricCard(
                        title: 'KYC Status',
                        value: dashboard.kycStatus.replaceAll('_', ' ').toUpperCase(),
                        caption: dashboard.kycStatus == 'verified' ? 'Account Active ✓' : 'Tap to Complete KYC →',
                        icon: Icons.verified_user_outlined,
                        iconBg: dashboard.kycStatus == 'verified' ? AppColors.successLight : AppColors.primaryLight,
                        iconColor: dashboard.kycStatus == 'verified' ? AppColors.success : AppColors.primary,
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(builder: (context) => const KycScreen()),
                          ).then((_) => ref.read(dashboardProvider.notifier).refresh());
                        },
                      ),
                    ],
                  ),

                  const SizedBox(height: AppSpacing.lg),

                  // ---------------- ACTIVE LOAN & EMI PANEL ----------------
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Active Loan & EMI', style: AppTextStyles.subheading.copyWith(fontSize: 16)),
                            TextButton(
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (context) => PaymentsScreen(
                                      initialLoanId:
                                          dashboard.activeLoan?.id.isNotEmpty ==
                                                  true
                                              ? dashboard.activeLoan!.id
                                              : null,
                                    ),
                                  ),
                                ).then((_) => ref.read(dashboardProvider.notifier).refresh());
                              },
                              style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: Size.zero),
                              child: Text(
                                'Pay EMI Schedule →',
                                style: AppTextStyles.caption.copyWith(color: AppColors.primary, fontWeight: FontWeight.w700),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        if (dashboard.activeLoan != null) ...[
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppColors.primaryLight.withValues(alpha: 0.5),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        dashboard.activeLoan!.productName,
                                        style: AppTextStyles.bodyBold.copyWith(color: AppColors.primary),
                                      ),
                                      Text(
                                        'Principal: ${_currencyFormat.format(dashboard.activeLoan!.principal)} (${dashboard.activeLoan!.tenureMonths} mo)',
                                        style: AppTextStyles.caption,
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: AppColors.primary,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    dashboard.activeLoan!.status.toUpperCase(),
                                    style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          _buildDetailRow('Monthly EMI', _currencyFormat.format(dashboard.activeLoan!.monthlyEMI)),
                          _buildDetailRow('Outstanding Amount', _currencyFormat.format(dashboard.activeLoan!.outstandingAmount)),
                          _buildDetailRow(
                            'Next Due Date',
                            dashboard.activeLoan!.nextDueDate.isNotEmpty
                                ? dashboard.activeLoan!.nextDueDate.split('T').first
                                : 'N/A',
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (context) => PaymentsScreen(
                                      initialLoanId:
                                          dashboard.activeLoan!.id.isNotEmpty
                                              ? dashboard.activeLoan!.id
                                              : null,
                                    ),
                                  ),
                                ).then((_) => ref.read(dashboardProvider.notifier).refresh());
                              },
                              icon: const Icon(Icons.payment_rounded, size: 18),
                              label: Text(
                                dashboard.activeLoan!.nextEmiAmount > 0
                                    ? 'Pay Current EMI (${_currencyFormat.format(dashboard.activeLoan!.nextEmiAmount)})'
                                    : 'Pay Current EMI',
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                foregroundColor: Colors.white,
                                minimumSize: const Size(0, 44),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                            ),
                          ),
                        ] else ...[
                          Center(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 20),
                              child: Column(
                                children: [
                                  Icon(Icons.credit_card_off_outlined, color: AppColors.textSecondary.withValues(alpha: 0.5), size: 40),
                                  const SizedBox(height: 8),
                                  const Text('No Active Loans', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Apply for low-interest instant micro-loans with flexible tenures.',
                                    style: AppTextStyles.caption,
                                    textAlign: TextAlign.center,
                                  ),
                                  const SizedBox(height: 12),
                                  OutlinedButton(
                                    onPressed: () {
                                      Navigator.of(context).push(
                                        MaterialPageRoute(builder: (context) => const ApplyLoanIntroScreen()),
                                      );
                                    },
                                    style: OutlinedButton.styleFrom(
                                      side: const BorderSide(color: AppColors.primary),
                                    ),
                                    child: const Text('Apply for Loan', style: TextStyle(color: AppColors.primary)),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  const SizedBox(height: AppSpacing.lg),

                  // ---------------- RECENT ACCOUNT LEDGER ----------------
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Recent Account Ledger', style: AppTextStyles.subheading),
                      if (dashboard.recentActivity.isNotEmpty)
                        Text(
                          '${dashboard.recentActivity.length} entries',
                          style: AppTextStyles.caption.copyWith(color: AppColors.primary, fontWeight: FontWeight.w700),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),

                  if (dashboard.recentActivity.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Center(
                        child: Text(
                          'No recent transactions found on this account.',
                          style: AppTextStyles.bodySecondary.copyWith(fontSize: 13),
                        ),
                      ),
                    )
                  else
                    ...dashboard.recentActivity.map((txn) {
                      return InkWell(
                        onTap: () => _showReceiptBottomSheet(txn, dashboard),
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: txn.isCredit ? AppColors.successLight : AppColors.errorLight,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  txn.isCredit ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded,
                                  color: txn.isCredit ? AppColors.success : AppColors.error,
                                  size: 18,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(txn.title, style: AppTextStyles.bodyBold.copyWith(fontSize: 14)),
                                    const SizedBox(height: 2),
                                    Text(
                                      txn.date.isNotEmpty ? txn.date.split('T').first : 'Recent',
                                      style: AppTextStyles.caption.copyWith(fontSize: 11),
                                    ),
                                  ],
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    '${txn.isCredit ? '+' : '-'}${_currencyFormat.format(txn.amount)}',
                                    style: TextStyle(
                                      color: txn.isCredit ? AppColors.success : AppColors.textPrimary,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'View Receipt',
                                    style: TextStyle(
                                      color: AppColors.primary,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    }),

                  const SizedBox(height: AppSpacing.xxl),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeroAction({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Column(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: Colors.white, size: 20),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetricCard({
    required String title,
    required String value,
    required String caption,
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    VoidCallback? onTap,
  }) {
    final card = Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  title,
                  style: AppTextStyles.caption.copyWith(fontWeight: FontWeight.w600, fontSize: 11),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(color: iconBg, borderRadius: BorderRadius.circular(7)),
                child: Icon(icon, color: iconColor, size: 16),
              ),
            ],
          ),
          Text(
            value,
            style: AppTextStyles.heading.copyWith(fontSize: 16, fontFamily: 'Outfit'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            caption,
            style: AppTextStyles.caption.copyWith(color: iconColor, fontSize: 10, fontWeight: FontWeight.w600),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );

    if (onTap != null) {
      return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: card,
      );
    }
    return card;
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: AppTextStyles.bodySecondary.copyWith(fontSize: 12)),
          Text(value, style: AppTextStyles.bodyBold.copyWith(fontSize: 12)),
        ],
      ),
    );
  }
}

class _LedgerReceiptSheet extends ConsumerStatefulWidget {
  final RecentActivityItemEntity item;
  final DashboardEntity? dashboard;
  final NumberFormat currencyFormat;
  final BuildContext parentContext;

  const _LedgerReceiptSheet({
    required this.item,
    required this.dashboard,
    required this.currencyFormat,
    required this.parentContext,
  });

  @override
  ConsumerState<_LedgerReceiptSheet> createState() => _LedgerReceiptSheetState();
}

class _LedgerReceiptSheetState extends ConsumerState<_LedgerReceiptSheet> {
  Map<String, dynamic>? _details;
  bool _downloading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadDetails();
  }

  Future<void> _loadDetails() async {
    final fetched = await ref.read(ledgerReceiptServiceProvider).fetchReceiptDetails(widget.item);
    if (!mounted || fetched == null) return;
    setState(() => _details = fetched);
  }

  Future<void> _downloadPdf() async {
    if (_downloading) return;
    setState(() {
      _downloading = true;
      _error = null;
    });

    try {
      final result = await ref.read(ledgerReceiptServiceProvider).downloadReceipt(
            widget.item,
            accountNumber: widget.dashboard?.accountNumber,
            userName: widget.dashboard?.userName,
            branch: widget.dashboard?.branch,
            prefetchedDetails: _details,
          );
      if (!mounted) return;
      Navigator.of(context).pop();
      if (!widget.parentContext.mounted) return;
      final fileName = result.filePath.split(RegExp(r'[\\/]')).last;
      ScaffoldMessenger.of(widget.parentContext).showSnackBar(
        SnackBar(
          content: Text(
            result.opened
                ? 'Receipt downloaded and opened ($fileName)'
                : 'Receipt saved ($fileName)',
          ),
          backgroundColor: AppColors.success,
          action: SnackBarAction(
            label: 'Share',
            textColor: Colors.white,
            onPressed: () {
              sharePdf(
                result.filePath,
                text: 'Flowly Finance Receipt - ${widget.item.title}',
              );
            },
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _error = apiErrorMessage(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final receiptNo = (_details?['receiptNumber']?.toString().trim().isNotEmpty == true)
        ? _details!['receiptNumber'].toString().trim()
        : item.receiptNumber;
    final description = (_details?['description']?.toString().trim().isNotEmpty == true)
        ? _details!['description'].toString().trim()
        : item.title;
    final dateText = (_details?['timestamp'] ?? _details?['completedAt'] ?? item.date).toString();
    final formattedDate = dateText.contains('T') ? dateText.split('T').first : dateText;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Transaction Details', style: AppTextStyles.subheading),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: item.isCredit ? AppColors.successLight : AppColors.errorLight,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    item.status.toUpperCase(),
                    style: TextStyle(
                      color: item.isCredit ? AppColors.success : AppColors.error,
                      fontWeight: FontWeight.w700,
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            Center(
              child: Text(
                '${item.isCredit ? '+' : '-'}${widget.currencyFormat.format(item.amount)}',
                style: AppTextStyles.largeTitle.copyWith(
                  color: item.isCredit ? AppColors.success : AppColors.textPrimary,
                  fontSize: 32,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            const Divider(color: AppColors.divider),
            const SizedBox(height: AppSpacing.sm),
            _buildReceiptRow('Description', description),
            _buildReceiptRow('Date & Time', formattedDate.isEmpty ? 'Recent' : formattedDate),
            if (receiptNo.isNotEmpty) _buildReceiptRow('Receipt #', receiptNo),
            _buildReceiptRow('Category', item.category.toUpperCase()),
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.sm),
              MessageBanner(type: MessageType.error, message: _error!),
            ],
            const SizedBox(height: AppSpacing.lg),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _downloading ? null : _downloadPdf,
                icon: _downloading
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.download_rounded, color: Colors.white, size: 18),
                label: Text(
                  _downloading ? 'Downloading Receipt...' : 'Download Receipt PDF',
                  style: const TextStyle(color: Colors.white),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReceiptRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: AppTextStyles.bodySecondary.copyWith(fontSize: 13)),
          const SizedBox(width: AppSpacing.md),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: AppTextStyles.bodyBold.copyWith(fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}