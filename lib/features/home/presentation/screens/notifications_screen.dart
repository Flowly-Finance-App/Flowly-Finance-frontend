import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/utils/api_error.dart';
import '../../../../core/utils/json_utils.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/error_success_widget.dart';
import '../../../../core/widgets/loading_indicator.dart';
import '../../../kyc/presentation/screens/kyc_screen.dart';
import '../../../kyc/presentation/screens/video_kyc_screen.dart';
import '../../../kyc/presentation/widgets/kyc_rejection_card.dart';
import '../../../loan/presentation/screens/my_loans_screen.dart';
import '../../../more/presentation/screens/help_support_screen.dart';
import '../../../payments/presentation/screens/payments_screen.dart';
import '../../domain/entities/app_notification_entity.dart';
import '../providers/notifications_provider.dart';
import 'transfer_screen.dart';

/// All the customer's notifications (`GET /api/notifications/my`):
///   * All vs Unread filter tabs (`?unreadOnly=true/false`)
///   * Type filter chips (`?type=kyc|loan|emi|deposit|transfer|support`)
///   * Mark individual or all notifications read (`PUT /notifications/:id/read`,
///     `PUT /notifications/mark-all-read`)
///   * Delete notifications (`DELETE /notifications/:id`)
///   * Report suspicious transactions (`POST /notifications/:id/report`)
///   * Deep-link navigation matching notification category
class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  static const List<({String? value, String label})> _typeOptions = [
    (value: null, label: 'All Types'),
    (value: 'kyc', label: 'KYC'),
    (value: 'emi', label: 'EMI'),
    (value: 'loan', label: 'Loans'),
    (value: 'deposit', label: 'Deposits'),
    (value: 'transfer', label: 'Transfers'),
    (value: 'support', label: 'Support'),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(notificationsProvider.notifier).refresh();
    });
  }

  Future<void> _markRead(AppNotificationEntity n) async {
    final res = await ref.read(notificationsProvider.notifier).markRead(n.id);
    if (!mounted) return;
    if (!res.ok && res.message != null) {
      showAppSnackBar(context, message: res.message!, type: MessageType.error);
    }
  }

  Future<void> _markAllRead() async {
    final res = await ref.read(notificationsProvider.notifier).markAllRead();
    if (!mounted) return;
    if (res.message != null) {
      showAppSnackBar(
        context,
        message: res.message!,
        type: res.ok ? MessageType.success : MessageType.error,
      );
    }
  }

  Future<void> _delete(AppNotificationEntity n) async {
    final res = await ref.read(notificationsProvider.notifier).delete(n.id);
    if (!mounted) return;
    if (!res.ok && res.message != null) {
      showAppSnackBar(context, message: res.message!, type: MessageType.error);
    } else if (res.ok && res.message != null) {
      showAppSnackBar(context, message: res.message!, type: MessageType.success);
    }
  }

  Future<void> _open(AppNotificationEntity n) async {
    await _markRead(n);
    if (!mounted) return;

    if (n.isKyc) {
      if (n.isVideoKyc && !n.isVideoCancelled) {
        Navigator.of(context).push(
          MaterialPageRoute(builder: (context) => const VideoKycScreen()),
        );
      } else if (n.isRejection) {
        startKycReply(context, ref);
      } else {
        Navigator.of(context).push(
          MaterialPageRoute(builder: (context) => const KycScreen()),
        );
      }
      return;
    }

    if (n.isEmi) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => PaymentsScreen(
            initialTab: 0,
            initialLoanId: n.loanId.isNotEmpty ? n.loanId : null,
          ),
        ),
      );
      return;
    }

    if (n.isLoan) {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const MyLoansScreen()),
      );
      return;
    }

    if (n.isDeposit) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => const PaymentsScreen(initialTab: 3),
        ),
      );
      return;
    }

    if (n.isTransfer) {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const TransferScreen()),
      );
      return;
    }

    if (n.isSupport) {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const HelpSupportScreen()),
      );
    }
  }

  String? _actionLabelFor(AppNotificationEntity n) {
    if (n.isKyc) {
      if (n.isVideoKyc && !n.isVideoCancelled) return 'Video KYC';
      if (n.isRejection) return 'Resubmit KYC';
      return 'Go to KYC';
    }
    if (n.isEmi) return 'Pay EMI';
    if (n.isLoan) return 'View Loan';
    if (n.isDeposit) return 'View Deposit';
    if (n.isTransfer) return 'Transfers';
    if (n.isSupport) return 'View Ticket';
    return null;
  }

  Future<void> _openReportDialog(AppNotificationEntity n) async {
    final isDebit = n.isDebitLike;
    final presets = isDebit
        ? const [
            'Unauthorized Debit',
            'Incorrect Amount',
            'Duplicate Deduction',
          ]
        : const [
            'Unknown Sender',
            'Amount Mismatch',
            'Duplicate Credit',
          ];

    String selectedPreset = presets.first;
    final customCtrl = TextEditingController();
    bool useCustom = false;

    final reason = await showDialog<String?>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          scrollable: true,
          title: Text(
            isDebit
                ? 'Report Debit & Freeze Transactions'
                : 'Report Credited Transaction',
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (isDebit)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppSpacing.sm + 2),
                  margin: const EdgeInsets.only(bottom: AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.errorLight,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                  ),
                  child: Text(
                    'Reporting an unauthorized debit immediately suspends '
                    'outgoing transfers and withdrawals until bank staff reviews.',
                    style: AppTextStyles.caption.copyWith(color: AppColors.error),
                  ),
                ),
              if (n.receiptNumber.isNotEmpty) ...[
                Text(
                  'Receipt: ${n.receiptNumber}',
                  style: AppTextStyles.caption.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
              Text('Select a reason:', style: AppTextStyles.bodyBold),
              const SizedBox(height: AppSpacing.xs),
              RadioGroup<String>(
                groupValue: useCustom ? '__custom__' : selectedPreset,
                onChanged: (val) {
                  if (val == null) return;
                  setDialogState(() {
                    if (val == '__custom__') {
                      useCustom = true;
                    } else {
                      useCustom = false;
                      selectedPreset = val;
                    }
                  });
                },
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final p in presets)
                      RadioListTile<String>(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        value: p,
                        title: Text(p, style: AppTextStyles.body),
                      ),
                    RadioListTile<String>(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      value: '__custom__',
                      title: Text('Other reason', style: AppTextStyles.body),
                    ),
                  ],
                ),
              ),
              if (useCustom) ...[
                const SizedBox(height: AppSpacing.xs),
                TextField(
                  controller: customCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    hintText: 'Describe the issue...',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(null),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                final text = useCustom
                    ? customCtrl.text.trim()
                    : selectedPreset;
                if (text.isEmpty) return;
                Navigator.of(dialogCtx).pop(text);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: isDebit ? AppColors.error : AppColors.primary,
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 42),
              ),
              child: Text(isDebit ? 'Report & Freeze' : 'Submit Report'),
            ),
          ],
        ),
      ),
    );
    customCtrl.dispose();

    if (reason == null || reason.isEmpty || !mounted) return;

    final res = await ref
        .read(notificationsProvider.notifier)
        .reportTransaction(notificationId: n.id, reason: reason);
    if (!mounted) return;
    if (res.message != null) {
      showAppSnackBar(
        context,
        message: res.message!,
        type: res.ok ? MessageType.success : MessageType.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(notificationsProvider);
    final notifier = ref.read(notificationsProvider.notifier);
    final unread = async.value?.unreadCount ?? 0;
    final unreadOnly = async.value?.unreadOnly ?? notifier.unreadOnly;
    final typeFilter = async.value?.typeFilter ?? notifier.typeFilter;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        title: Text('Notifications', style: AppTextStyles.subheading),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: AppColors.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          if (unread > 0)
            TextButton(
              onPressed: _markAllRead,
              child: const Text('Mark all read'),
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            _filterBar(
              unread: unread,
              total: async.value?.total ?? 0,
              unreadOnly: unreadOnly,
              typeFilter: typeFilter,
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () => notifier.refresh(silent: false),
                child: async.when(
                  loading: () =>
                      const LoadingIndicator(message: 'Loading notifications...'),
                  error: (error, _) => ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    children: [
                      const SizedBox(height: AppSpacing.xxl),
                      Text(
                        'Could not load notifications',
                        style: AppTextStyles.heading,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        apiErrorMessage(error),
                        textAlign: TextAlign.center,
                        style: AppTextStyles.bodySecondary,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      AppButton(
                        label: 'Try again',
                        onPressed: () => notifier.refresh(silent: false),
                      ),
                    ],
                  ),
                  data: (page) {
                    if (page.items.isEmpty) {
                      return ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        children: [
                          const SizedBox(height: AppSpacing.xxl),
                          const Icon(
                            Icons.notifications_none_rounded,
                            size: 56,
                            color: AppColors.textSecondary,
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Text(
                            page.unreadOnly
                                ? 'No unread notifications'
                                : 'No notifications yet',
                            style: AppTextStyles.heading,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            page.unreadOnly
                                ? 'You are all caught up! Switch to All to view past notifications.'
                                : 'Updates about your KYC, loans, EMIs, and payments will appear here.',
                            textAlign: TextAlign.center,
                            style: AppTextStyles.bodySecondary,
                          ),
                        ],
                      );
                    }

                    return ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.lg,
                        AppSpacing.sm,
                        AppSpacing.lg,
                        AppSpacing.lg,
                      ),
                      itemCount: page.items.length + (page.hasMore ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (index >= page.items.length) {
                          return Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: AppSpacing.sm,
                            ),
                            child: page.loadingMore
                                ? const Center(
                                    child: SizedBox(
                                      width: 22,
                                      height: 22,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    ),
                                  )
                                : TextButton(
                                    onPressed: notifier.loadMore,
                                    child: const Text('Load more'),
                                  ),
                          );
                        }
                        return _tile(page.items[index]);
                      },
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _filterBar({
    required int unread,
    required int total,
    required bool unreadOnly,
    required String? typeFilter,
  }) {
    final notifier = ref.read(notificationsProvider.notifier);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.xs,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: _segButton(
                  label: (!unreadOnly && total > 0) ? 'All ($total)' : 'All',
                  selected: !unreadOnly,
                  onTap: () => notifier.setUnreadOnly(false),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _segButton(
                  label: unread > 0 ? 'Unread ($unread)' : 'Unread',
                  selected: unreadOnly,
                  onTap: () => notifier.setUnreadOnly(true),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final opt in _typeOptions)
                  Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.xs + 2),
                    child: ChoiceChip(
                      label: Text(opt.label),
                      selected: typeFilter == opt.value,
                      onSelected: (_) => notifier.setTypeFilter(opt.value),
                      selectedColor: AppColors.primary,
                      backgroundColor: AppColors.surface,
                      side: BorderSide(
                        color: typeFilter == opt.value
                            ? AppColors.primary
                            : AppColors.border,
                      ),
                      showCheckmark: false,
                      visualDensity: VisualDensity.compact,
                      labelStyle: AppTextStyles.caption.copyWith(
                        fontWeight: FontWeight.w600,
                        color: typeFilter == opt.value
                            ? Colors.white
                            : AppColors.textPrimary,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _segButton({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : AppColors.surface,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.border,
          ),
        ),
        child: Text(
          label,
          style: AppTextStyles.body.copyWith(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : AppColors.textPrimary,
          ),
        ),
      ),
    );
  }

  // ---------- one notification ----------

  Widget _tile(AppNotificationEntity n) {
    final style = _styleFor(n);
    final actionLabel = _actionLabelFor(n);

    return Dismissible(
      key: ValueKey('notification-${n.id}'),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => _delete(n),
      background: Container(
        margin: const EdgeInsets.only(bottom: AppSpacing.sm),
        padding: const EdgeInsets.only(right: AppSpacing.lg),
        alignment: Alignment.centerRight,
        decoration: BoxDecoration(
          color: AppColors.error,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        ),
        child: const Icon(Icons.delete_outline, color: Colors.white),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        onTap: () => _open(n),
        child: Container(
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: AppSpacing.sm),
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: n.isRead
                ? AppColors.surface
                : AppColors.primary.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            border: Border.all(
              color: n.isRead ? AppColors.border : AppColors.primary,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: style.color.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(style.icon, color: style.color, size: 20),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: style.color.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            n.type.toUpperCase(),
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: style.color,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: n.isRead
                                ? AppColors.divider
                                : AppColors.primaryLight,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            n.isRead ? 'Read' : 'Unread',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: n.isRead
                                  ? AppColors.textSecondary
                                  : AppColors.primary,
                            ),
                          ),
                        ),
                        if (n.isReported) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.errorLight,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              'Reported',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: AppColors.error,
                              ),
                            ),
                          ),
                        ],
                        const Spacer(),
                        if (!n.isRead)
                          Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: AppColors.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                    if (n.title.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        n.title,
                        style: AppTextStyles.body.copyWith(
                          fontWeight: n.isRead ? FontWeight.w500 : FontWeight.w700,
                        ),
                      ),
                    ],
                    if (n.message.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(n.message, style: AppTextStyles.bodySecondary),
                    ],
                    const SizedBox(height: 6),
                    Text(
                      [
                        _timeAgo(n.createdAt),
                        if (n.isRead && n.readAt != null)
                          'Read ${_timeAgo(n.readAt)}',
                      ].where((s) => s.isNotEmpty).join(' • '),
                      style: AppTextStyles.caption,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (!n.isRead)
                          _miniActionButton(
                            icon: Icons.done_rounded,
                            label: 'Mark read',
                            color: AppColors.primary,
                            onTap: () => _markRead(n),
                          ),
                        if (actionLabel != null)
                          _miniActionButton(
                            icon: Icons.open_in_new_rounded,
                            label: actionLabel,
                            color: AppColors.primary,
                            onTap: () => _open(n),
                          ),
                        if (n.canReportTransaction)
                          _miniActionButton(
                            icon: Icons.flag_outlined,
                            label: 'Report',
                            color: AppColors.error,
                            onTap: () => _openReportDialog(n),
                          ),
                        _miniActionButton(
                          icon: Icons.delete_outline_rounded,
                          label: 'Delete',
                          color: AppColors.textSecondary,
                          onTap: () => _delete(n),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _miniActionButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withValues(alpha: 0.25)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  _TileStyle _styleFor(AppNotificationEntity n) {
    final text = '${n.type} ${n.title}'.toLowerCase();
    if (n.isRejection) {
      return const _TileStyle(Icons.error_outline, AppColors.warning);
    }
    if (text.contains('kyc') || text.contains('video')) {
      return const _TileStyle(Icons.verified_user_outlined, AppColors.primary);
    }
    if (text.contains('loan') || text.contains('emi') || text.contains('sanction')) {
      return const _TileStyle(Icons.account_balance_outlined, AppColors.primary);
    }
    if (text.contains('fd') || text.contains('fixed')) {
      return const _TileStyle(Icons.savings_outlined, AppColors.success);
    }
    if (text.contains('payment') ||
        text.contains('transfer') ||
        text.contains('deposit') ||
        text.contains('withdraw') ||
        text.contains('credit') ||
        text.contains('debit')) {
      return const _TileStyle(Icons.payments_outlined, AppColors.success);
    }
    if (text.contains('security') || text.contains('mpin') || text.contains('password')) {
      return const _TileStyle(Icons.security_outlined, AppColors.warning);
    }
    if (text.contains('ticket') || text.contains('support')) {
      return const _TileStyle(Icons.support_agent_outlined, AppColors.primary);
    }
    return const _TileStyle(Icons.notifications_none_rounded, AppColors.textSecondary);
  }

  String _timeAgo(DateTime? value) {
    if (value == null) return '';
    final diff = DateTime.now().difference(value);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
    if (diff.inHours < 24) return '${diff.inHours} h ago';
    if (diff.inDays < 7) return '${diff.inDays} d ago';
    return formatDate(value);
  }
}

class _TileStyle {
  final IconData icon;
  final Color color;
  const _TileStyle(this.icon, this.color);
}