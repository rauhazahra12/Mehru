import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/mehru_colors.dart';
import '../../core/theme/mehru_typography.dart';
import '../../models/account_mode.dart';
import '../../providers/auth_provider.dart';
import '../../providers/lender_provider.dart';
import '../../providers/profile_provider.dart';
import '../../widgets/mehru_avatar.dart';
import '../../widgets/mehru_card.dart';
import '../common/module_placeholder_screen.dart';
import '../lender/lender_registration_screen.dart';
import '../settings/account_settings_screen.dart';
import 'edit_profile_screen.dart';
import 'measurements_screen.dart';
import 'style_questionnaire_screen.dart';

/// Customer Profile screen displaying avatar, name, city, email verification
/// status, Mehru Trust Profile, and navigation to profile & lender actions.
class CustomerProfileScreen extends StatelessWidget {
  const CustomerProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final profile = auth.userProfile;
    final user = auth.firebaseUser;

    final fullName = profile?.fullName.isNotEmpty == true
        ? profile!.fullName
        : (user?.displayName ?? 'Mehru Member');
    final city = profile?.city ?? 'Pakistan';
    final emailVerified = user?.emailVerified ?? false;
    final profileCompleted = profile?.profileCompleted ?? false;
    final lenderEnabled = profile?.lenderEnabled ?? false;

    return Scaffold(
      backgroundColor: MehruColors.ivory,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'M E H R U  /  Y O U R   A C C O U N T',
                style: MehruTypography.eyebrow(),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  MehruAvatar(
                    name: fullName,
                    imageUrl: profile?.profilePhotoUrl,
                    radius: 34,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          fullName,
                          style: MehruTypography.headlineMedium(),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Customer · $city, Pakistan',
                          style: MehruTypography.bodyMedium(),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Edit Profile',
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const EditProfileScreen(),
                        ),
                      );
                    },
                    icon: const Icon(
                      Icons.edit_outlined,
                      color: MehruColors.wine,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              MehruCard(
                backgroundColor: MehruColors.surfaceWarm,
                borderColor: MehruColors.blush,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          emailVerified
                              ? Icons.verified_user_outlined
                              : Icons.pending_outlined,
                          size: 18,
                          color: emailVerified
                              ? MehruColors.success
                              : MehruColors.warning,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'M E H R U   T R U S T   P R O F I L E',
                          style: MehruTypography.eyebrow(
                            color: MehruColors.wine,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _TrustChip(
                          label: emailVerified
                              ? 'Email Verified'
                              : 'Email Unverified',
                          verified: emailVerified,
                        ),
                        _TrustChip(
                          label: profileCompleted
                              ? 'Profile Complete'
                              : 'Profile Incomplete',
                          verified: profileCompleted,
                        ),
                        if (profile?.termsAcceptedAt != null)
                          const _TrustChip(
                            label: 'Terms Accepted',
                            verified: true,
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Email verification confirms inbox access; it does not represent government ID verification.',
                      style: MehruTypography.bodySmall(),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              // Become a Lender / Switch to Lender Mode CTA
              MehruCard(
                backgroundColor: MehruColors.wine,
                borderColor: MehruColors.wineDark,
                onTap: () => _handleLenderAction(context, lenderEnabled),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: MehruColors.wineDark.withValues(alpha: 0.6),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.storefront_outlined,
                        color: MehruColors.blush,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            lenderEnabled
                                ? 'Switch to Lender Mode'
                                : 'Become a Lender',
                            style: MehruTypography.titleMedium(
                              color: MehruColors.ivory,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            lenderEnabled
                                ? 'Manage your storefront, policies and listings.'
                                : 'List your outfits or boutique collection and earn.',
                            style: MehruTypography.bodySmall(
                              color: MehruColors.blush,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 16,
                      color: MehruColors.blush,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              Text(
                'P R O F I L E   &   S T Y L E',
                style: MehruTypography.fieldLabel(),
              ),
              const SizedBox(height: 10),
              MehruCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    _ProfileMenuRow(
                      icon: Icons.person_outline_rounded,
                      title: 'Edit Profile',
                      subtitle: 'Name, phone number & city',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const EditProfileScreen(),
                        ),
                      ),
                    ),
                    const Divider(height: 1),
                    _ProfileMenuRow(
                      icon: Icons.palette_outlined,
                      title: 'Style Preferences',
                      subtitle: 'Occasions, colours, budget & Gul AI consent',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const StyleQuestionnaireScreen(),
                        ),
                      ),
                    ),
                    const Divider(height: 1),
                    _ProfileMenuRow(
                      icon: Icons.straighten_rounded,
                      title: 'My Measurements',
                      subtitle: 'Private fit profile in inches or centimetres',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const MeasurementsScreen(),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'W A R D R O B E   &   R E N T A L S',
                style: MehruTypography.fieldLabel(),
              ),
              const SizedBox(height: 10),
              MehruCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    _ProfileMenuRow(
                      icon: Icons.favorite_border_rounded,
                      title: 'Saved Outfits',
                      subtitle: 'Your curated occasionwear favourites',
                      onTap: () => _openPlaceholder(
                        context,
                        eyebrow: 'M E H R U  /  W A R D R O B E',
                        title: 'Saved Outfits',
                        description:
                            'Favourites will appear here once Outfit Details & Favourites (Module 4) is added.',
                        icon: Icons.favorite_border_rounded,
                      ),
                    ),
                    const Divider(height: 1),
                    _ProfileMenuRow(
                      icon: Icons.event_note_outlined,
                      title: 'My Rentals',
                      subtitle: 'Track requests, deposits and returns',
                      onTap: () => _openPlaceholder(
                        context,
                        eyebrow: 'M E H R U  /  B O O K I N G S',
                        title: 'My Rentals',
                        description:
                            'Rental requests, active bookings, and returns will be managed here in Module 6.',
                        icon: Icons.event_note_outlined,
                      ),
                    ),
                    const Divider(height: 1),
                    _ProfileMenuRow(
                      icon: Icons.star_outline_rounded,
                      title: 'Reviews and Reputation',
                      subtitle: 'Two-way rental feedback and trust score',
                      onTap: () => _openPlaceholder(
                        context,
                        eyebrow: 'M E H R U  /  R E P U T A T I O N',
                        title: 'Reviews & Reputation',
                        description:
                            'Verified post-rental reviews and reputation badges will be introduced in Module 11.',
                        icon: Icons.star_outline_rounded,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'A C C O U N T',
                style: MehruTypography.fieldLabel(),
              ),
              const SizedBox(height: 10),
              MehruCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    _ProfileMenuRow(
                      icon: Icons.settings_outlined,
                      title: 'Account Settings',
                      subtitle: 'Password, AI consent, privacy & legal',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const AccountSettingsScreen(),
                        ),
                      ),
                    ),
                    const Divider(height: 1),
                    _ProfileMenuRow(
                      icon: Icons.help_outline_rounded,
                      title: 'Help Centre',
                      subtitle: 'Email support at ${AppConstants.supportEmail}',
                      onTap: () => _showHelpDialog(context),
                    ),
                    const Divider(height: 1),
                    _ProfileMenuRow(
                      icon: Icons.logout_rounded,
                      title: 'Log out',
                      subtitle: 'Sign out of your Mehru account',
                      isDestructive: true,
                      onTap: () => _confirmLogout(context),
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

  Future<void> _handleLenderAction(
    BuildContext context,
    bool lenderEnabled,
  ) async {
    if (!lenderEnabled) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const LenderRegistrationScreen(),
        ),
      );
      return;
    }

    final auth = context.read<AuthProvider>();
    final uid = auth.firebaseUser?.uid;
    final switched = await auth.switchActiveMode(AccountMode.lender);
    if (switched && uid != null && context.mounted) {
      context.read<LenderProvider>().loadLenderData(uid);
    }
  }

  void _openPlaceholder(
    BuildContext context, {
    required String eyebrow,
    required String title,
    required String description,
    required IconData icon,
  }) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ModulePlaceholderScreen(
          eyebrow: eyebrow,
          title: title,
          description: description,
          icon: icon,
          showBackButton: true,
        ),
      ),
    );
  }

  void _showHelpDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: MehruColors.ivory,
        title: Text('Mehru Help Centre', style: MehruTypography.headlineMedium()),
        content: Text(
          'Need help with your account, a rental, or safety?\n\n'
          'Email our support team at:\n${AppConstants.supportEmail}\n\n'
          'The full in-app Help Centre & reporting tools will be available in Module 11.',
          style: MehruTypography.bodyMedium(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(
              'Close',
              style: MehruTypography.button(color: MehruColors.wine),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: MehruColors.ivory,
        title: Text('Log out of Mehru?', style: MehruTypography.headlineMedium()),
        content: Text(
          'You can sign back in anytime with your email and password.',
          style: MehruTypography.bodyMedium(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'Cancel',
              style: MehruTypography.bodyMedium(
                color: MehruColors.textSecondary,
              ),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              'Log out',
              style: MehruTypography.button(color: MehruColors.error),
            ),
          ),
        ],
      ),
    );

    if (confirm == true && context.mounted) {
      context.read<ProfileProvider>().resetLocalState();
      context.read<LenderProvider>().resetLocalState();
      await context.read<AuthProvider>().signOut();
    }
  }
}

class _TrustChip extends StatelessWidget {
  const _TrustChip({
    required this.label,
    required this.verified,
  });

  final String label;
  final bool verified;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: verified ? MehruColors.successBg : MehruColors.warningBg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            verified ? Icons.check_circle_rounded : Icons.info_outline_rounded,
            size: 14,
            color: verified ? MehruColors.success : MehruColors.warning,
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: MehruTypography.bodySmall(
              color: verified ? MehruColors.success : MehruColors.warning,
            ).copyWith(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _ProfileMenuRow extends StatelessWidget {
  const _ProfileMenuRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.isDestructive = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool isDestructive;

  @override
  Widget build(BuildContext context) {
    final fg = isDestructive ? MehruColors.error : MehruColors.textPrimary;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Icon(
              icon,
              size: 21,
              color: isDestructive ? MehruColors.error : MehruColors.wine,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: MehruTypography.titleMedium(color: fg),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: MehruTypography.bodySmall(),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: MehruColors.textMuted,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}
