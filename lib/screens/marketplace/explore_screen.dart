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
import '../../widgets/mehru_button.dart';
import '../../widgets/mehru_card.dart';
import '../../widgets/mehru_status_banner.dart';
import '../../widgets/outfit_card.dart';
import '../../widgets/outfit_skeleton_card.dart';
import 'filter_bottom_sheet.dart';
import 'outfit_preview_screen.dart';

/// Complete marketplace browsing, search, filter, sort, and paginated discovery.
class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key});

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  final ScrollController _scrollCtrl = ScrollController();
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final marketplace = context.read<MarketplaceProvider>();
    if (_searchCtrl.text != marketplace.filter.searchQuery) {
      _searchCtrl.text = marketplace.filter.searchQuery;
    }

    if (!_initialized) {
      _initialized = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final auth = context.read<AuthProvider>();
        final profileProv = context.read<ProfileProvider>();
        marketplace.updatePersonalizationContext(
          stylePreferences: profileProv.stylePreferences,
          customerCity: auth.userProfile?.city,
          standardSize: profileProv.measurements?.standardSize,
        );
        final uid = auth.firebaseUser?.uid;
        if (uid != null) {
          marketplace.loadRecentSearches(uid);
        }
        marketplace.loadExplore(
          firebaseReady: auth.firebaseReady,
          newFilter: marketplace.filter,
        );
      });
    }
  }

  void _onScroll() {
    if (_scrollCtrl.position.pixels >=
        _scrollCtrl.position.maxScrollExtent - 240) {
      final auth = context.read<AuthProvider>();
      context
          .read<MarketplaceProvider>()
          .loadMoreExplore(firebaseReady: auth.firebaseReady);
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _searchFocus.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _applyNewFilter(MarketplaceFilter next) async {
    FocusScope.of(context).unfocus();
    final auth = context.read<AuthProvider>();
    final profileProv = context.read<ProfileProvider>();
    final marketplace = context.read<MarketplaceProvider>();

    marketplace.updatePersonalizationContext(
      stylePreferences: profileProv.stylePreferences,
      customerCity: auth.userProfile?.city,
      standardSize: profileProv.measurements?.standardSize,
    );

    await marketplace.loadExplore(
      firebaseReady: auth.firebaseReady,
      newFilter: next,
      uid: auth.firebaseUser?.uid,
    );
  }

  Future<void> _openFilterSheet() async {
    final marketplace = context.read<MarketplaceProvider>();
    final updated = await FilterBottomSheet.show(context, marketplace.filter);
    if (updated != null && mounted) {
      await _applyNewFilter(updated);
    }
  }

  void _openPreview(Outfit outfit) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => OutfitPreviewScreen(
          outfitId: outfit.id,
          initialOutfit: outfit,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final marketplace = context.watch<MarketplaceProvider>();
    final filter = marketplace.filter;
    final outfits = marketplace.exploreOutfits;
    final uid = auth.firebaseUser?.uid;

    return Scaffold(
      backgroundColor: MehruColors.ivory,
      body: SafeArea(
        child: GestureDetector(
          onTap: () => FocusScope.of(context).unfocus(),
          child: RefreshIndicator(
            color: MehruColors.wine,
            onRefresh: () => marketplace.loadExplore(
              firebaseReady: auth.firebaseReady,
              newFilter: filter,
            ),
            child: CustomScrollView(
              controller: _scrollCtrl,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(24, 18, 24, 12),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      Text(
                        'D I S C O V E R  /  T H E   M A R K E T P L A C E',
                        style: MehruTypography.eyebrow(),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Explore',
                        style: MehruTypography.displayMedium(),
                      ),
                      const SizedBox(height: 14),

                      // Search input
                      TextField(
                        controller: _searchCtrl,
                        focusNode: _searchFocus,
                        textInputAction: TextInputAction.search,
                        onSubmitted: (val) => _applyNewFilter(
                          filter.copyWith(searchQuery: val.trim()),
                        ),
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          hintText: 'Search title, occasion, style, fabric...',
                          prefixIcon: const Icon(
                            Icons.search_rounded,
                            color: MehruColors.wine,
                          ),
                          suffixIcon: _searchCtrl.text.isNotEmpty
                              ? IconButton(
                                  tooltip: 'Clear search',
                                  icon: const Icon(Icons.close_rounded),
                                  onPressed: () {
                                    _searchCtrl.clear();
                                    _applyNewFilter(
                                      filter.copyWith(searchQuery: ''),
                                    );
                                  },
                                )
                              : null,
                        ),
                      ),

                      // Recent searches & suggestions when query is empty
                      if (filter.searchQuery.isEmpty &&
                          (marketplace.recentSearches.isNotEmpty ||
                              _searchFocus.hasFocus)) ...[
                        const SizedBox(height: 14),
                        if (marketplace.recentSearches.isNotEmpty) ...[
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'RECENT SEARCHES',
                                style: MehruTypography.fieldLabel(),
                              ),
                              if (uid != null)
                                GestureDetector(
                                  onTap: () =>
                                      marketplace.clearRecentSearches(uid),
                                  child: Text(
                                    'Clear',
                                    style: MehruTypography.bodySmall(
                                      color: MehruColors.wine,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: marketplace.recentSearches.map((term) {
                              return ActionChip(
                                label: Text(term),
                                backgroundColor: MehruColors.surface,
                                side: const BorderSide(color: MehruColors.beige),
                                onPressed: () {
                                  _searchCtrl.text = term;
                                  _applyNewFilter(
                                    filter.copyWith(searchQuery: term),
                                  );
                                },
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 12),
                        ],
                        Text(
                          'POPULAR SEARCHES',
                          style: MehruTypography.fieldLabel(),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: AppConstants.popularSearchSuggestions
                              .map((suggestion) {
                            return ActionChip(
                              label: Text(suggestion),
                              backgroundColor: MehruColors.blushLight,
                              side: BorderSide(
                                color: MehruColors.rose.withValues(alpha: 0.35),
                              ),
                              labelStyle: MehruTypography.bodySmall(
                                color: MehruColors.wine,
                              ),
                              onPressed: () {
                                _searchCtrl.text = suggestion;
                                _applyNewFilter(
                                  filter.copyWith(searchQuery: suggestion),
                                );
                              },
                            );
                          }).toList(),
                        ),
                      ],
                    ]),
                  ),
                ),

                // Horizontally scrollable category chips
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 42,
                    child: ListView(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      scrollDirection: Axis.horizontal,
                      children: [
                        _CategoryChip(
                          label: 'All',
                          selected: filter.category == null,
                          onTap: () => _applyNewFilter(
                            filter.copyWith(clearCategory: true),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ...AppConstants.browseCategories.map(
                          (cat) => Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: _CategoryChip(
                              label: cat,
                              selected: filter.category == cat,
                              onTap: () => _applyNewFilter(
                                filter.category == cat
                                    ? filter.copyWith(clearCategory: true)
                                    : filter.copyWith(category: cat),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Filter, Sort & Result Count Bar
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(24, 14, 24, 12),
                  sliver: SliverToBoxAdapter(
                    child: Row(
                      children: [
                        OutlinedButton.icon(
                          onPressed: _openFilterSheet,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: filter.hasActiveFilters
                                ? MehruColors.ivory
                                : MehruColors.wine,
                            backgroundColor: filter.hasActiveFilters
                                ? MehruColors.wine
                                : MehruColors.surface,
                            side: BorderSide(
                              color: filter.hasActiveFilters
                                  ? MehruColors.wine
                                  : MehruColors.beigeDark,
                            ),
                            shape: const StadiumBorder(),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                          ),
                          icon: const Icon(Icons.tune_rounded, size: 17),
                          label: Text(
                            filter.hasActiveFilters
                                ? 'Filters (${filter.activeFilterCount})'
                                : 'Filters',
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          onPressed: _openFilterSheet,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: MehruColors.textPrimary,
                            backgroundColor: MehruColors.surface,
                            side: const BorderSide(color: MehruColors.beige),
                            shape: const StadiumBorder(),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                          ),
                          icon: const Icon(Icons.sort_rounded, size: 17),
                          label: Text(filter.sort.label),
                        ),
                        const Spacer(),
                        if (!marketplace.isExploreLoading)
                          Text(
                            '${outfits.length} ${outfits.length == 1 ? 'outfit' : 'outfits'}',
                            style: MehruTypography.bodySmall(),
                          ),
                      ],
                    ),
                  ),
                ),

                // Content Grid / States
                if (marketplace.exploreError != null)
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
                    sliver: SliverToBoxAdapter(
                      child: Column(
                        children: [
                          MehruStatusBanner(
                            message: marketplace.exploreError!,
                            type: MehruBannerType.error,
                          ),
                          const SizedBox(height: 12),
                          MehruButton(
                            label: 'Retry',
                            variant: MehruButtonVariant.secondary,
                            onPressed: () => marketplace.loadExplore(
                              firebaseReady: auth.firebaseReady,
                              newFilter: filter,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                else if (marketplace.isExploreLoading)
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(24, 4, 24, 32),
                    sliver: SliverGrid(
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        mainAxisSpacing: 14,
                        crossAxisSpacing: 14,
                        childAspectRatio: 0.56,
                      ),
                      delegate: SliverChildBuilderDelegate(
                        (_, _) => const OutfitSkeletonCard(),
                        childCount: 4,
                      ),
                    ),
                  )
                else if (outfits.isEmpty)
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(24, 24, 24, 40),
                    sliver: SliverToBoxAdapter(
                      child: MehruCard(
                        backgroundColor: MehruColors.surfaceWarm,
                        child: Column(
                          children: [
                            const Icon(
                              Icons.search_off_rounded,
                              size: 34,
                              color: MehruColors.rose,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              filter.hasSearchOrFilters
                                  ? 'No matching outfits found'
                                  : 'Marketplace is currently empty',
                              textAlign: TextAlign.center,
                              style: MehruTypography.headlineMedium(),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              filter.hasSearchOrFilters
                                  ? 'Try clearing some filters or searching a broader term.'
                                  : 'Published listings from lenders and boutiques will appear here once added.',
                              textAlign: TextAlign.center,
                              style: MehruTypography.bodyMedium(),
                            ),
                            if (filter.hasSearchOrFilters) ...[
                              const SizedBox(height: 16),
                              MehruButton(
                                label: 'Reset search & filters',
                                variant: MehruButtonVariant.secondary,
                                onPressed: () {
                                  _searchCtrl.clear();
                                  _applyNewFilter(const MarketplaceFilter());
                                },
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  )
                else ...[
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(24, 4, 24, 16),
                    sliver: SliverGrid(
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        mainAxisSpacing: 14,
                        crossAxisSpacing: 14,
                        childAspectRatio: 0.56,
                      ),
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          final outfit = outfits[index];
                          return OutfitCard(
                            outfit: outfit,
                            onTap: () => _openPreview(outfit),
                          );
                        },
                        childCount: outfits.length,
                      ),
                    ),
                  ),
                  if (marketplace.hasMoreExplore)
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(24, 4, 24, 32),
                      sliver: SliverToBoxAdapter(
                        child: marketplace.isLoadingMore
                            ? const Center(
                                child: Padding(
                                  padding: EdgeInsets.all(12),
                                  child: CircularProgressIndicator(
                                    color: MehruColors.wine,
                                    strokeWidth: 2,
                                  ),
                                ),
                              )
                            : MehruButton(
                                label: 'Load more outfits',
                                variant: MehruButtonVariant.secondary,
                                onPressed: () => marketplace.loadMoreExplore(
                                  firebaseReady: auth.firebaseReady,
                                ),
                              ),
                      ),
                    )
                  else
                    const SliverToBoxAdapter(child: SizedBox(height: 24)),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      selectedColor: MehruColors.wine,
      backgroundColor: MehruColors.surface,
      side: BorderSide(
        color: selected ? MehruColors.wine : MehruColors.beige,
      ),
      labelStyle: MehruTypography.bodyMedium(
        color: selected ? Colors.white : MehruColors.textPrimary,
      ).copyWith(fontWeight: selected ? FontWeight.w600 : FontWeight.w400),
      onSelected: (_) => onTap(),
    );
  }
}
