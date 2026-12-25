import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/theme/mehru_colors.dart';
import '../core/theme/mehru_typography.dart';
import '../models/outfit.dart';

import 'package:provider/provider.dart';

import '../providers/favourites_provider.dart';
import 'outfit_photo.dart';

/// Premium reusable portrait outfit card for Home carousels and Explore grid.
class OutfitCard extends StatelessWidget {
  const OutfitCard({
    super.key,
    required this.outfit,
    required this.onTap,
    this.width,
  });

  final Outfit outfit;
  final VoidCallback onTap;
  final double? width;

  static final NumberFormat _pkrFormat = NumberFormat('#,##0');

  @override
  Widget build(BuildContext context) {
    final imageUrl = outfit.primaryImageUrl;
    final lenderLabel = (outfit.lenderName?.trim().isNotEmpty ?? false)
        ? '${outfit.lenderName!.trim()} · ${outfit.city}'
        : outfit.city;

    return SizedBox(
      width: width,
      child: Material(
        color: MehruColors.surface,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: MehruColors.beige, width: 1),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Flexible(
                  child: AspectRatio(
                    aspectRatio: 3 / 4,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (imageUrl != null)
                          OutfitPhoto(
                            imageUrl,
                            fit: BoxFit.cover,
                            fallback: const _ImageFallback(),
                            loading: const ColoredBox(
                              color: MehruColors.surfaceWarm,
                              child: Center(
                                child: SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 1.6,
                                    color: MehruColors.rose,
                                  ),
                                ),
                              ),
                            ),
                          )
                        else
                          const _ImageFallback(),
                        if (outfit.condition.isNotEmpty)
                          Positioned(
                            top: 8,
                            left: 8,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: MehruColors.ivory.withValues(
                                  alpha: 0.92,
                                ),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: MehruColors.beige,
                                  width: 0.8,
                                ),
                              ),
                              child: Text(
                                outfit.condition,
                                style:
                                    MehruTypography.bodySmall(
                                      color: MehruColors.wine,
                                    ).copyWith(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                    ),
                              ),
                            ),
                          ),
                        if (outfit.standardSize.isNotEmpty)
                          Positioned(
                            bottom: 8,
                            right: 8,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: MehruColors.textPrimary.withValues(
                                  alpha: 0.78,
                                ),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                outfit.standardSize,
                                style:
                                    MehruTypography.bodySmall(
                                      color: MehruColors.ivory,
                                    ).copyWith(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                    ),
                              ),
                            ),
                          ),
                        Positioned(
                          top: 4,
                          right: 4,
                          child: Consumer<FavouritesProvider>(
                            builder: (context, favourites, _) => IconButton(
                              visualDensity: VisualDensity.compact,
                              onPressed: () => favourites.toggle(outfit.id),
                              icon: Icon(
                                favourites.contains(outfit.id)
                                    ? Icons.favorite
                                    : Icons.favorite_border,
                                color: MehruColors.wine,
                              ),
                              style: IconButton.styleFrom(
                                backgroundColor: MehruColors.ivory.withValues(
                                  alpha: .9,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        outfit.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: MehruTypography.titleMedium().copyWith(
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        lenderLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: MehruTypography.bodySmall(),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'PKR ${_pkrFormat.format(outfit.rentalPricePkr)}',
                        style: MehruTypography.titleMedium(
                          color: MehruColors.wine,
                        ).copyWith(fontSize: 14),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ImageFallback extends StatelessWidget {
  const _ImageFallback();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: MehruColors.blushLight,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.checkroom_outlined,
              size: 32,
              color: MehruColors.rose.withValues(alpha: 0.8),
            ),
            const SizedBox(height: 6),
            Text(
              'MEHRU',
              style: MehruTypography.eyebrow(color: MehruColors.rose)
                  .copyWith(fontSize: 9),
            ),
          ],
        ),
      ),
    );
  }
}
