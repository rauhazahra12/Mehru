import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/mehru_colors.dart';
import '../../core/theme/mehru_typography.dart';
import '../../models/account_mode.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/mehru_button.dart';
import '../../widgets/mehru_card.dart';
import '../../widgets/mehru_status_banner.dart';

/// Minimal branded authenticated landing screen for Module 1 until
/// Customer (Module 3) and Lender (Module 5) interfaces are built.
class AuthenticatedHomeScreen extends StatelessWidget {
  const AuthenticatedHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final profile = auth.userProfile;
    final firebaseUser = auth.firebaseUser;

    final fullName = profile?.fullName.isNotEmpty == true
        ? profile!.fullName
        : (firebaseUser?.displayName ?? 'Member');
    final firstName = fullName.split(' ').first;
    final isEmailVerified = firebaseUser?.emailVerified ?? false;
    final activeMode = profile?.activeMode ?? AccountMode.customer;
    final lenderEnabled = profile?.lenderEnabled ?? false;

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
                  Text(
                    'M E H R U',
                    style: MehruTypography.eyebrow(color: MehruColors.wine),
                  ),
                  Text(
                    AppConstants.appUrduName,
                    style: MehruTypography.urduBrand(
                      fontSize: 22,
                      color: MehruColors.wine,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                'Hello, $firstName',
                style: MehruTypography.displayLarge(),
              ),
              const SizedBox(height: 6),
              Text(
                AppConstants.appTagline,
                style: MehruTypography.bodyLarge(),
              ),
              const SizedBox(height: 24),
              MehruCard(
                backgroundColor: MehruColors.wine,
                borderColor: MehruColors.wineDark,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'M E H R U   T R U S T   P R O F I L E',
                      style: MehruTypography.eyebrow(
                        color: MehruColors.blush,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Account Ready',
                      style: MehruTypography.headlineMedium(
                        color: MehruColors.ivory,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Your email is verified and your personal profile is complete. Future modules will add the occasionwear marketplace, Gul stylist, and lender studio.',
                      style: MehruTypography.bodyMedium(
                        color: MehruColors.blush.withValues(alpha: 0.9),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              if (activeMode == AccountMode.lender && !lenderEnabled) ...[
                const MehruStatusBanner(
                  type: MehruBannerType.info,
                  message:
                      'Lender mode is selected. Listing publication remains locked until Lender Registration is completed in Module 2.',
                ),
                const SizedBox(height: 18),
              ],
              MehruCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'A C C O U N T   S U M M A R Y',
                      style: MehruTypography.fieldLabel(),
                    ),
                    const SizedBox(height: 14),
                    _SummaryRow(label: 'Full Name', value: fullName),
                    const Divider(height: 22),
                    _SummaryRow(
                      label: 'Email',
                      value: profile?.email ?? firebaseUser?.email ?? '—',
                    ),
                    const Divider(height: 22),
                    _SummaryRow(
                      label: 'Email Verification',
                      value: isEmailVerified
                          ? 'Verified via Firebase Auth'
                          : 'Pending',
                      highlightColor:
                          isEmailVerified ? MehruColors.success : null,
                    ),
                    const Divider(height: 22),
                    _SummaryRow(
                      label: 'Phone',
                      value: profile?.phoneNumber ?? '—',
                    ),
                    const Divider(height: 22),
                    _SummaryRow(
                      label: 'City',
                      value: profile?.city ?? '—',
                    ),
                    const Divider(height: 22),
                    _SummaryRow(
                      label: 'Active Mode',
                      value: activeMode.title,
                    ),
                    const Divider(height: 22),
                    _SummaryRow(
                      label: 'Lender Listings',
                      value: lenderEnabled
                          ? 'Enabled'
                          : 'Pending Module 2 Registration',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),
              MehruButton(
                label: 'Log out',
                variant: MehruButtonVariant.secondary,
                isLoading: auth.isLoading,
                onPressed: () => auth.signOut(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.highlightColor,
  });

  final String label;
  final String value;
  final Color? highlightColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 124,
          child: Text(
            label,
            style: MehruTypography.bodyMedium(color: MehruColors.textMuted),
          ),
        ),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: MehruTypography.bodyMedium(
              color: highlightColor ?? MehruColors.textPrimary,
            ).copyWith(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}
