import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/theme/mehru_colors.dart';
import '../../core/theme/mehru_typography.dart';
import '../../models/outfit.dart';
import '../../providers/marketplace_provider.dart';
import '../../widgets/mehru_card.dart';
import '../../widgets/mehru_status_banner.dart';

/// Minimal functional outfit preview opened from Home or Explore cards
/// using the actual Firestore listing ID. Full details, favourites, and
/// booking availability arrive in Modules 4 & 6.
class OutfitPreviewScreen extends StatefulWidget {
  const OutfitPreviewScreen({
    super.key,
    required this.outfitId,
    this.initialOutfit,
  });

  final String outfitId;
  final Outfit? initialOutfit;

  @override
  State<OutfitPreviewScreen> createState() => _OutfitPreviewScreenState();
}

class _OutfitPreviewScreenState extends State<OutfitPreviewScreen> {
  static final NumberFormat _pkr = NumberFormat('#,##0');

  Outfit? _outfit;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _outfit = widget.initialOutfit;
    if (_outfit == null) {
      _loadFromFirestore();
    }
  }

  Future<void> _loadFromFirestore() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final fetched = await context
          .read<MarketplaceProvider>()
          .fetchOutfitPreview(widget.outfitId);
      if (mounted) {
        setState(() {
          _outfit = fetched;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final outfit = _outfit;

    return Scaffold(
      backgroundColor: MehruColors.ivory,
      appBar: AppBar(
        backgroundColor: MehruColors.ivory,
        title: Text(
          'Outfit Preview',
          style: MehruTypography.titleMedium(),
        ),
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: MehruColors.wine),
            )
          : _error != null
              ? Padding(
                  padding: const EdgeInsets.all(24),
                  child: MehruStatusBanner(
                    message: _error!,
                    type: MehruBannerType.error,
                  ),
                )
              : outfit == null
                  ? Padding(
                      padding: const EdgeInsets.all(24),
                      child: Center(
                        child: Text(
                          'This outfit listing is currently unavailable.',
                          style: MehruTypography.bodyLarge(),
                        ),
                      ),
                    )
                  : SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(18),
                            child: AspectRatio(
                              aspectRatio: 3 / 4,
                              child: outfit.primaryImageUrl != null
                                  ? Image.network(
                                      outfit.primaryImageUrl!,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, _, _) =>
                                          _PreviewImagePlaceholder(),
                                    )
                                  : _PreviewImagePlaceholder(),
                            ),
                          ),
                          const SizedBox(height: 18),
                          Text(
                            '${outfit.category.toUpperCase()}  ·  ${outfit.city.toUpperCase()}',
                            style: MehruTypography.eyebrow(),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            outfit.title,
                            style: MehruTypography.displayMedium(),
                          ),
                          if (outfit.lenderName?.trim().isNotEmpty ?? false) ...[
                            const SizedBox(height: 4),
                            Text(
                              'Listed by ${outfit.lenderName}',
                              style: MehruTypography.bodyMedium(),
                            ),
                          ],
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Text(
                                'PKR ${_pkr.format(outfit.rentalPricePkr)}',
                                style: MehruTypography.headlineMedium(
                                  color: MehruColors.wine,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '/ rental',
                                style: MehruTypography.bodyMedium(),
                              ),
                            ],
                          ),
                          if (outfit.securityDepositPkr > 0) ...[
                            const SizedBox(height: 4),
                            Text(
                              'Refundable deposit: PKR ${_pkr.format(outfit.securityDepositPkr)}',
                              style: MehruTypography.bodySmall(),
                            ),
                          ],
                          const SizedBox(height: 16),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              if (outfit.standardSize.isNotEmpty)
                                _SpecPill('Size ${outfit.standardSize}'),
                              if (outfit.condition.isNotEmpty)
                                _SpecPill(outfit.condition),
                              if (outfit.fabric != null)
                                _SpecPill(outfit.fabric!),
                              ...outfit.occasions.map(_SpecPill.new),
                            ],
                          ),
                          if (outfit.description.isNotEmpty) ...[
                            const SizedBox(height: 18),
                            MehruCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'D E S C R I P T I O N',
                                    style: MehruTypography.fieldLabel(),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    outfit.description,
                                    style: MehruTypography.bodyMedium(
                                      color: MehruColors.textPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: 18),
                          const MehruStatusBanner(
                            type: MehruBannerType.info,
                            message:
                                'Full outfit measurements, favourites, and live date availability will be enabled in Modules 4 & 6.',
                          ),
                        ],
                      ),
                    ),
    );
  }
}

class _SpecPill extends StatelessWidget {
  const _SpecPill(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: MehruColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: MehruColors.beige),
      ),
      child: Text(
        text,
        style: MehruTypography.bodySmall(color: MehruColors.textPrimary),
      ),
    );
  }
}

class _PreviewImagePlaceholder extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      color: MehruColors.blushLight,
      child: const Center(
        child: Icon(
          Icons.checkroom_outlined,
          size: 48,
          color: MehruColors.rose,
        ),
      ),
    );
  }
}
