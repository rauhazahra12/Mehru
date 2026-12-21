import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/mehru_colors.dart';
import '../../core/theme/mehru_typography.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/mehru_button.dart';
import '../../widgets/mehru_card.dart';
import '../../widgets/mehru_header.dart';
import '../../widgets/mehru_status_banner.dart';

/// Email verification gate using Firebase Authentication as the authoritative source.
class EmailVerificationScreen extends StatelessWidget {
  const EmailVerificationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final email = auth.firebaseUser?.email ?? 'your email address';

    return Scaffold(
      backgroundColor: MehruColors.ivory,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const MehruHeader(
                eyebrow: 'M E H R U  /  V E R I F I C A T I O N',
                title: 'Verify your email.',
                subtitle:
                    'Email verification confirms access to your inbox and unlocks Mehru trust features.',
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
              if (auth.infoMessage != null) ...[
                MehruStatusBanner(
                  message: auth.infoMessage!,
                  type: MehruBannerType.info,
                  onDismiss: auth.clearMessages,
                ),
                const SizedBox(height: 16),
              ],
              MehruCard(
                backgroundColor: MehruColors.surfaceWarm,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: const BoxDecoration(
                            color: MehruColors.blushLight,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.mark_email_unread_outlined,
                            color: MehruColors.wine,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'VERIFICATION LINK SENT TO',
                                style: MehruTypography.fieldLabel(),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                email,
                                style: MehruTypography.titleMedium(),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const Divider(),
                    const SizedBox(height: 14),
                    Text(
                      '1. Open the verification email from Mehru in your inbox (check spam if needed).\n'
                      '2. Tap the verification link in the email.\n'
                      '3. Return here and tap Check verification status.',
                      style: MehruTypography.bodyMedium(),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),
              MehruButton(
                label: 'Check verification status',
                isLoading: auth.isLoading,
                onPressed: () => auth.checkVerificationStatus(),
              ),
              const SizedBox(height: 12),
              MehruButton(
                label: auth.resendCooldownSeconds > 0
                    ? 'Resend email in ${auth.resendCooldownSeconds}s'
                    : 'Resend verification email',
                variant: MehruButtonVariant.secondary,
                onPressed: auth.canResendVerification
                    ? () => auth.resendVerificationEmail()
                    : null,
              ),
              const SizedBox(height: 16),
              Center(
                child: TextButton(
                  onPressed: auth.isLoading ? null : () => auth.signOut(),
                  child: Text(
                    'Use a different account',
                    style: MehruTypography.bodyMedium(color: MehruColors.wine),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
