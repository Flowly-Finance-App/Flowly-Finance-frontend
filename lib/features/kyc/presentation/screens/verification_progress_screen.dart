import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../main/presentation/screens/main_navigation_screen.dart';
import '../../domain/entities/kyc_status_entity.dart';
import '../../domain/entities/video_kyc_session_entity.dart';
import '../providers/kyc_notifications_provider.dart';
import '../providers/kyc_status_provider.dart';
import '../providers/video_kyc_provider.dart';
import '../widgets/kyc_formatters.dart';
import '../widgets/kyc_rejection_card.dart';
import 'kyc_notifications_screen.dart';
import 'kyc_success_screen.dart';
import 'video_kyc_screen.dart';

class VerificationProgressScreen extends ConsumerStatefulWidget {
  const VerificationProgressScreen({super.key});

  @override
  ConsumerState<VerificationProgressScreen> createState() =>
      _VerificationProgressScreenState();
}

class _VerificationProgressScreenState
    extends ConsumerState<VerificationProgressScreen> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refreshAll());
    // Worker actions (video call scheduled, rejection, approval) show up here.
    _timer = Timer.periodic(const Duration(seconds: 15), (_) => _refreshAll());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _refreshAll({bool silent = true}) async {
    if (!mounted) return;
    try {
      await Future.wait([
        ref.read(kycDetailsProvider.notifier).refresh(silent: silent),
        ref.read(videoKycProvider.notifier).refresh(),
        ref.read(kycNotificationsProvider.notifier).refresh(),
      ]);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final detailsAsync = ref.watch(kycDetailsProvider);
    final sessionAsync = ref.watch(videoKycProvider);
    final unread = ref.watch(kycNotificationsProvider).value?.unreadCount ?? 0;

    final details = detailsAsync.value;
    final session = sessionAsync.value;

    final status = details?.status ?? KycStatusEntity.pending;
    final isVerified = status == KycStatusEntity.verified;
    final isRejected = status == KycStatusEntity.rejected;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: AppColors.textPrimary),
          onPressed: () {
            if (Navigator.of(context).canPop()) {
              Navigator.of(context).pop();
            } else {
              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (context) => const MainNavigationScreen()),
                (route) => false,
              );
            }
          },
        ),
        title: Text('Verification Status', style: AppTextStyles.subheading),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: AppColors.primary),
            onPressed: () => _refreshAll(silent: false),
            tooltip: 'Refresh Status',
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => _refreshAll(silent: false),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: Column(
              children: [
                const SizedBox(height: AppSpacing.lg),
                Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    color: (isVerified
                            ? AppColors.success
                            : isRejected
                                ? AppColors.warning
                                : AppColors.primary)
                        .withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    isVerified
                        ? Icons.verified_rounded
                        : isRejected
                            ? Icons.error_outline_rounded
                            : Icons.hourglass_top_rounded,
                    color: isVerified
                        ? AppColors.success
                        : isRejected
                            ? AppColors.warning
                            : AppColors.primary,
                    size: 44,
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                Text(
                  isVerified
                      ? 'KYC Verified'
                      : isRejected
                          ? 'Action Needed'
                          : 'Verification in Progress',
                  style: AppTextStyles.heading,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  isVerified
                      ? 'Your identity is verified and your\nFlowly account is ready.'
                      : isRejected
                          ? 'Please review the note from our team\nand send your reply below.'
                          : "We've received your details. Our officer may\nschedule a short video call to finish verification.",
                  textAlign: TextAlign.center,
                  style: AppTextStyles.bodySecondary,
                ),
                const SizedBox(height: AppSpacing.xxl),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildStep(
                        number: '1',
                        icon: Icons.check_circle,
                        iconColor: AppColors.success,
                        title: 'Application Submitted',
                        subtitle: details?.submittedAt != null
                            ? formatKycDateTime(details!.submittedAt)
                            : 'Submitted',
                        isDone: true,
                      ),
                      _buildConnector(),
                      _buildStep(
                        number: '2',
                        icon: isVerified ? Icons.check_circle : null,
                        iconColor: AppColors.success,
                        title: 'KYC under review',
                        subtitle: detailsAsync.when(
                          data: (d) => _reviewSubtitle(d, session),
                          loading: () => 'Checking status...',
                          error: (e, _) => 'Could not check status',
                        ),
                        isDone: isVerified,
                      ),
                      _buildConnector(),
                      _buildStep(
                        number: '3',
                        icon: isVerified ? Icons.check_circle : null,
                        iconColor: AppColors.success,
                        title: 'Account creation',
                        subtitle: isVerified
                            ? 'Your account is active'
                            : 'Happens automatically once approved',
                        isDone: isVerified,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),

                if (isRejected) ...[
                  KycRejectionCard(reason: details?.rejectionReason ?? ''),
                  const SizedBox(height: AppSpacing.lg),
                ],

                if (!isVerified && !isRejected) ...[
                  if (session != null) ...[
                    _VideoKycCard(session: session),
                    const SizedBox(height: AppSpacing.lg),
                  ] else ...[
                    _buildVideoKycStandbyCard(context),
                    const SizedBox(height: AppSpacing.lg),
                  ],
                ],

                _buildNotificationsTile(context, unread),
                const SizedBox(height: AppSpacing.xl),

                if (isVerified)
                  AppButton(
                    label: 'Continue',
                    onPressed: () {
                      Navigator.of(context).pushReplacement(
                        MaterialPageRoute(
                          builder: (context) => const KycSuccessScreen(),
                        ),
                      );
                    },
                  )
                else if (!isRejected) ...[
                  AppButton(
                    label: 'Refresh status',
                    isLoading: detailsAsync.isLoading,
                    onPressed: () => _refreshAll(silent: false),
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                OutlinedButton(
                  onPressed: () {
                    if (Navigator.of(context).canPop()) {
                      Navigator.of(context).pop();
                    } else {
                      Navigator.of(context).pushAndRemoveUntil(
                        MaterialPageRoute(builder: (context) => const MainNavigationScreen()),
                        (route) => false,
                      );
                    }
                  },
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    side: const BorderSide(color: AppColors.primary),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text('Back to Dashboard',
                      style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700)),
                ),
                const SizedBox(height: AppSpacing.lg),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildVideoKycStandbyCard(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.videocam_outlined, color: AppColors.primary, size: 22),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'Video KYC Status',
                  style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'If additional verification is needed, a Flowly compliance officer will schedule a short video call and notify you here.',
            style: AppTextStyles.bodySecondary,
          ),
          const SizedBox(height: AppSpacing.sm),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (context) => const VideoKycScreen()),
                );
              },
              icon: const Icon(Icons.arrow_forward, size: 14),
              label: const Text('Check Video KYC Schedule'),
            ),
          ),
        ],
      ),
    );
  }

  String _reviewSubtitle(KycStatusEntity details, VideoKycSessionEntity? session) {
    if (details.isVerified) return 'Verified';
    if (details.isRejected) return 'Rejected — please re-check documents';
    if (session != null) {
      if (session.isCompleted) return 'Video KYC done — final approval pending';
      if (session.isActive) {
        return 'Video KYC scheduled for ${formatKycDateTime(session.scheduledAt)}';
      }
      if (session.isCancelled) return 'Video KYC cancelled — waiting to be rescheduled';
      if (session.isMissed) return 'Video KYC missed — waiting to be rescheduled';
    }
    return 'Our team is verifying your documents';
  }

  Widget _buildNotificationsTile(BuildContext context, int unread) {
    return GestureDetector(
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) => const KycNotificationsScreen(),
          ),
        );
      },
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          border: Border.all(color: AppColors.divider),
        ),
        child: Row(
          children: [
            const Icon(Icons.notifications_none_rounded,
                color: AppColors.textPrimary, size: 22),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                'Updates from our team',
                style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            if (unread > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '$unread',
                  style: AppTextStyles.caption.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            const SizedBox(width: AppSpacing.xs),
            const Icon(Icons.chevron_right, color: AppColors.textSecondary),
          ],
        ),
      ),
    );
  }

  Widget _buildStep({
    required String number,
    required IconData? icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required bool isDone,
  }) {
    return SizedBox(
      width: 300,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: isDone
                  ? AppColors.success.withValues(alpha: 0.15)
                  : AppColors.surface,
              shape: BoxShape.circle,
              border: Border.all(
                color: isDone ? AppColors.success : AppColors.divider,
              ),
            ),
            child: Center(
              child: icon != null
                  ? Icon(icon, color: iconColor, size: 18)
                  : Text(
                      number,
                      style: AppTextStyles.caption.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTextStyles.body.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(subtitle, style: AppTextStyles.caption),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildConnector() {
    return Padding(
      padding: const EdgeInsets.only(left: 13),
      child: Container(width: 1, height: 24, color: AppColors.divider),
    );
  }
}

/// Worker-assigned Video KYC call summary on the progress screen.
class _VideoKycCard extends StatelessWidget {
  final VideoKycSessionEntity session;

  const _VideoKycCard({required this.session});

  @override
  Widget build(BuildContext context) {
    final String subtitle;
    if (session.isActive) {
      subtitle = formatKycDateTime(session.scheduledAt);
    } else if (session.isCompleted) {
      subtitle = 'Completed';
    } else if (session.isCancelled) {
      subtitle = 'Cancelled by our team — a new time will be shared soon';
    } else {
      subtitle = 'You missed this call — a new time will be shared soon';
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(
          color: session.isActive ? AppColors.primary : AppColors.divider,
          width: session.isActive ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.videocam_outlined,
                  color: AppColors.primary, size: 22),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'Video KYC call',
                  style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          if (session.officerName.isNotEmpty)
            Text('With ${session.officerName}', style: AppTextStyles.bodySecondary),
          Text(subtitle, style: AppTextStyles.bodySecondary),
          if (session.isActive) ...[
            const SizedBox(height: AppSpacing.md),
            AppButton(
              label: session.canJoinNow ? 'Join video call' : 'View call details',
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (context) => const VideoKycScreen(),
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}
