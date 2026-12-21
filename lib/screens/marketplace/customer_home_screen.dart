import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/mehru_colors.dart';
import '../../core/theme/mehru_typography.dart';
import '../../models/marketplace_filter.dart';
import '../../models/outfit.dart';
import '../../providers/auth_provider.dart';
import '../../providers/marketplace_provider.dart';
import '../../providers/profile_provider.dart';
import '../../widgets/mehru_avatar.dart';
import '../../widgets/mehru_button.dart';
import '../../widgets/mehru_card.dart';
import '../../widgets/mehru_status_banner.dart';
import '../../widgets/outfit_card.dart';
import '../../widgets/outfit_skeleton_card.dart';
import 'outfit_preview_screen.dart';
import '../notifications/notification_screen.dart';

/// Customer Home Screen featuring editorial Pakistani occasionwear discovery,
/// occasion/category browsing, and Firestore-backed carousels.
class CustomerHomeScreen extends StatefulWidget {
  const CustomerHomeScreen({
    super.key,
    required this.onOpenExplore,
    required this.onOpenProfile,
  });

  final ValueChanged<MarketplaceFilter> onOpenExplore;
  final VoidCallback onOpenProfile;

  @override
  State<CustomerHomeScreen> createState() => _CustomerHomeScreenState();
}

class _CustomerHomeScreenState extends State<CustomerHomeScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _loadIfNeeded(force: true),
    );
  }

  Future<void> _loadIfNeeded({bool force = false}) async {
    if (!mounted) return;
    final marketplace = context.read<MarketplaceProvider>();
    if (!force && marketplace.homeLoadedOnce) return;

    final auth = context.read<AuthProvider>();
    final profileProv = context.read<ProfileProvider>();
    await marketplace.loadHome(
      firebaseReady: auth.firebaseReady,
      stylePreferences: profileProv.stylePreferences,
      customerCity: auth.userProfile?.city,
      standardSize: profileProv.measurements?.standardSize,
    );
  }

  void _openPreview(Outfit outfit) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            OutfitPreviewScreen(outfitId: outfit.id, initialOutfit: outfit),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final marketplace = context.watch<MarketplaceProvider>();
    final userProfile = auth.userProfile;

    final fullName = userProfile?.fullName.trim().isNotEmpty == true
        ? userProfile!.fullName.trim()
        : (auth.firebaseUser?.displayName?.trim().isNotEmpty == true
              ? auth.firebaseUser!.displayName!.trim()
              : 'Member');
    final firstName = fullName.split(RegExp(r'\s+')).first;
    final city = userProfile?.city;

    final hasAnyOutfits =
        marketplace.recentlyAdded.isNotEmpty ||
        marketplace.recommended.isNotEmpty ||
        marketplace.nearby.isNotEmpty;

    return Scaffold(
      backgroundColor: MehruColors.ivory,
      body: SafeArea(
        child: RefreshIndicator(
          color: MehruColors.wine,
          onRefresh: () => _loadIfNeeded(force: true),
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(24, 18, 24, 0),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    // Header: Greeting + Avatar
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                city != null && city.isNotEmpty
                                    ? 'M E H R U  ·  ${city.toUpperCase()}'
                                    : 'M E H R U  /  A T E L I E R',
                                style: MehruTypography.eyebrow(),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Hello, $firstName',
                                style: MehruTypography.displayMedium(),
                              ),
                            ],
                          ),
                        ),
                        const NotificationBell(),
                        GestureDetector(
                          onTap: widget.onOpenProfile,
                          child: MehruAvatar(
                            name: fullName,
                            imageUrl: userProfile?.profilePhotoUrl,
                            radius: 23,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),

                    // Search Bar -> Explore
                    InkWell(
                      onTap: () =>
                          widget.onOpenExplore(const MarketplaceFilter()),
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        decoration: BoxDecoration(
                          color: MehruColors.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: MehruColors.beige),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.search_rounded,
                              size: 20,
                              color: MehruColors.wine,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Search lehenga, walima, organza...',
                                style: MehruTypography.bodyMedium(
                                  color: MehruColors.textMuted,
                                ),
                              ),
                            ),
                            const Icon(
                              Icons.tune_rounded,
                              size: 18,
                              color: MehruColors.textSecondary,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Editorial Banner
                    Container(
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        color: MehruColors.wine,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: MehruColors.wineDark),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'V O L . 0 1  /  O C C A S I O N   E D I T',
                            style: MehruTypography.eyebrow(
                              color: MehruColors.blush,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Statement looks worth repeating',
                            style: MehruTypography.displayMedium(
                              color: MehruColors.ivory,
                            ).copyWith(fontSize: 30),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Curated Pakistani occasionwear from independent boutiques and personal wardrobes.',
                            style: MehruTypography.bodyMedium(
                              color: MehruColors.blush.withValues(alpha: 0.9),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: MehruButton(
                              label: 'Explore the edit',
                              variant: MehruButtonVariant.secondary,
                              fullWidth: false,
                              onPressed: () => widget.onOpenExplore(
                                const MarketplaceFilter(),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Browse by Occasion
                    _SectionHeader(
                      eyebrow: 'C U R A T E D   M O M E N T S',
                      title: 'Browse by occasion',
                    ),
                    const SizedBox(height: 12),
                  ]),
                ),
              ),

              SliverToBoxAdapter(
                child: SizedBox(
                  height: 42,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    scrollDirection: Axis.horizontal,
                    itemCount: AppConstants.browseOccasions.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final occasion = AppConstants.browseOccasions[index];
                      return ActionChip(
                        label: Text(occasion),
                        backgroundColor: MehruColors.surface,
                        side: const BorderSide(color: MehruColors.beige),
                        labelStyle: MehruTypography.bodyMedium(
                          color: MehruColors.textPrimary,
                        ),
                        onPressed: () => widget.onOpenExplore(
                          MarketplaceFilter(occasion: occasion),
                        ),
                      );
                    },
                  ),
                ),
              ),

              SliverPadding(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
                sliver: SliverToBoxAdapter(
                  child: _SectionHeader(
                    eyebrow: 'S I L H O U E T T E S',
                    title: 'Browse by category',
                  ),
                ),
              ),

              SliverToBoxAdapter(
                child: SizedBox(
                  height: 84,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    scrollDirection: Axis.horizontal,
                    itemCount: AppConstants.browseCategories.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 10),
                    itemBuilder: (context, index) {
                      final category = AppConstants.browseCategories[index];
                      return MehruCard(
                        onTap: () => widget.onOpenExplore(
                          MarketplaceFilter(category: category),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        borderRadius: 14,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.checkroom_outlined,
                              size: 20,
                              color: MehruColors.wine,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              category,
                              style: MehruTypography.bodyMedium(
                                color: MehruColors.textPrimary,
                              ).copyWith(fontWeight: FontWeight.w500),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),

              // Dynamic Firestore Sections
              if (marketplace.homeError != null)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      children: [
                        MehruStatusBanner(
                          message: marketplace.homeError!,
                          type: MehruBannerType.error,
                        ),
                        const SizedBox(height: 12),
                        MehruButton(
                          label: 'Retry',
                          variant: MehruButtonVariant.secondary,
                          onPressed: () => _loadIfNeeded(force: true),
                        ),
                      ],
                    ),
                  ),
                )
              else if (marketplace.isHomeLoading)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _SectionHeader(
                          eyebrow: 'F O R   Y O U',
                          title: 'Recommended looks',
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          height: 278,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: 3,
                            separatorBuilder: (_, _) =>
                                const SizedBox(width: 12),
                            itemBuilder: (_, _) =>
                                const OutfitSkeletonCard(width: 164),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else if (!hasAnyOutfits)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(24, 28, 24, 36),
                  sliver: SliverToBoxAdapter(
                    child: MehruCard(
                      backgroundColor: MehruColors.surfaceWarm,
                      child: Column(
                        children: [
                          const Icon(
                            Icons.auto_awesome_outlined,
                            size: 30,
                            color: MehruColors.wine,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'The atelier is preparing its first edit',
                            textAlign: TextAlign.center,
                            style: MehruTypography.headlineMedium(),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Published occasionwear from registered boutiques and outfit owners will appear here as listings go live.',
                            textAlign: TextAlign.center,
                            style: MehruTypography.bodyMedium(),
                          ),
                          const SizedBox(height: 16),
                          MehruButton(
                            label: 'Open Explore',
                            variant: MehruButtonVariant.secondary,
                            onPressed: () =>
                                widget.onOpenExplore(const MarketplaceFilter()),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              else ...[
                if (marketplace.recommended.isNotEmpty)
                  ..._buildOutfitCarouselSliver(
                    eyebrow: 'S E L E C T E D   F O R   Y O U',
                    title: 'Recommended for you',
                    outfits: marketplace.recommended,
                    onViewAll: () => widget.onOpenExplore(
                      const MarketplaceFilter(
                        sort: MarketplaceSort.recommended,
                      ),
                    ),
                  ),
                if (marketplace.recentlyAdded.isNotEmpty)
                  ..._buildOutfitCarouselSliver(
                    eyebrow: 'N E W   A R R I V A L S',
                    title: 'Recently added',
                    outfits: marketplace.recentlyAdded,
                    onViewAll: () => widget.onOpenExplore(
                      const MarketplaceFilter(
                        sort: MarketplaceSort.recentlyAdded,
                      ),
                    ),
                  ),
                if (marketplace.nearby.isNotEmpty && city != null)
                  ..._buildOutfitCarouselSliver(
                    eyebrow: 'L O C A L   C O L L E C T I O N',
                    title: 'Nearby in $city',
                    outfits: marketplace.nearby,
                    onViewAll: () =>
                        widget.onOpenExplore(MarketplaceFilter(city: city)),
                  ),
                const SliverToBoxAdapter(child: SizedBox(height: 32)),
              ],
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildOutfitCarouselSliver({
    required String eyebrow,
    required String title,
    required List<Outfit> outfits,
    required VoidCallback onViewAll,
  }) {
    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(24, 26, 24, 12),
        sliver: SliverToBoxAdapter(
          child: _SectionHeader(
            eyebrow: eyebrow,
            title: title,
            onViewAll: onViewAll,
          ),
        ),
      ),
      SliverToBoxAdapter(
        child: SizedBox(
          height: 292,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            scrollDirection: Axis.horizontal,
            itemCount: outfits.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final outfit = outfits[index];
              return OutfitCard(
                width: 164,
                outfit: outfit,
                onTap: () => _openPreview(outfit),
              );
            },
          ),
        ),
      ),
    ];
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.eyebrow,
    required this.title,
    this.onViewAll,
  });

  final String eyebrow;
  final String title;
  final VoidCallback? onViewAll;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(eyebrow, style: MehruTypography.eyebrow()),
              const SizedBox(height: 4),
              Text(title, style: MehruTypography.headlineMedium()),
            ],
          ),
        ),
        if (onViewAll != null)
          TextButton(
            onPressed: onViewAll,
            child: Text(
              'View all',
              style: MehruTypography.bodyMedium(color: MehruColors.wine)
                  .copyWith(fontWeight: FontWeight.w600),
            ),
          ),
      ],
    );
  }
}
