import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../home/presentation/screens/home_screen.dart';
import '../../../loan/presentation/screens/my_loans_screen.dart';
import '../../../payments/presentation/screens/payments_screen.dart';
import '../../../more/presentation/screens/more_screen.dart';
import '../../../loan/presentation/screens/loan_types_screen.dart';
import '../providers/bottom_nav_provider.dart';
import '../widgets/custom_bottom_nav_bar.dart';

/// The bottom bar has FIVE items, but only FOUR of them are tabs:
///
///   bar slot   item       what it does
///   --------   --------   -------------------------------------------
///   0          Home       shows HomeScreen        (tab 0)
///   1          Loan       shows MyLoansScreen     (tab 1)
///   2          Apply      pushes LoanTypesScreen  (not a tab)
///   3          Payments   shows PaymentsScreen    (tab 2)
///   4          More       shows MoreScreen        (tab 3)
///
/// [bottomNavIndexProvider] stores the TAB index (0-3). Other screens rely on
/// that (e.g. `setIndex(1)` = Loan tab), so it must stay a tab index. The two
/// helpers below convert between tab index and bar slot.
const int _applySlot = 2;

/// Tab index (0-3) -> bar slot (0-4). Used to highlight the selected item.
int _slotForTab(int tabIndex) => tabIndex < _applySlot ? tabIndex : tabIndex + 1;

/// Bar slot (0-4) -> tab index (0-3). Not valid for the Apply slot.
int _tabForSlot(int slot) => slot < _applySlot ? slot : slot - 1;

class MainNavigationScreen extends ConsumerWidget {
  const MainNavigationScreen({super.key});

  static const _tabs = [
    HomeScreen(), // tab 0 - bar slot 0
    MyLoansScreen(), // tab 1 - bar slot 1
    PaymentsScreen(), // tab 2 - bar slot 3
    MoreScreen(), // tab 3 - bar slot 4
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedTab = ref.watch(bottomNavIndexProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: IndexedStack(
        index: selectedTab,
        children: _tabs,
      ),
      bottomNavigationBar: CustomBottomNavBar(
        // Highlight the bar slot that belongs to the selected tab.
        currentIndex: _slotForTab(selectedTab),
        onTap: (slot) {
          if (slot == _applySlot) {
            // Apply is an action, not a tab: open Loan Types on top. The
            // highlighted tab stays as it was.
            Navigator.of(context).push(
              MaterialPageRoute(builder: (context) => const LoanTypesScreen()),
            );
            return;
          }
          ref.read(bottomNavIndexProvider.notifier).setIndex(_tabForSlot(slot));
        },
      ),
    );
  }
}