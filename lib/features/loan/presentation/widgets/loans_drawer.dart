import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';

enum LoanDrawerSection { active, applications, closed }

/// Navigation drawer for [MyLoansScreen], providing quick access to loan tabs,
/// calculators, loan application flows, payments, notifications, and support.
class LoansDrawer extends StatelessWidget {
  final String userName;
  final String userEmail;
  final LoanDrawerSection currentSection;
  final int pendingActionsCount;
  final ValueChanged<LoanDrawerSection> onSelectSection;
  final VoidCallback onOpenApplyLoan;
  final VoidCallback onOpenLoanTypes;
  final VoidCallback onOpenLoanSummary;
  final VoidCallback onOpenEmiCalculator;
  final VoidCallback onOpenFdCalculator;
  final VoidCallback onOpenPayments;
  final VoidCallback onOpenNotifications;
  final VoidCallback onOpenSupport;

  const LoansDrawer({
    super.key,
    required this.userName,
    required this.userEmail,
    required this.currentSection,
    required this.pendingActionsCount,
    required this.onSelectSection,
    required this.onOpenApplyLoan,
    required this.onOpenLoanTypes,
    required this.onOpenLoanSummary,
    required this.onOpenEmiCalculator,
    required this.onOpenFdCalculator,
    required this.onOpenPayments,
    required this.onOpenNotifications,
    required this.onOpenSupport,
  });

  void _closeAndRun(BuildContext context, VoidCallback action) {
    Navigator.of(context).pop();
    action();
  }

  @override
  Widget build(BuildContext context) {
    final displayName = userName.trim().isNotEmpty ? userName.trim() : 'Flowly Customer';
    final displaySubtitle =
        userEmail.trim().isNotEmpty ? userEmail.trim() : 'Loans & EMI Services';

    return Drawer(
      backgroundColor: AppColors.background,
      child: SafeArea(
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.md,
              ),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.08),
                border: const Border(
                  bottom: BorderSide(color: AppColors.border),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.account_balance_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          displayName,
                          style: AppTextStyles.bodyBold,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          displaySubtitle,
                          style: AppTextStyles.caption,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: AppColors.textPrimary),
                    tooltip: 'Close menu',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.md,
                ),
                children: [
                  const _DrawerSectionTitle('MY LOANS'),
                  _DrawerNavTile(
                    icon: Icons.account_balance_outlined,
                    label: 'Active Loans',
                    selected: currentSection == LoanDrawerSection.active,
                    onTap: () => _closeAndRun(
                      context,
                      () => onSelectSection(LoanDrawerSection.active),
                    ),
                  ),
                  _DrawerNavTile(
                    icon: Icons.description_outlined,
                    label: 'Applications',
                    badgeCount: pendingActionsCount,
                    selected: currentSection == LoanDrawerSection.applications,
                    onTap: () => _closeAndRun(
                      context,
                      () => onSelectSection(LoanDrawerSection.applications),
                    ),
                  ),
                  _DrawerNavTile(
                    icon: Icons.inventory_2_outlined,
                    label: 'Closed Loans',
                    selected: currentSection == LoanDrawerSection.closed,
                    onTap: () => _closeAndRun(
                      context,
                      () => onSelectSection(LoanDrawerSection.closed),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: AppSpacing.sm,
                    ),
                    child: Divider(color: AppColors.divider, height: 1),
                  ),
                  const _DrawerSectionTitle('LOAN SERVICES & TOOLS'),
                  _DrawerNavTile(
                    icon: Icons.add_circle_outline_rounded,
                    label: 'Apply for a Loan',
                    onTap: () => _closeAndRun(context, onOpenApplyLoan),
                  ),
                  _DrawerNavTile(
                    icon: Icons.category_outlined,
                    label: 'Explore Loan Types',
                    onTap: () => _closeAndRun(context, onOpenLoanTypes),
                  ),
                  _DrawerNavTile(
                    icon: Icons.pie_chart_outline_rounded,
                    label: 'Loan Summary',
                    onTap: () => _closeAndRun(context, onOpenLoanSummary),
                  ),
                  _DrawerNavTile(
                    icon: Icons.calculate_outlined,
                    label: 'EMI Calculator',
                    onTap: () => _closeAndRun(context, onOpenEmiCalculator),
                  ),
                  _DrawerNavTile(
                    icon: Icons.savings_outlined,
                    label: 'FD Calculator',
                    onTap: () => _closeAndRun(context, onOpenFdCalculator),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: AppSpacing.sm,
                    ),
                    child: Divider(color: AppColors.divider, height: 1),
                  ),
                  const _DrawerSectionTitle('PAYMENTS & SUPPORT'),
                  _DrawerNavTile(
                    icon: Icons.payments_outlined,
                    label: 'EMI & Payments',
                    onTap: () => _closeAndRun(context, onOpenPayments),
                  ),
                  _DrawerNavTile(
                    icon: Icons.notifications_outlined,
                    label: 'Notifications',
                    onTap: () => _closeAndRun(context, onOpenNotifications),
                  ),
                  _DrawerNavTile(
                    icon: Icons.support_agent_outlined,
                    label: 'Help & Support',
                    onTap: () => _closeAndRun(context, onOpenSupport),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DrawerSectionTitle extends StatelessWidget {
  final String text;
  const _DrawerSectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.md,
        AppSpacing.xs,
      ),
      child: Text(
        text,
        style: AppTextStyles.caption.copyWith(
          letterSpacing: 0.7,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _DrawerNavTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final int badgeCount;
  final VoidCallback onTap;

  const _DrawerNavTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.selected = false,
    this.badgeCount = 0,
  });

  @override
  Widget build(BuildContext context) {
    final fg = selected ? AppColors.primary : AppColors.textPrimary;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Material(
        color: selected
            ? AppColors.primary.withValues(alpha: 0.1)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: 12,
            ),
            child: Row(
              children: [
                Icon(icon, size: 21, color: fg),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    label,
                    style: AppTextStyles.body.copyWith(
                      color: fg,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                ),
                if (badgeCount > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '$badgeCount',
                      style: AppTextStyles.caption.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
