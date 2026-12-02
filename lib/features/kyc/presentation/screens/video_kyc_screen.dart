import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/loading_indicator.dart';
import '../../domain/entities/video_kyc_session_entity.dart';
import '../providers/kyc_status_provider.dart';
import '../providers/video_kyc_provider.dart';
import '../widgets/kyc_formatters.dart';
import '../providers/media_permission_provider.dart';
import 'video_kyc_call_screen.dart';
import 'video_kyc_permission_screen.dart';

/// Pre-call screen for the Video KYC session a worker assigned to the customer:
/// session details -> recording consent -> join the call.
class VideoKycScreen extends ConsumerStatefulWidget {
  const VideoKycScreen({super.key});

  @override
  ConsumerState<VideoKycScreen> createState() => _VideoKycScreenState();
}

class _VideoKycScreenState extends ConsumerState<VideoKycScreen> {
  Timer? _timer;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(videoKycProvider.notifier).refresh();
    });
    // So "Join" becomes available as soon as the call window opens.
    _timer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (mounted) ref.read(videoKycProvider.notifier).refresh();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _setConsent(bool given) async {
    setState(() => _busy = true);
    try {
      await ref.read(videoKycProvider.notifier).giveConsent(given);
      if (!mounted) return;
      _snack(given
          ? 'Thanks — recording consent saved'
          : 'Consent declined. The officer cannot record the call, so KYC cannot be completed.');
    } catch (e) {
      if (mounted) _snack('$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// True when camera + microphone are allowed. If not, shows the permission
  /// screen and returns what the user ended up with.
  Future<bool> _ensureMediaPermissions() async {
    final current = await ref.read(mediaPermissionProvider.notifier).refresh();
    if (current.allGranted) return true;
    if (!mounted) return false;

    final granted = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const VideoKycPermissionScreen()),
    );
    return granted == true;
  }

  Future<void> _join(VideoKycSessionEntity session) async {
    if (!session.recordingConsentGiven) {
      _snack('Please agree to the recording consent first');
      return;
    }

    // Camera + microphone first, so we never mark the call as joined and
    // then fail to open the camera.
    final hasMedia = await _ensureMediaPermissions();
    if (!hasMedia || !mounted) return;

    setState(() => _busy = true);
    try {
      final join = await ref.read(videoKycProvider.notifier).join();
      if (!mounted) return;

      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (context) => VideoKycCallScreen(
            sessionId: join.sessionId,
            iceServers: join.iceServers,
          ),
        ),
      );

      // Back from the call: pick up the new session / KYC state.
      if (!mounted) return;
      ref.read(videoKycProvider.notifier).refresh();
      ref.read(kycDetailsProvider.notifier).refresh();
    } catch (e) {
      // e.g. "The call opens at 03:20 PM" (HTTP 409 from the server)
      if (mounted) _snack('$e');
      if (mounted) ref.read(videoKycProvider.notifier).refresh();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sessionAsync = ref.watch(videoKycProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        title: Text('Video KYC', style: AppTextStyles.subheading),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: AppColors.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: sessionAsync.when(
          loading: () => const LoadingIndicator(message: 'Loading video KYC...'),
          error: (error, _) => _buildMessage(
            icon: Icons.cloud_off_outlined,
            title: 'Could not load your video KYC',
            body: '$error',
            actionLabel: 'Try again',
            onAction: () => ref.read(videoKycProvider.notifier).refresh(silent: false),
          ),
          data: (session) {
            if (session == null) {
              return _buildMessage(
                icon: Icons.videocam_off_outlined,
                title: 'No video call scheduled yet',
                body:
                    'A Flowly compliance officer will schedule a short video call if needed and notify you here.',
                actionLabel: 'Refresh Status',
                onAction: () => ref.read(videoKycProvider.notifier).refresh(silent: false),
              );
            }
            return _buildContent(session);
          },
        ),
      ),
    );
  }

  Widget _buildContent(VideoKycSessionEntity session) {
    return RefreshIndicator(
      onRefresh: () => ref.read(videoKycProvider.notifier).refresh(silent: false),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Your call', style: AppTextStyles.subheading),
            const SizedBox(height: AppSpacing.sm),
            _card(
              children: [
                _row('Officer',
                    session.officerName.isEmpty ? 'Flowly officer' : session.officerName),
                _row('Date & time', formatKycDateTime(session.scheduledAt)),
                _row('Duration', '${session.durationMinutes} minutes'),
                _row('Status', _statusLabel(session.status)),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            if (session.isActive && session.opensAt != null && session.closesAt != null)
              Text(
                'You can join from ${formatKycDateTime(session.opensAt)} '
                'until ${formatKycDateTime(session.closesAt)}.',
                style: AppTextStyles.caption,
              ),
            const SizedBox(height: AppSpacing.lg),
            if (session.isActive) ..._activeSection(session)
            else
              _statusNote(session),
            const SizedBox(height: AppSpacing.lg),
          ],
        ),
      ),
    );
  }

  List<Widget> _activeSection(VideoKycSessionEntity session) {
    return [
      Text('Recording consent', style: AppTextStyles.subheading),
      const SizedBox(height: AppSpacing.sm),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          border: Border.all(
            color: session.recordingConsentGiven
                ? AppColors.success.withValues(alpha: 0.5)
                : AppColors.divider,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'The call is recorded for KYC verification and stored securely. '
              'The officer can only record if you agree.',
              style: AppTextStyles.bodySecondary,
            ),
            const SizedBox(height: AppSpacing.md),
            if (session.recordingConsentGiven)
              Row(
                children: [
                  const Icon(Icons.check_circle, color: AppColors.success, size: 20),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      'You agreed to recording',
                      style: AppTextStyles.body.copyWith(
                        color: AppColors.success,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _busy ? null : () => _setConsent(false),
                    child: const Text('Withdraw'),
                  ),
                ],
              )
            else ...[
              AppButton(
                label: 'I agree to recording',
                isLoading: _busy,
                onPressed: () => _setConsent(true),
              ),
              Center(
                child: TextButton(
                  onPressed: _busy ? null : () => _setConsent(false),
                  child: const Text('Decline'),
                ),
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: AppSpacing.xl),
      AppButton(
        label: 'Join video call',
        isLoading: _busy,
        onPressed: () {
          if (!session.canJoinNow) {
            _snack(session.joinBlockedReason.isNotEmpty
                ? session.joinBlockedReason
                : 'The call is not open yet');
            return;
          }
          _join(session);
        },
      ),
      if (!session.canJoinNow && session.joinBlockedReason.isNotEmpty) ...[
        const SizedBox(height: AppSpacing.sm),
        Text(session.joinBlockedReason, style: AppTextStyles.caption),
      ],
      const SizedBox(height: AppSpacing.md),
      Text(
        'Keep your ID document with you, sit in a well-lit place and allow '
        'camera and microphone access when asked.',
        style: AppTextStyles.caption,
      ),
    ];
  }

  Widget _statusNote(VideoKycSessionEntity session) {
    final String text;
    if (session.isCompleted) {
      text = 'Your video call is complete. Our team will finish the verification shortly.';
    } else if (session.isCancelled) {
      text = 'This call was cancelled by our team. You will be notified when a new time is set.';
    } else {
      text = 'You missed this call. You will be notified when a new time is set.';
    }
    return _card(
      children: [Text(text, style: AppTextStyles.bodySecondary)],
    );
  }

  String _statusLabel(String status) {
    switch (status) {
      case VideoKycSessionEntity.scheduled:
        return 'Scheduled';
      case VideoKycSessionEntity.inProgress:
        return 'In progress';
      case VideoKycSessionEntity.completed:
        return 'Completed';
      case VideoKycSessionEntity.cancelled:
        return 'Cancelled';
      case VideoKycSessionEntity.missed:
        return 'Missed';
      default:
        return status;
    }
  }

  Widget _card({required List<Widget> children}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(children: children),
    );
  }

  Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: AppTextStyles.bodySecondary),
          const SizedBox(width: AppSpacing.md),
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

  Widget _buildMessage({
    required IconData icon,
    required String title,
    required String body,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    return RefreshIndicator(
      onRefresh: () => ref.read(videoKycProvider.notifier).refresh(silent: false),
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 56, color: AppColors.textSecondary),
                    const SizedBox(height: AppSpacing.md),
                    Text(title, style: AppTextStyles.heading, textAlign: TextAlign.center),
                    const SizedBox(height: AppSpacing.xs),
                    Text(body, textAlign: TextAlign.center, style: AppTextStyles.bodySecondary),
                    if (actionLabel != null && onAction != null) ...[
                      const SizedBox(height: AppSpacing.lg),
                      AppButton(label: actionLabel, onPressed: onAction),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}