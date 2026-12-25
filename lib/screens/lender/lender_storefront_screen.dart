import '../support/my_reputation_screen.dart';
import '../support/help_centre_screen.dart';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/mehru_colors.dart';
import '../../core/theme/mehru_typography.dart';
import '../../models/account_mode.dart';
import '../../providers/auth_provider.dart';
import '../../providers/lender_provider.dart';
import '../../widgets/mehru_avatar.dart';
import '../../widgets/mehru_button.dart';
import '../../widgets/mehru_card.dart';
import '../settings/account_settings_screen.dart';
import '../profile/payment_account_screen.dart';
import '../marketplace/outfit_preview_screen.dart';
import 'lender_registration_screen.dart';

/// Lender storefront & profile screen displaying public storefront details,
/// trust indicators, rental policies, and reserved space for future modules.
class LenderStorefrontScreen extends StatelessWidget {
  const LenderStorefrontScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final lenderProv = context.watch<LenderProvider>();
    final lender = lenderProv.lenderProfile;
    final userProfile = auth.userProfile;
    final uid = auth.firebaseUser?.uid;

    final storefrontName = lender?.storefrontName.isNotEmpty == true
        ? lender!.storefrontName
        : (userProfile?.fullName ?? 'Your Storefront');
    final city = lender?.city ?? userProfile?.city ?? 'Pakistan';

    return Scaffold(
      backgroundColor: MehruColors.ivory,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'Storefront',
                      style: MehruTypography.headlineMedium(),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Account Settings',
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const AccountSettingsScreen(),
                      ),
                    ),
                    icon: const Icon(
                      Icons.settings_outlined,
                      color: MehruColors.wine,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (uid != null)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.account_balance_wallet_outlined),
                  title: const Text('Private payment account'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => PaymentAccountScreen(uid: uid),
                    ),
                  ),
                ),
              Row(
                children: [
                  MehruAvatar(
                    name: storefrontName,
                    imageUrl: lender?.logoUrl,
                    radius: 34,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          storefrontName,
                          style: MehruTypography.headlineMedium(),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${lender?.lenderType.title ?? 'Lender'} · $city',
                          style: MehruTypography.bodyMedium(),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (lender != null) ...[
                const SizedBox(height: 16),
                Text(lender.description, style: MehruTypography.bodyLarge()),
              ],
              const SizedBox(height: 18),
              // Trust indicators
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _Badge(
                    icon: Icons.verified_outlined,
                    label: (auth.firebaseUser?.emailVerified ?? false)
                        ? 'Email Verified'
                        : 'Email Unverified',
                  ),
                  if (lender != null)
                    const _Badge(
                      icon: Icons.handshake_outlined,
                      label: 'Lender Terms Accepted',
                    ),
                  if (lender != null)
                    _Badge(
                      icon: Icons.schedule_outlined,
                      label: lender.collectionHours,
                    ),
                ],
              ),
              const SizedBox(height: 20),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.help_outline),
                title: const Text('Help Centre'),
                onTap: () => openSafetyPage(context, const HelpCentreScreen()),
              ),
              if (lender != null)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.star_outline),
                  title: const Text('Reviews and reputation'),
                  onTap: () => openSafetyPage(
                    context,
                    MyReputationScreen(uid: lender.uid, lender: true),
                  ),
                ),
              // Switch to Customer Mode
              MehruCard(
                backgroundColor: MehruColors.blushLight,
                borderColor: MehruColors.rose.withValues(alpha: 0.4),
                onTap: auth.isLoading
                    ? null
                    : () => auth.switchActiveMode(AccountMode.customer),
                child: Row(
                  children: [
                    const Icon(
                      Icons.swap_horiz_rounded,
                      color: MehruColors.wine,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Switch to Customer Mode',
                            style: MehruTypography.titleMedium(
                              color: MehruColors.wine,
                            ),
                          ),
                          Text(
                            'Browse and rent occasionwear using the same account',
                            style: MehruTypography.bodySmall(),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 16,
                      color: MehruColors.wine,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              if (lender != null)
                MehruButton(
                  label: 'View public storefront',
                  variant: MehruButtonVariant.secondary,
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          PublicStorefrontScreen(lenderId: lender.uid),
                    ),
                  ),
                ),
              const SizedBox(height: 22),
              if (lender != null) ...[
                Text(
                  'R E N T A L   P O L I C I E S',
                  style: MehruTypography.fieldLabel(),
                ),
                const SizedBox(height: 10),
                MehruCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _PolicyItem(
                        title: 'Cleaning & Preparation',
                        value:
                            '${lender.cleaningPrepDays} day(s) between rentals',
                      ),
                      const Divider(height: 22),
                      _PolicyItem(
                        title: 'General Rental Terms',
                        value: lender.generalRentalTerms,
                      ),
                      const Divider(height: 22),
                      _PolicyItem(
                        title: 'Alteration Policy',
                        value: lender.alterationPolicy,
                      ),
                      const Divider(height: 22),
                      _PolicyItem(
                        title: 'Late-Return Policy',
                        value: lender.lateReturnPolicy,
                      ),
                      const Divider(height: 22),
                      _PolicyItem(
                        title: 'Damage Policy',
                        value: lender.damagePolicy,
                      ),
                      const Divider(height: 22),
                      _PolicyItem(
                        title: 'Missing Accessory Policy',
                        value: lender.missingAccessoryPolicy,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                MehruCard(
                  backgroundColor: MehruColors.surfaceWarm,
                  child: Row(
                    children: [
                      const Icon(
                        Icons.lock_outline_rounded,
                        size: 18,
                        color: MehruColors.wine,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Exact collection address and private contact number are stored in your restricted lender record and hidden from public view.',
                          style: MehruTypography.bodySmall(),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
              ],
              MehruButton(
                label: lender == null
                    ? 'Complete Lender Setup'
                    : 'Edit storefront & policies',
                variant: lender == null
                    ? MehruButtonVariant.primary
                    : MehruButtonVariant.secondary,
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          LenderRegistrationScreen(isEditing: lender != null),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: MehruColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: MehruColors.beige),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: MehruColors.wine),
          const SizedBox(width: 6),
          Text(
            label,
            style: MehruTypography.bodySmall(color: MehruColors.textPrimary),
          ),
        ],
      ),
    );
  }
}

class _PolicyItem extends StatelessWidget {
  const _PolicyItem({required this.title, required this.value});

  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title.toUpperCase(), style: MehruTypography.fieldLabel()),
        const SizedBox(height: 4),
        Text(
          value,
          style: MehruTypography.bodyMedium(color: MehruColors.textPrimary),
        ),
      ],
    );
  }
}
