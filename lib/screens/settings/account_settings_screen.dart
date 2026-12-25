import '../support/help_centre_screen.dart';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/mehru_colors.dart';
import '../../core/theme/mehru_typography.dart';
import '../../providers/auth_provider.dart';
import '../../providers/lender_provider.dart';
import '../../providers/profile_provider.dart';
import '../../widgets/mehru_card.dart';
import '../../widgets/mehru_header.dart';
import '../../widgets/mehru_legal_sheet.dart';
import '../profile/edit_profile_screen.dart';
import '../profile/measurements_screen.dart';
import '../profile/payment_account_screen.dart';
import '../profile/style_questionnaire_screen.dart';
import 'change_password_screen.dart';

/// Functional Account Settings screen (every control performs a real action).
class AccountSettingsScreen extends StatelessWidget {
  const AccountSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final profileProv = context.watch<ProfileProvider>();
    final uid = auth.firebaseUser?.uid;
    final gulConsent = profileProv.stylePreferences?.gulConsent ?? false;

    return Scaffold(
      backgroundColor: MehruColors.ivory,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const MehruHeader(
                title: 'Account settings.',
                showBackButton: true,
              ),
              const SizedBox(height: 20),
              Text(
                'P R O F I L E   &   S E C U R I T Y',
                style: MehruTypography.fieldLabel(),
              ),
              const SizedBox(height: 10),
              MehruCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    _SettingsRow(
                      icon: Icons.person_outline_rounded,
                      title: 'Personal information',
                      subtitle: 'Name, phone number & city',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const EditProfileScreen(),
                        ),
                      ),
                    ),
                    const Divider(height: 1),
                    _SettingsRow(
                      icon: Icons.lock_outline_rounded,
                      title: 'Change password',
                      subtitle: 'Update your Firebase account password',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const ChangePasswordScreen(),
                        ),
                      ),
                    ),
                    if (uid != null) ...[
                      const Divider(height: 1),
                      _SettingsRow(
                        icon: Icons.account_balance_wallet_outlined,
                        title: 'Private payment account',
                        subtitle: 'Your registered payment platform and number',
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => PaymentAccountScreen(uid: uid),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'S T Y L E   &   A I   P E R S O N A L I S A T I O N',
                style: MehruTypography.fieldLabel(),
              ),
              const SizedBox(height: 10),
              MehruCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    _SettingsRow(
                      icon: Icons.palette_outlined,
                      title: 'Style preferences',
                      subtitle: 'Occasions, colours, fabrics & budget',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const StyleQuestionnaireScreen(),
                        ),
                      ),
                    ),
                    const Divider(height: 1),
                    _SettingsRow(
                      icon: Icons.straighten_rounded,
                      title: 'Measurements',
                      subtitle: 'Private fit dimensions (in / cm)',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const MeasurementsScreen(),
                        ),
                      ),
                    ),
                    const Divider(height: 1),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.auto_awesome_outlined,
                            size: 21,
                            color: MehruColors.wine,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'AI personalisation consent',
                                  style: MehruTypography.titleMedium(),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Allow Gul to remember your style & fit preferences',
                                  style: MehruTypography.bodySmall(),
                                ),
                              ],
                            ),
                          ),
                          Switch.adaptive(
                            value: gulConsent,
                            activeTrackColor: MehruColors.wine,
                            onChanged: (uid == null || profileProv.isLoading)
                                ? null
                                : (val) => profileProv.setGulConsent(uid, val),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'P R I V A C Y   &   L E G A L',
                style: MehruTypography.fieldLabel(),
              ),
              const SizedBox(height: 10),
              MehruCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    _SettingsRow(
                      icon: Icons.shield_outlined,
                      title: 'Privacy & data protection',
                      subtitle: 'How Mehru protects your private records',
                      onTap: () => _showPrivacyOverview(context),
                    ),
                    const Divider(height: 1),
                    _SettingsRow(
                      icon: Icons.description_outlined,
                      title: 'Terms and Conditions',
                      subtitle: 'Read Mehru platform terms',
                      onTap: () => MehruLegalSheet.show(
                        context,
                        LegalDocumentType.terms,
                      ),
                    ),
                    const Divider(height: 1),
                    _SettingsRow(
                      icon: Icons.privacy_tip_outlined,
                      title: 'Privacy Policy',
                      subtitle: 'Read Mehru privacy commitments',
                      onTap: () => MehruLegalSheet.show(
                        context,
                        LegalDocumentType.privacy,
                      ),
                    ),
                    const Divider(height: 1),
                    _SettingsRow(
                      icon: Icons.shield_outlined,
                      title: 'Rental safety',
                      subtitle: 'Checkout, handover and reporting',
                      onTap: () =>
                          openSafetyPage(context, const RentalSafetyScreen()),
                    ),
                    const Divider(height: 1),
                    _SettingsRow(
                      icon: Icons.block_outlined,
                      title: 'Blocked accounts',
                      subtitle: 'Manage blocked accounts',
                      onTap: () => openSafetyPage(
                        context,
                        const BlockedAccountsScreen(),
                      ),
                    ),
                    const Divider(height: 1),
                    _SettingsRow(
                      icon: Icons.logout_rounded,
                      title: 'Log out',
                      subtitle: 'End your current session',
                      isDestructive: true,
                      onTap: () async {
                        context.read<ProfileProvider>().resetLocalState();
                        context.read<LenderProvider>().resetLocalState();
                        await auth.signOut();
                        if (context.mounted) {
                          Navigator.of(context).popUntil((r) => r.isFirst);
                        }
                      },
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

  void _showPrivacyOverview(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: MehruColors.ivory,
        title: Text(
          'Your Privacy on Mehru',
          style: MehruTypography.headlineMedium(),
        ),
        content: Text(
          '• Your style preferences and body measurements are stored privately under your account.\n'
          '• Exact lender collection addresses and private contact numbers are restricted and never shown publicly.\n'
          '• Mehru never collects CNICs, government IDs, or biometric data.',
          style: MehruTypography.bodyMedium(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(
              'Got it',
              style: MehruTypography.button(color: MehruColors.wine),
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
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
                  Text(title, style: MehruTypography.titleMedium(color: fg)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: MehruTypography.bodySmall()),
                ],
              ),
            ),
            const Icon(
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
