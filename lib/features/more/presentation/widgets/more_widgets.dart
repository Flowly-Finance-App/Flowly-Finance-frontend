import 'package:flowly_finance_app/core/network/dio/secure_file_loader.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';

/// White rounded card used on the More page screens (same look as the menu
/// tiles and the user card).
class MoreCard extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;

  const MoreCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(AppSpacing.md),
  });

  @override
  Widget build(BuildContext context) {
    final card = Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: AppColors.border),
      ),
      child: child,
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: onTap == null
          ? card
          : InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
              child: card,
            ),
    );
  }
}

class MoreSectionTitle extends StatelessWidget {
  final String text;
  const MoreSectionTitle(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md, bottom: AppSpacing.sm),
      child: Text(text, style: AppTextStyles.subheading),
    );
  }
}

class MoreInfoRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  const MoreInfoRow({
    super.key,
    required this.label,
    required this.value,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: AppTextStyles.bodySecondary),
          const SizedBox(width: AppSpacing.md),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: AppTextStyles.body.copyWith(
                fontWeight: FontWeight.w600,
                color: valueColor ?? AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class MoreStatusChip extends StatelessWidget {
  final String label;
  final Color color;

  const MoreStatusChip({super.key, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: AppTextStyles.caption.copyWith(
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// The customer's picture: their profile photo when there is one, otherwise
/// the first letter of the name (the same look as the More page card).
///
/// Profile photos are protected files, so they are fetched with the login
/// token ([SecureFileLoader]). Change [version] to force a re-download after
/// the photo was replaced.
class ProfileAvatar extends ConsumerStatefulWidget {
  final String name;
  final String avatarUrl;
  final double size;
  final int version;

  const ProfileAvatar({
    super.key,
    required this.name,
    required this.avatarUrl,
    this.size = 50,
    this.version = 0,
  });

  @override
  ConsumerState<ProfileAvatar> createState() => _ProfileAvatarState();
}

class _ProfileAvatarState extends ConsumerState<ProfileAvatar> {
  Future<SecureFile>? _future;

  @override
  void initState() {
    super.initState();
    _future = _start();
  }

  @override
  void didUpdateWidget(covariant ProfileAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.avatarUrl != widget.avatarUrl || oldWidget.version != widget.version) {
      // Assign synchronously without returning a Future to setState();
      // Flutter immediately calls build() right after didUpdateWidget.
      _future = _start();
    }
  }

  Future<SecureFile>? _start() {
    if (widget.avatarUrl.isEmpty) return null;
    return ref.read(secureFileLoaderProvider).load(widget.avatarUrl);
  }

  Widget _initial() {
    final size = widget.size;
    final letter = widget.name.trim().isNotEmpty ? widget.name.trim()[0].toUpperCase() : 'C';
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.primaryLight,
        borderRadius: BorderRadius.circular(size * 0.28),
      ),
      child: Center(
        child: Text(
          letter,
          style: TextStyle(
            color: AppColors.primary,
            fontSize: size * 0.44,
            fontWeight: FontWeight.w800,
            fontFamily: 'Outfit',
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final future = _future;
    if (future == null) return _initial();

    return FutureBuilder<SecureFile>(
      future: future,
      builder: (context, snapshot) {
        if (!snapshot.hasData) return _initial();
        final size = widget.size;
        return ClipRRect(
          borderRadius: BorderRadius.circular(size * 0.28),
          child: Image.memory(
            snapshot.requireData.bytes,
            width: size,
            height: size,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            errorBuilder: (_, __, ___) => _initial(),
          ),
        );
      },
    );
  }
}