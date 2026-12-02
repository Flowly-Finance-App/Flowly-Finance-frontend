import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../auth/presentation/controllers/login_controller.dart';
import '../../../onboarding/presentation/screens/create_mpin_screen.dart';
import '../../domain/entities/menu_item_entity.dart';
import '../providers/more_data_providers.dart';
import '../widgets/more_menu_tile.dart';
import 'change_credential_screen.dart';

/// Security: change the MPIN and the password.
///
/// Both are changed with a 6-digit code that is e-mailed to the account's
/// address (POST /auth/otp/send, then /auth/mpin/reset or /auth/password/reset).
/// A customer who never created an MPIN is taken to the MPIN set-up screen.
class SecurityScreen extends ConsumerWidget {
  const SecurityScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    // The freshest answer (GET /auth/me) wins; the signed-in user is the fallback.
    final profile = ref.watch(profileProvider).value;
    final hasMpin = profile?.isMpinSet ?? user?.isMpinSet ?? true;
    final email = _firstNonEmpty(profile?.email, user?.email);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        centerTitle: true,
        title: Text('Security', style: AppTextStyles.subheading),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: AppColors.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            MoreMenuTile(
              item: MenuItemEntity(
                id: 'mpin',
                title: hasMpin ? 'Change MPIN' : 'Set MPIN',
                subtitle: hasMpin
                    ? 'Choose a new 4-6 digit MPIN'
                    : 'Set up a 4-6 digit MPIN via email OTP for quick login',
                icon: Icons.pin_outlined,
              ),
              onTap: () async {
                await Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => hasMpin
                        ? ChangeCredentialScreen(
                            kind: CredentialKind.mpin,
                            email: email.isEmpty ? null : email,
                          )
                        : CreateMpinScreen(
                            email: email.isEmpty ? null : email,
                          ),
                  ),
                );
                // The MPIN may have just been created: check again so this
                // tile switches from "Set MPIN" to "Change MPIN".
                if (context.mounted) ref.invalidate(profileProvider);
              },
            ),
            MoreMenuTile(
              item: const MenuItemEntity(
                id: 'password',
                title: 'Change Password',
                subtitle: 'Choose a new account password',
                icon: Icons.lock_outline,
              ),
              onTap: () async {
                await Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ChangeCredentialScreen(
                      kind: CredentialKind.password,
                      email: email.isEmpty ? null : email,
                    ),
                  ),
                );
                if (context.mounted) ref.invalidate(profileProvider);
              },
            ),
            const SizedBox(height: AppSpacing.md),
            if (email.isNotEmpty)
              Text(
                'For your safety, a 6-digit verification code is sent to $email '
                'before any change.',
                style: AppTextStyles.caption,
              ),
          ],
        ),
      ),
    );
  }
}

String _firstNonEmpty(String? primary, String? fallback) {
  if (primary != null && primary.trim().isNotEmpty) return primary.trim();
  if (fallback != null && fallback.trim().isNotEmpty) return fallback.trim();
  return '';
}