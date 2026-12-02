import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/utils/json_utils.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/error_success_widget.dart';
import '../../../../core/widgets/loading_indicator.dart';
import '../../../apply/presentation/screens/apply_loan_intro_screen.dart';
import '../../../auth/presentation/controllers/login_controller.dart';
import '../../../home/presentation/screens/notifications_screen.dart';
import '../../../main/presentation/providers/bottom_nav_provider.dart';
import '../../../main/presentation/screens/main_navigation_screen.dart';
import '../../../more/presentation/screens/help_support_screen.dart';
import '../../../payments/presentation/screens/payments_screen.dart';
import '../../domain/entities/loan_application_entity.dart';
import '../../domain/entities/loan_summary_entity.dart';
import '../providers/loan_management_providers.dart';
import '../providers/loan_summary_provider.dart';
import '../widgets/loan_status_chip.dart';
import '../widgets/loans_drawer.dart';
import 'fd_calculator_screen.dart';
import 'loan_application_tracker_screen.dart';
import 'loan_calculator_screen.dart';
import 'loan_details_screen.dart';
import 'loan_summary_screen.dart';
import 'loan_types_screen.dart';

enum _LoanTab { active, applications, closed }

class MyLoansScreen extends ConsumerStatefulWidget {
  const MyLoansScreen({super.key});

  @override
  ConsumerState<MyLoansScreen> createState() => _MyLoansScreenState();
}

class _MyLoansScreenState extends ConsumerState<MyLoansScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  _LoanTab _tab = _LoanTab.active;

  Future<void> _refresh() async {
    ref.invalidate(loanSummaryProvider);
    await ref.read(loanApplicationsProvider.notifier).refresh();
  }

  void _openApply() => _openLoanTypes();

  void _pushScreen(Widget screen) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => screen),
    );
  }

  void _openLoanTypes() => _pushScreen(const LoanTypesScreen());

  void _openLoan(String id) => _pushScreen(LoanDetailsScreen(loanId: id));

  void _openTracker(String id) =>
      _pushScreen(LoanApplicationTrackerScreen(applicationId: id));

  void _openPayments() {
    if (context.findAncestorWidgetOfExactType<MainNavigationScreen>() != null) {
      ref.read(bottomNavIndexProvider.notifier).setIndex(2);
    } else {
      _pushScreen(const PaymentsScreen());
    }
  }

  LoanDrawerSection get _drawerSection {
    switch (_tab) {
      case _LoanTab.active:
        return LoanDrawerSection.active;
      case _LoanTab.applications:
        return LoanDrawerSection.applications;
      case _LoanTab.closed:
        return LoanDrawerSection.closed;
    }
  }

  void _selectSection(LoanDrawerSection section) {
    setState(() {
      switch (section) {
        case LoanDrawerSection.active:
          _tab = _LoanTab.active;
        case LoanDrawerSection.applications:
          _tab = _LoanTab.applications;
        case LoanDrawerSection.closed:
          _tab = _LoanTab.closed;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final appsAsync = ref.watch(loanApplicationsProvider);
    final summaryAsync = ref.watch(loanSummaryProvider);
    final user = ref.watch(currentUserProvider);
    final LoanSummaryEntity? summary =
        summaryAsync.hasValue ? summaryAsync.value : null;
    final apps = appsAsync.value ?? const <LoanApplicationEntity>[];
    final needAction = apps
        .where((a) => !a.isActive && !a.isClosed)
        .where((a) => a.canUploadDocuments || a.canAcceptSanction || a.canEsign)
        .length;

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: AppColors.background,
      drawer: LoansDrawer(
        userName: user?.name ?? '',
        userEmail: user?.email ?? '',
        currentSection: _drawerSection,
        pendingActionsCount: needAction,
        onSelectSection: _selectSection,
        onOpenApplyLoan: () => _pushScreen(const ApplyLoanIntroScreen()),
        onOpenLoanTypes: _openLoanTypes,
        onOpenLoanSummary: () => _pushScreen(const LoanSummaryScreen()),
        onOpenEmiCalculator: () => _pushScreen(const LoanCalculatorScreen()),
        onOpenFdCalculator: () => _pushScreen(const FdCalculatorScreen()),
        onOpenPayments: _openPayments,
        onOpenNotifications: () => _pushScreen(const NotificationsScreen()),
        onOpenSupport: () => _pushScreen(const HelpSupportScreen()),
      ),
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        automaticallyImplyLeading: false,
        titleSpacing: AppSpacing.lg,
        title: Row(
          children: [
            IconButton(
              icon: const Icon(Icons.menu, color: AppColors.textPrimary),
              tooltip: 'Open menu',
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              visualDensity: VisualDensity.compact,
              onPressed: () => _scaffoldKey.currentState?.openDrawer(),
            ),
            const SizedBox(width: AppSpacing.sm),
            Text('My Loans', style: AppTextStyles.subheading),
          ],
        ),
      ),
      body: SafeArea(
        child: appsAsync.when(
          loading: () => const LoadingIndicator(message: 'Loading your loans...'),
          error: (error, _) => RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: [
                MessageBanner(
                  type: MessageType.error,
                  message: 'Could not load loans: $error',
                ),
                const SizedBox(height: AppSpacing.md),
                AppButton(label: 'Try Again', onPressed: _refresh),
              ],
            ),
          ),
          data: (apps) => RefreshIndicator(
            onRefresh: _refresh,
            child: _content(apps, summary),
          ),
        ),
      ),
    );
  }

  Widget _content(List<LoanApplicationEntity> apps, LoanSummaryEntity? summary) {
    final active = apps.where((a) => a.isActive).toList();
    final closed = apps.where((a) => a.isClosed).toList();
    final applications = apps.where((a) => !a.isActive && !a.isClosed).toList();
    final needAction = applications.where((a) =>
        a.canUploadDocuments || a.canAcceptSanction || a.canEsign).length;

    final activeTotal = active.isNotEmpty
        ? active.fold<double>(0, (sum, a) => sum + a.principal)
        : (summary?.loanAmount ?? 0);
    final closedTotal = closed.fold<double>(0, (sum, a) => sum + a.principal);

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        _loanTypesBanner(),
        const SizedBox(height: AppSpacing.lg),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _tabButton('Active Loans', _tab == _LoanTab.active,
                  () => setState(() => _tab = _LoanTab.active)),
              const SizedBox(width: AppSpacing.lg),
              _tabButton(
                needAction > 0 ? 'Applications ($needAction)' : 'Applications',
                _tab == _LoanTab.applications,
                () => setState(() => _tab = _LoanTab.applications),
              ),
              const SizedBox(width: AppSpacing.lg),
              _tabButton('Closed Loans', _tab == _LoanTab.closed,
                  () => setState(() => _tab = _LoanTab.closed)),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        ..._tabBody(active, applications, closed, summary),
        const SizedBox(height: AppSpacing.xl),
        Text('Loan Summary', style: AppTextStyles.subheading),
        const SizedBox(height: AppSpacing.md),
        Center(
          child: SizedBox(
            width: 180,
            height: 180,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CustomPaint(
                  size: const Size(180, 180),
                  painter: _DonutPainter(
                    activeAmount: activeTotal,
                    closedAmount: closedTotal,
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Total Loans', style: AppTextStyles.caption),
                    const SizedBox(height: 2),
                    Text(
                      formatInr(activeTotal + closedTotal),
                      style: AppTextStyles.subheading,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _legendDot(AppColors.primary, 'Active', activeTotal),
            const SizedBox(width: AppSpacing.xl),
            _legendDot(AppColors.border, 'Closed', closedTotal),
          ],
        ),
      ],
    );
  }

  List<Widget> _tabBody(
    List<LoanApplicationEntity> active,
    List<LoanApplicationEntity> applications,
    List<LoanApplicationEntity> closed,
    LoanSummaryEntity? summary,
  ) {
    switch (_tab) {
      case _LoanTab.active:
        if (active.isNotEmpty) {
          return [for (final loan in active) _loanCard(loan, onTap: () => _openLoan(loan.id))];
        }
        // Fallback: the dashboard's active-loan endpoint still has one.
        if (summary != null && summary.loanAmount > 0) {
          return [_summaryCard(summary)];
        }
        return [
          _empty(
            icon: Icons.account_balance_outlined,
            title: 'No active loans',
            message: 'Apply for a loan and track it here.',
            showApply: true,
          ),
        ];
      case _LoanTab.applications:
        if (applications.isEmpty) {
          return [
            _empty(
              icon: Icons.description_outlined,
              title: 'No applications in progress',
              message: 'Your loan applications will appear here.',
              showApply: true,
            ),
          ];
        }
        return [
          for (final app in applications)
            _applicationCard(app, onTap: () => _openTracker(app.id)),
        ];
      case _LoanTab.closed:
        if (closed.isEmpty) {
          return [
            _empty(
              icon: Icons.inventory_2_outlined,
              title: 'No closed loans yet',
              message: 'Fully repaid loans will show up here.',
              showApply: false,
            ),
          ];
        }
        return [for (final loan in closed) _loanCard(loan, onTap: () => _openLoan(loan.id))];
    }
  }

  Widget _loanTypesBanner() {
    return Material(
      color: AppColors.primary.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        onTap: _openLoanTypes,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              const Icon(Icons.account_balance_wallet_outlined, color: AppColors.primary),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Explore Loan Types',
                      style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Personal, Vehicle & Business loans - rates, EMI and apply',
                      style: AppTextStyles.caption,
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AppColors.primary),
            ],
          ),
        ),
      ),
    );
  }

  Widget _cardShell({required Widget child, VoidCallback? onTap}) {
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: AppColors.border),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: child,
          ),
        ),
      ),
    );
  }

  Widget _cardLink(String label) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label,
            style: AppTextStyles.body.copyWith(
              color: AppColors.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 4),
          const Icon(Icons.chevron_right, color: AppColors.primary, size: 18),
        ],
      ),
    );
  }

  Widget _cardHeader(String title, LoanStage stage) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            title,
            style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
        LoanStatusChip(stage: stage),
      ],
    );
  }

  Widget _loanCard(LoanApplicationEntity loan, {required VoidCallback onTap}) {
    return _cardShell(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _cardHeader(loan.productName, loan.stage),
          const SizedBox(height: AppSpacing.md),
          _row('Loan Amount', formatInr(loan.principal)),
          _row('EMI Amount', formatInr(loan.emiAmount)),
          if (loan.interestRate > 0)
            _row('Interest Rate', '${loan.interestRate.toStringAsFixed(1)}% p.a.'),
          if (loan.isActive)
            _row('Next EMI Due', loan.nextDueDate != null ? formatDate(loan.nextDueDate) : '-'),
          _cardLink('View Loan Details'),
        ],
      ),
    );
  }

  Widget _summaryCard(LoanSummaryEntity summary) {
    return _cardShell(
      onTap: summary.loanId.isEmpty ? null : () => _openLoan(summary.loanId),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _cardHeader('Personal Loan', LoanStage.active),
          const SizedBox(height: AppSpacing.md),
          _row('Loan Amount', formatInr(summary.loanAmount)),
          _row('EMI Amount', formatInr(summary.emiAmount)),
          _row('Interest Rate', '${summary.interestRate.toStringAsFixed(1)}% p.a.'),
          _row('Next EMI Due', summary.nextEmiDate.isNotEmpty ? summary.nextEmiDate : '-'),
          if (summary.loanId.isNotEmpty) _cardLink('View Loan Details'),
        ],
      ),
    );
  }

  Widget _applicationCard(LoanApplicationEntity app, {required VoidCallback onTap}) {
    final needsAction =
        app.canUploadDocuments || app.canAcceptSanction || app.canEsign;
    final String actionText;
    if (app.canUploadDocuments) {
      actionText = 'Documents needed';
    } else if (app.canAcceptSanction) {
      actionText = 'Accept sanction letter';
    } else if (app.canEsign) {
      actionText = 'E-sign agreement';
    } else {
      actionText = '';
    }

    return _cardShell(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _cardHeader(app.productName, app.stage),
          const SizedBox(height: AppSpacing.md),
          _row('Application No.', app.applicationNumber),
          _row('Requested', formatInr(app.requestedAmount)),
          _row('Applied On', formatDate(app.appliedOn)),
          if (needsAction)
            Container(
              margin: const EdgeInsets.only(top: AppSpacing.sm),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm + 4,
                vertical: AppSpacing.sm,
              ),
              decoration: BoxDecoration(
                color: AppColors.warning.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
              ),
              child: Row(
                children: [
                  const Icon(Icons.priority_high, size: 16, color: AppColors.warning),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Action needed: $actionText',
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.warning,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          _cardLink('Track Application'),
        ],
      ),
    );
  }

  Widget _empty({
    required IconData icon,
    required String title,
    required String message,
    required bool showApply,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
      child: Column(
        children: [
          Icon(icon, size: 48, color: AppColors.textSecondary),
          const SizedBox(height: AppSpacing.md),
          Text(title, style: AppTextStyles.subheading),
          const SizedBox(height: AppSpacing.xs),
          Text(
            message,
            textAlign: TextAlign.center,
            style: AppTextStyles.bodySecondary,
          ),
          if (showApply) ...[
            const SizedBox(height: AppSpacing.lg),
            AppButton(label: 'Apply for a Loan', onPressed: _openApply),
          ],
        ],
      ),
    );
  }

  Widget _tabButton(String label, bool isSelected, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Text(
            label,
            style: AppTextStyles.body.copyWith(
              fontWeight: FontWeight.w600,
              color: isSelected ? AppColors.primary : AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 4),
          Container(
            height: 2,
            width: 80,
            color: isSelected ? AppColors.primary : Colors.transparent,
          ),
        ],
      ),
    );
  }

  Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: AppTextStyles.bodySecondary),
          const SizedBox(width: AppSpacing.sm),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _legendDot(Color color, String label, double amount) {
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: AppSpacing.xs),
        Text('$label  ${formatInr(amount)}', style: AppTextStyles.caption),
      ],
    );
  }
}

class _DonutPainter extends CustomPainter {
  final double activeAmount;
  final double closedAmount;

  _DonutPainter({required this.activeAmount, required this.closedAmount});

  @override
  void paint(Canvas canvas, Size size) {
    final total = activeAmount + closedAmount;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    const strokeWidth = 24.0;

    final bgPaint = Paint()
      ..color = AppColors.border
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawCircle(center, radius - strokeWidth / 2, bgPaint);

    if (total <= 0) return;

    final activeFraction = activeAmount / total;
    final activePaint = Paint()
      ..color = AppColors.primary
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius - strokeWidth / 2),
      -1.5708,
      6.2832 * activeFraction,
      false,
      activePaint,
    );
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) {
    return oldDelegate.activeAmount != activeAmount ||
        oldDelegate.closedAmount != closedAmount;
  }
}