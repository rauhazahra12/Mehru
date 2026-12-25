import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/mehru_colors.dart';
import '../../core/theme/mehru_typography.dart';
import '../../widgets/mehru_arch_frame.dart';
import '../../widgets/mehru_button.dart';

/// Welcome screen with Sign In and Create Account options.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({
    super.key,
    required this.onSignIn,
    required this.onCreateAccount,
  });

  final VoidCallback onSignIn;
  final VoidCallback onCreateAccount;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MehruColors.ivory,
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 20,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'M E H R U',
                      style: MehruTypography.eyebrow(color: MehruColors.wine),
                    ),
                    const Spacer(flex: 2),
                    Center(
                      child: MehruArchFrame(
                        width: 170,
                        height: 210,
                        borderColor: MehruColors.rose,
                        backgroundColor: MehruColors.blushLight,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              AppConstants.appUrduName,
                              style: MehruTypography.urduBrand(
                                fontSize: 34,
                                color: MehruColors.wine,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'ATELIER',
                              style: MehruTypography.eyebrow(
                                color: MehruColors.rose,
                              ).copyWith(fontSize: 10),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 32),
                    Text(
                      AppConstants.appTagline,
                      textAlign: TextAlign.center,
                      style: MehruTypography.displayLarge(),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Rent curated Pakistani bridal, formal and festive wear — or share pieces from your own wardrobe.',
                      textAlign: TextAlign.center,
                      style: MehruTypography.bodyLarge(),
                    ),
                    const Spacer(flex: 3),
                    MehruButton(
                      label: 'Create Account',
                      onPressed: onCreateAccount,
                    ),
                    const SizedBox(height: 12),
                    MehruButton(
                      label: 'Sign In',
                      variant: MehruButtonVariant.secondary,
                      onPressed: onSignIn,
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
