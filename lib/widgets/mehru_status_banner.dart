import 'package:flutter/material.dart';
import '../core/theme/mehru_colors.dart';
import '../core/theme/mehru_typography.dart';

enum MehruBannerType { error, success, info, warning }

/// Inline feedback banner for errors, confirmations, and trust notices.
class MehruStatusBanner extends StatelessWidget {
  const MehruStatusBanner({
    super.key,
    required this.message,
    this.type = MehruBannerType.info,
    this.onDismiss,
  });

  final String message;
  final MehruBannerType type;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, icon) = switch (type) {
      MehruBannerType.error => (
          MehruColors.errorBg,
          MehruColors.error,
          Icons.error_outline_rounded,
        ),
      MehruBannerType.success => (
          MehruColors.successBg,
          MehruColors.success,
          Icons.check_circle_outline_rounded,
        ),
      MehruBannerType.warning => (
          MehruColors.warningBg,
          MehruColors.warning,
          Icons.info_outline_rounded,
        ),
      MehruBannerType.info => (
          MehruColors.blushLight,
          MehruColors.wine,
          Icons.info_outline_rounded,
        ),
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: fg.withValues(alpha: 0.22)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: fg),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: MehruTypography.bodyMedium(color: fg),
            ),
          ),
          if (onDismiss != null)
            GestureDetector(
              onTap: onDismiss,
              child: Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Icon(Icons.close_rounded, size: 18, color: fg),
              ),
            ),
        ],
      ),
    );
  }
}
