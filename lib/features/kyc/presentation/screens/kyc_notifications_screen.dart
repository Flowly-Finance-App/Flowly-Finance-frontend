import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/loading_indicator.dart';
import '../../domain/entities/kyc_notification_entity.dart';
import '../providers/kyc_notifications_provider.dart';
import '../providers/kyc_status_provider.dart';
import '../widgets/kyc_formatters.dart';
import '../widgets/kyc_rejection_card.dart';
import 'video_kyc_screen.dart';

/// KYC updates from the workers: rejection notes, video call scheduled /
/// rescheduled / cancelled, approval.   GET /notifications/my?type=kyc
class KycNotificationsScreen extends ConsumerStatefulWidget {
  const KycNotificationsScreen({super.key});

  @override
  ConsumerState<KycNotificationsScreen> createState() =>
      _KycNotificationsScreenState();
}

class _KycNotificationsScreenState
    extends ConsumerState<KycNotificationsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(kycNotificationsProvider.notifier).refresh();
    });
  }

  void _open(KycNotificationEntity n) {
    ref.read(kycNotificationsProvider.notifier).markRead(n.id);

    if (n.isVideoKyc && !n.isVideoCancelled) {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (context) => const VideoKycScreen()),
      );
    } else if (n.isRejection) {
      // Reply to the worker's note: fix the details and submit again.
      startKycReply(context, ref);
    } else if (n.isApproval) {
      ref.read(kycDetailsProvider.notifier).refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(kycNotificationsProvider);
    final unread = async.value?.unreadCount ?? 0;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        title: Text('KYC updates', style: AppTextStyles.subheading),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: AppColors.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          if (unread > 0)
            TextButton(
              onPressed: () =>
                  ref.read(kycNotificationsProvider.notifier).markAllRead(),
              child: const Text('Mark all read'),
            ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () =>
              ref.read(kycNotificationsProvider.notifier).refresh(silent: false),
          child: async.when(
            loading: () => const LoadingIndicator(message: 'Loading updates...'),
            error: (error, _) => ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: [
                const SizedBox(height: AppSpacing.xxl),
                Text(
                  'Could not load updates',
                  style: AppTextStyles.heading,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text('$error',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.bodySecondary),
                const SizedBox(height: AppSpacing.lg),
                AppButton(
                  label: 'Try again',
                  onPressed: () => ref
                      .read(kycNotificationsProvider.notifier)
                      .refresh(silent: false),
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
                    const Icon(Icons.notifications_none_rounded,
                        size: 56, color: AppColors.textSecondary),
                    const SizedBox(height: AppSpacing.md),
                    Text('No updates yet',
                        style: AppTextStyles.heading, textAlign: TextAlign.center),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Messages from our verification team will appear here.',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.bodySecondary,
                    ),
                  ],
                );
              }

              return ListView.builder(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(AppSpacing.lg),
                itemCount: page.items.length,
                itemBuilder: (context, index) => _tile(page.items[index]),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _tile(KycNotificationEntity n) {
    final IconData icon;
    final Color color;
    if (n.isRejection) {
      icon = Icons.error_outline;
      color = AppColors.warning;
    } else if (n.isVideoKyc) {
      icon = Icons.videocam_outlined;
      color = AppColors.primary;
    } else if (n.isApproval) {
      icon = Icons.verified_outlined;
      color = AppColors.success;
    } else {
      icon = Icons.info_outline;
      color = AppColors.textSecondary;
    }

    final hint = n.isRejection
        ? 'Tap to reply with updated documents'
        : (n.isVideoKyc && !n.isVideoCancelled)
            ? 'Tap to open your video call'
            : null;

    return GestureDetector(
      onTap: () => _open(n),
      child: Container(
        margin: const EdgeInsets.only(bottom: AppSpacing.sm),
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: n.isRead ? AppColors.surface : AppColors.primary.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          border: Border.all(color: n.isRead ? AppColors.border : AppColors.primary),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    n.title,
                    style: AppTextStyles.body.copyWith(
                      fontWeight: n.isRead ? FontWeight.w500 : FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(n.message, style: AppTextStyles.bodySecondary),
                  if (hint != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      hint,
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  const SizedBox(height: 4),
                  Text(formatKycAgo(n.createdAt), style: AppTextStyles.caption),
                ],
              ),
            ),
            if (!n.isRead)
              Container(
                width: 8,
                height: 8,
                margin: const EdgeInsets.only(top: 6),
                decoration: const BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
