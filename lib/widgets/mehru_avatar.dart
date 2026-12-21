import 'package:flutter/material.dart';
import '../core/theme/mehru_colors.dart';
import '../core/theme/mehru_typography.dart';

/// Displays a network profile image when available, falling back cleanly
/// to an editorial initials-based avatar without requiring paid Firebase Storage.
class MehruAvatar extends StatelessWidget {
  const MehruAvatar({
    super.key,
    required this.name,
    this.imageUrl,
    this.radius = 32,
    this.backgroundColor = MehruColors.wine,
    this.foregroundColor = MehruColors.ivory,
  });

  final String name;
  final String? imageUrl;
  final double radius;
  final Color backgroundColor;
  final Color foregroundColor;

  String get _initials {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'M';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final trimmedUrl = imageUrl?.trim();
    final hasUrl = trimmedUrl != null &&
        (trimmedUrl.startsWith('https://') || trimmedUrl.startsWith('http://'));

    return Container(
      width: radius * 2,
      height: radius * 2,
      decoration: BoxDecoration(
        color: backgroundColor,
        shape: BoxShape.circle,
        border: Border.all(color: MehruColors.blush, width: 1.5),
      ),
      clipBehavior: Clip.antiAlias,
      child: hasUrl
          ? Image.network(
              trimmedUrl,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => _InitialsContent(
                initials: _initials,
                radius: radius,
                color: foregroundColor,
              ),
            )
          : _InitialsContent(
              initials: _initials,
              radius: radius,
              color: foregroundColor,
            ),
    );
  }
}

class _InitialsContent extends StatelessWidget {
  const _InitialsContent({
    required this.initials,
    required this.radius,
    required this.color,
  });

  final String initials;
  final double radius;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        initials,
        style: MehruTypography.headlineMedium(color: color).copyWith(
          fontSize: radius * 0.68,
        ),
      ),
    );
  }
}
