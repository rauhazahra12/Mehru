import 'package:flutter/material.dart';
import '../../core/theme/mehru_colors.dart';
import '../../core/theme/mehru_typography.dart';
import '../../widgets/mehru_arch_frame.dart';
import '../../widgets/mehru_card.dart';

/// Clean temporary destination for future modules (3–11) without
/// generating fake marketplace listings, bookings, or analytics data.
class ModulePlaceholderScreen extends StatelessWidget {
  const ModulePlaceholderScreen({
    super.key,
    required this.eyebrow,
    required this.title,
    required this.description,
    required this.icon,
    this.showBackButton = false,
    this.headerAction,
  });

  final String eyebrow;
  final String title;
  final String description;
  final IconData icon;
  final bool showBackButton;
  final Widget? headerAction;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MehruColors.ivory,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  if (showBackButton)
                    IconButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      padding: EdgeInsets.zero,
                      constraints:
                          const BoxConstraints(minWidth: 40, minHeight: 40),
                      alignment: Alignment.centerLeft,
                      icon: const Icon(
                        Icons.arrow_back_ios_new_rounded,
                        size: 18,
                        color: MehruColors.textPrimary,
                      ),
                    )
                  else
                    Text(
                      eyebrow.toUpperCase(),
                      style: MehruTypography.eyebrow(color: MehruColors.wine),
                    ),
                  ?headerAction,
                ],
              ),
              if (showBackButton) ...[
                const SizedBox(height: 8),
                Text(
                  eyebrow.toUpperCase(),
                  style: MehruTypography.eyebrow(),
                ),
              ],
              const SizedBox(height: 10),
              Text(title, style: MehruTypography.displayMedium()),
              const Spacer(),
              Center(
                child: MehruCard(
                  backgroundColor: MehruColors.surfaceWarm,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      MehruArchFrame(
                        width: 112,
                        height: 136,
                        borderColor: MehruColors.rose,
                        backgroundColor: MehruColors.blushLight,
                        child: Icon(icon, size: 36, color: MehruColors.wine),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        title,
                        textAlign: TextAlign.center,
                        style: MehruTypography.headlineMedium(),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        description,
                        textAlign: TextAlign.center,
                        style: MehruTypography.bodyMedium(),
                      ),
                    ],
                  ),
                ),
              ),
              const Spacer(),
            ],
          ),
        ),
      ),
    );
  }
}
