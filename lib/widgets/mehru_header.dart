import 'package:flutter/material.dart';
import '../core/theme/mehru_colors.dart';
import '../core/theme/mehru_typography.dart';

/// Editorial screen header with tracked eyebrow, Playfair title, and subtitle.
class MehruHeader extends StatelessWidget {
  const MehruHeader({
    super.key,
    required this.eyebrow,
    required this.title,
    this.subtitle,
    this.showBackButton = false,
    this.onBack,
  });

  final String eyebrow;
  final String title;
  final String? subtitle;
  final bool showBackButton;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showBackButton) ...[
          IconButton(
            onPressed: onBack ?? () => Navigator.of(context).maybePop(),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
            alignment: Alignment.centerLeft,
            icon: const Icon(
              Icons.arrow_back_ios_new_rounded,
              size: 18,
              color: MehruColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
        ],
        Text(
          eyebrow.toUpperCase(),
          style: MehruTypography.eyebrow(),
        ),
        const SizedBox(height: 10),
        Text(
          title,
          style: MehruTypography.displayMedium(),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 8),
          Text(
            subtitle!,
            style: MehruTypography.bodyLarge(),
          ),
        ],
      ],
    );
  }
}
