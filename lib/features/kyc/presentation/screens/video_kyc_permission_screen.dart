import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/widgets/app_button.dart';
import '../../domain/entities/media_permission_state.dart';
import '../providers/media_permission_provider.dart';

/// Asks for camera + microphone access before the Video KYC call.
///
/// Pops with `true` once both are granted, `false`/`null` if the user backs out:
///
/// ```dart
/// final ok = await Navigator.of(context).push<bool>(
///   MaterialPageRoute(builder: (_) => const VideoKycPermissionScreen()),
/// );
/// ```
class VideoKycPermissionScreen extends ConsumerStatefulWidget {
  const VideoKycPermissionScreen({super.key});

  @override
  ConsumerState<VideoKycPermissionScreen> createState() =>
      _VideoKycPermissionScreenState();
}

class _VideoKycPermissionScreenState
    extends ConsumerState<VideoKycPermissionScreen>
    with WidgetsBindingObserver {
  static const Color _ok = Color(0xFF5BD16B);
  static const Color _warn = Colors.amberAccent;
  static const Color _bad = Color(0xFFFF7A6B);

  bool _closing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await ref.read(mediaPermissionProvider.notifier).refresh();
      if (!mounted) return;
      if (ref.read(mediaPermissionProvider).allGranted) _continueSoon();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// The user comes back from the system Settings page: re-check silently.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      ref.read(mediaPermissionProvider.notifier).refresh();
    }
  }

  void _continueSoon() {
    if (_closing) return;
    Future.delayed(const Duration(milliseconds: 700), () {
      if (mounted) _finish(true);
    });
  }

  void _finish(bool granted) {
    if (_closing) return;
    _closing = true;
    Navigator.of(context).pop(granted);
  }

  Future<void> _allow() async {
    await ref.read(mediaPermissionProvider.notifier).request();
  }

  Future<void> _openSettings() async {
    final opened = await ref.read(mediaPermissionProvider.notifier).openSettings();
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not open Settings. Open the app settings manually.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<MediaPermissionState>(mediaPermissionProvider, (previous, next) {
      if (next.phase == MediaPermissionPhase.granted) _continueSoon();
    });

    final state = ref.watch(mediaPermissionProvider);

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white),
          onPressed: () => _finish(false),
        ),
        title: const Text(
          'Video KYC Call',
          style: TextStyle(color: Colors.white, fontSize: 16),
        ),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: constraints.maxHeight - AppSpacing.lg * 2,
              ),
              child: Center(child: _content(state)),
            ),
          ),
        ),
      ),
    );
  }

  Widget _content(MediaPermissionState state) {
    final phase = state.phase;

    final IconData icon;
    final Color color;
    final String title;
    final String message;

    switch (phase) {
      case MediaPermissionPhase.checking:
        icon = Icons.videocam_outlined;
        color = Colors.white70;
        title = 'Checking permissions...';
        message = 'Please wait a moment.';
        break;
      case MediaPermissionPhase.granted:
        icon = Icons.check_circle_rounded;
        color = _ok;
        title = "You're all set";
        message = 'Camera and microphone are allowed. Joining your Video KYC call...';
        break;
      case MediaPermissionPhase.denied:
        icon = Icons.videocam_off_rounded;
        color = _warn;
        title = 'Cannot Join Video Call';
        message = 'Camera and microphone access is required so the verification '
            'officer can see and hear you. Please allow both permissions and try again.';
        break;
      case MediaPermissionPhase.permanentlyDenied:
        icon = Icons.block_rounded;
        color = _bad;
        title = 'Permission Blocked';
        message = 'Camera or microphone access is turned off for Flowly. '
            'Open Settings, tap Permissions and allow Camera and Microphone, '
            'then come back.';
        break;
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color, size: 64),
        const SizedBox(height: AppSpacing.md),
        Text(
          title,
          style: AppTextStyles.heading.copyWith(color: Colors.white),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.sm + 4),
        Text(
          message,
          style: AppTextStyles.bodySecondary.copyWith(color: Colors.white70),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.lg),
        _permissionRow(
          icon: Icons.videocam_rounded,
          label: 'Camera',
          hint: 'To show your face and ID document',
          access: state.camera,
        ),
        const SizedBox(height: AppSpacing.sm + 4),
        _permissionRow(
          icon: Icons.mic_rounded,
          label: 'Microphone',
          hint: 'To talk with the verification officer',
          access: state.microphone,
        ),
        const SizedBox(height: AppSpacing.xl),
        ..._actions(state),
      ],
    );
  }

  List<Widget> _actions(MediaPermissionState state) {
    final returnButton = TextButton(
      onPressed: () => _finish(false),
      child: const Text(
        'Return to Video KYC',
        style: TextStyle(color: Colors.white70),
      ),
    );

    switch (state.phase) {
      case MediaPermissionPhase.checking:
        return [
          const SizedBox(
            height: 28,
            width: 28,
            child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
          ),
          const SizedBox(height: AppSpacing.md),
          returnButton,
        ];
      case MediaPermissionPhase.granted:
        return [
          AppButton(label: 'Continue', onPressed: () => _finish(true)),
        ];
      case MediaPermissionPhase.denied:
        return [
          AppButton(
            label: 'Allow & Try Again',
            isLoading: state.busy,
            onPressed: _allow,
          ),
          const SizedBox(height: AppSpacing.sm + 4),
          returnButton,
        ];
      case MediaPermissionPhase.permanentlyDenied:
        return [
          AppButton(label: 'Open Settings', onPressed: _openSettings),
          const SizedBox(height: AppSpacing.sm),
          TextButton(
            onPressed: () =>
                ref.read(mediaPermissionProvider.notifier).refresh(),
            child: const Text(
              "I've enabled it — Try Again",
              style: TextStyle(color: Colors.white),
            ),
          ),
          returnButton,
        ];
    }
  }

  Widget _permissionRow({
    required IconData icon,
    required String label,
    required String hint,
    required MediaAccess access,
  }) {
    final String statusText;
    final Color statusColor;
    switch (access) {
      case MediaAccess.granted:
        statusText = 'Allowed';
        statusColor = _ok;
        break;
      case MediaAccess.denied:
        statusText = 'Not allowed';
        statusColor = _warn;
        break;
      case MediaAccess.permanentlyDenied:
        statusText = 'Blocked';
        statusColor = _bad;
        break;
      case MediaAccess.unknown:
        statusText = 'Checking';
        statusColor = Colors.white54;
        break;
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.35),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: Colors.white, size: 20),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: AppTextStyles.bodyBold.copyWith(color: Colors.white),
                ),
                const SizedBox(height: 2),
                Text(
                  hint,
                  style: AppTextStyles.caption.copyWith(color: Colors.white60),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              statusText,
              style: AppTextStyles.caption.copyWith(
                color: statusColor,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}