import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/storage/secure_session_storage.dart';
import '../../../auth/presentation/controllers/login_controller.dart';
import '../../../auth/presentation/screens/login_screen.dart';
import '../../../kyc/presentation/screens/kyc_screen.dart';
import '../providers/more_data_providers.dart';
import '../providers/more_provider.dart';
import '../widgets/more_menu_tile.dart';
import '../widgets/more_widgets.dart';
import 'help_support_screen.dart';
import 'profile_screen.dart';
import 'security_screen.dart';

class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final menuItems = ref.watch(moreMenuProvider);
    final user = ref.watch(currentUserProvider);
    // The customer's real details come from the backend (GET /auth/me). The
    // in-memory login user is only a fallback: it is empty after the app is
    // restarted with a saved session.
    final profileAsync = ref.watch(profileProvider);
    final profile = profileAsync.value;
    final kycStatus = profile?.kycStatus ?? user?.kycStatus;
    final name = _firstFilled(profile?.name, user?.name);
    final email = _firstFilled(profile?.email, user?.email);
    final phone = _firstFilled(profile?.phone, user?.phone);
    final detailsLoading = profile == null && profileAsync.isLoading;
    final detailsFailed = profile == null && profileAsync.hasError;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        automaticallyImplyLeading: false,
        titleSpacing: AppSpacing.lg,
        title: Text('Account & Services', style: AppTextStyles.subheading),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            // Account card: the customer's name and personal details. Tapping it
            // opens the Profile screen (edit name / mobile number, change photo).
            Container(
              margin: const EdgeInsets.only(bottom: AppSpacing.lg),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (context) => const ProfileScreen()),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Row(
                      children: [
                        ProfileAvatar(
                          name: name,
                          avatarUrl: profile?.avatarUrl ?? '',
                          size: 50,
                          version: ref.watch(avatarVersionProvider),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (name.isNotEmpty)
                                Text(
                                  name,
                                  style: AppTextStyles.bodyBold.copyWith(fontSize: 16),
                                )
                              else if (detailsLoading)
                                const _PlaceholderLine(width: 140, height: 16)
                              else
                                Text(
                                  detailsFailed ? 'Could not load your details' : 'Name not set',
                                  style: AppTextStyles.bodyBold.copyWith(
                                    fontSize: 16,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              if (email.isNotEmpty)
                                _DetailLine(icon: Icons.mail_outline, text: email)
                              else if (detailsLoading)
                                const Padding(
                                  padding: EdgeInsets.only(top: 6),
                                  child: _PlaceholderLine(width: 180, height: 12),
                                ),
                              if (phone.isNotEmpty)
                                _DetailLine(icon: Icons.phone_outlined, text: phone),
                              if (detailsFailed && name.isEmpty)
                                TextButton(
                                  onPressed: () => ref.invalidate(profileProvider),
                                  style: TextButton.styleFrom(
                                    padding: EdgeInsets.zero,
                                    minimumSize: const Size(0, 28),
                                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                    alignment: Alignment.centerLeft,
                                  ),
                                  child: Text(
                                    'Tap to retry',
                                    style: AppTextStyles.caption.copyWith(
                                      color: AppColors.primary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              const SizedBox(height: 4),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: kycStatus == 'verified' ? AppColors.successLight : AppColors.primaryLight,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  kycStatus == 'verified' ? 'KYC Verified ✓' : 'KYC ${kycStatus ?? 'Pending'}',
                                  style: TextStyle(
                                    color: kycStatus == 'verified' ? AppColors.success : AppColors.primary,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            ...menuItems.map((item) {
              return MoreMenuTile(
                item: item,
                onTap: () {
                  if (item.id == 'kyc') {
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (context) => const KycScreen()),
                    );
                  } else if (item.id == 'security') {
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (context) => const SecurityScreen()),
                    );
                  } else if (item.id == 'support') {
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (context) => const HelpSupportScreen()),
                    );
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('${item.title} — coming soon')),
                    );
                  }
                },
              );
            }),

            const SizedBox(height: AppSpacing.lg),

            // Logout Button
            OutlinedButton.icon(
              onPressed: () async {
                final confirm = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Sign Out'),
                    content: const Text('Are you sure you want to sign out from Flowly?'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.of(ctx).pop(false),
                        child: const Text('Cancel'),
                      ),
                      TextButton(
                        onPressed: () => Navigator.of(ctx).pop(true),
                        style: TextButton.styleFrom(foregroundColor: AppColors.error),
                        child: const Text('Sign Out'),
                      ),
                    ],
                  ),
                );

                if (confirm == true) {
                  final storage = ref.read(secureSessionStorageProvider);
                  await storage.clearAll();
                  await storage.markLoggedOut();
                  ref.read(currentUserProvider.notifier).setUser(null);

                  if (context.mounted) {
                    Navigator.of(context).pushAndRemoveUntil(
                      MaterialPageRoute(builder: (context) => const LoginScreen()),
                      (route) => false,
                    );
                  }
                }
              },
              icon: const Icon(Icons.logout_rounded, color: AppColors.error, size: 20),
              label: const Text('Sign Out of Flowly', style: TextStyle(color: AppColors.error, fontWeight: FontWeight.w600)),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: AppColors.errorLight, width: 1.5),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusMd)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The first of [primary] / [fallback] that has text, else ''.
String _firstFilled(String? primary, String? fallback) {
  if (primary != null && primary.trim().isNotEmpty) return primary.trim();
  if (fallback != null && fallback.trim().isNotEmpty) return fallback.trim();
  return '';
}

/// One personal-detail line (email / mobile number) in the account card.
class _DetailLine extends StatelessWidget {
  final IconData icon;
  final String text;

  const _DetailLine({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Row(
        children: [
          Icon(icon, size: 14, color: AppColors.textSecondary),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.caption,
            ),
          ),
        ],
      ),
    );
  }
}

/// A grey bar shown while the details are loading, so the card never shows a
/// made-up name.
class _PlaceholderLine extends StatelessWidget {
  final double width;
  final double height;

  const _PlaceholderLine({required this.width, required this.height});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: AppColors.divider,
        borderRadius: BorderRadius.circular(6),
      ),
    );
  }
}