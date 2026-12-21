import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/mehru_colors.dart';
import '../../core/theme/mehru_typography.dart';
import '../../models/account_mode.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/mehru_button.dart';
import '../../widgets/mehru_card.dart';
import '../../widgets/mehru_header.dart';
import '../../widgets/mehru_status_banner.dart';

/// Account mode selection screen ("Choose how you'll use Mehru").
/// Both modes belong to the same account; selecting Lender does NOT
/// grant listing publication permissions until Module 2 lender registration.
class AccountModeScreen extends StatefulWidget {
  const AccountModeScreen({super.key});

  @override
  State<AccountModeScreen> createState() => _AccountModeScreenState();
}

class _AccountModeScreenState extends State<AccountModeScreen> {
  late AccountMode _selectedMode;

  @override
  void initState() {
    super.initState();
    _selectedMode =
        context.read<AuthProvider>().userProfile?.activeMode ??
            AccountMode.customer;
  }

  Future<void> _continue() async {
    await context.read<AuthProvider>().selectAccountMode(_selectedMode);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    return Scaffold(
      backgroundColor: MehruColors.ivory,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const MehruHeader(
                eyebrow: 'M E H R U  /  W E L C O M E   T O   M E H R U',
                title: "Choose how you'll use Mehru",
                subtitle:
                    'Both Customer and Lender modes belong to your single Mehru account. You can switch or complete lender setup anytime.',
              ),
              const SizedBox(height: 24),
              if (auth.errorMessage != null) ...[
                MehruStatusBanner(
                  message: auth.errorMessage!,
                  type: MehruBannerType.error,
                  onDismiss: auth.clearMessages,
                ),
                const SizedBox(height: 16),
              ],
              _ModeOptionCard(
                mode: AccountMode.customer,
                icon: Icons.shopping_bag_outlined,
                selected: _selectedMode == AccountMode.customer,
                onTap: auth.isLoading
                    ? null
                    : () => setState(() => _selectedMode = AccountMode.customer),
              ),
              const SizedBox(height: 14),
              _ModeOptionCard(
                mode: AccountMode.lender,
                icon: Icons.storefront_outlined,
                badgeText: 'Setup in Module 2',
                selected: _selectedMode == AccountMode.lender,
                onTap: auth.isLoading
                    ? null
                    : () => setState(() => _selectedMode = AccountMode.lender),
              ),
              const SizedBox(height: 18),
              if (_selectedMode == AccountMode.lender)
                const MehruStatusBanner(
                  type: MehruBannerType.info,
                  message:
                      'Individual outfit owners and boutiques share the same lender architecture. Completing lender registration in Module 2 is required before publishing outfit listings.',
                ),
              const SizedBox(height: 28),
              MehruButton(
                label: 'Continue as ${_selectedMode.title.toLowerCase()}',
                isLoading: auth.isLoading,
                onPressed: _continue,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ModeOptionCard extends StatelessWidget {
  const _ModeOptionCard({
    required this.mode,
    required this.icon,
    required this.selected,
    required this.onTap,
    this.badgeText,
  });

  final AccountMode mode;
  final IconData icon;
  final bool selected;
  final VoidCallback? onTap;
  final String? badgeText;

  @override
  Widget build(BuildContext context) {
    return MehruCard(
      onTap: onTap,
      backgroundColor: selected ? MehruColors.blushLight : MehruColors.surface,
      borderColor: selected ? MehruColors.wine : MehruColors.beige,
      padding: const EdgeInsets.all(18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: selected ? MehruColors.wine : MehruColors.ivory,
              shape: BoxShape.circle,
              border: Border.all(
                color: selected ? MehruColors.wine : MehruColors.beige,
              ),
            ),
            child: Icon(
              icon,
              size: 22,
              color: selected ? Colors.white : MehruColors.wine,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      mode.title,
                      style: MehruTypography.titleMedium(
                        color: MehruColors.textPrimary,
                      ),
                    ),
                    if (badgeText != null) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: MehruColors.ivory,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: MehruColors.beige),
                        ),
                        child: Text(
                          badgeText!,
                          style: MehruTypography.bodySmall(
                            color: MehruColors.wine,
                          ).copyWith(fontSize: 10, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  mode.description,
                  style: MehruTypography.bodyMedium(),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(
            selected
                ? Icons.radio_button_checked_rounded
                : Icons.radio_button_off_rounded,
            color: selected ? MehruColors.wine : MehruColors.beigeDark,
          ),
        ],
      ),
    );
  }
}
