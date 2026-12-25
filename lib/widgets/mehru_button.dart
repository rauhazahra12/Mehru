import 'package:flutter/material.dart';

import '../core/theme/mehru_colors.dart';
import '../core/theme/mehru_typography.dart';

enum MehruButtonVariant { primary, secondary, ghost }

/// Pill-shaped editorial button matching Mehru's Wine & Ivory design language.
class MehruButton extends StatelessWidget {
  const MehruButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
    this.variant = MehruButtonVariant.primary,
    this.icon,
    this.fullWidth = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final MehruButtonVariant variant;
  final IconData? icon;
  final bool fullWidth;

  @override
  Widget build(BuildContext context) {
    final effectiveOnPressed = isLoading ? null : onPressed;

    final Widget content = isLoading
        ? SizedBox(
            height: 20,
            width: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(
                variant == MehruButtonVariant.primary
                    ? Colors.white
                    : MehruColors.wine,
              ),
            ),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: MehruTypography.button(
                    color: variant == MehruButtonVariant.primary
                        ? Colors.white
                        : MehruColors.wine,
                  ),
                ),
              ),
              if (icon != null) ...[
                const SizedBox(width: 8),
                Icon(
                  icon,
                  size: 18,
                  color: variant == MehruButtonVariant.primary
                      ? Colors.white
                      : MehruColors.wine,
                ),
              ],
            ],
          );

    final ButtonStyle style;
    switch (variant) {
      case MehruButtonVariant.primary:
        style = ElevatedButton.styleFrom(
          backgroundColor: MehruColors.wine,
          disabledBackgroundColor: MehruColors.wine.withValues(alpha: 0.45),
          foregroundColor: Colors.white,
          elevation: 0,
          minimumSize: Size(fullWidth ? double.infinity : 0, 52),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: const StadiumBorder(),
        );
        return ElevatedButton(
          onPressed: effectiveOnPressed,
          style: style,
          child: content,
        );
      case MehruButtonVariant.secondary:
        style = OutlinedButton.styleFrom(
          foregroundColor: MehruColors.wine,
          backgroundColor: MehruColors.surface,
          elevation: 0,
          minimumSize: Size(fullWidth ? double.infinity : 0, 52),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          side: const BorderSide(color: MehruColors.beigeDark, width: 1.2),
          shape: const StadiumBorder(),
        );
        return OutlinedButton(
          onPressed: effectiveOnPressed,
          style: style,
          child: content,
        );
      case MehruButtonVariant.ghost:
        style = TextButton.styleFrom(
          foregroundColor: MehruColors.wine,
          minimumSize: Size(fullWidth ? double.infinity : 0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          shape: const StadiumBorder(),
        );
        return TextButton(
          onPressed: effectiveOnPressed,
          style: style,
          child: content,
        );
    }
  }
}
