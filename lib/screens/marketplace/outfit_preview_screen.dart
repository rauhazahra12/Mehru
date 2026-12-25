import '../support/review_section.dart';
import '../support/help_centre_screen.dart';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../../widgets/outfit_photo.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/theme/mehru_colors.dart';
import '../../core/theme/mehru_typography.dart';
import '../../models/outfit.dart';
import '../../models/rental_booking.dart';
import '../../models/user_measurements.dart';
import '../../providers/favourites_provider.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/mehru_button.dart';
import '../rentals/rental_request_screen.dart';
import '../../providers/marketplace_provider.dart';
import '../../providers/profile_provider.dart';
import '../../core/utils/fit_comparison.dart';
import '../chats/chat_screens.dart';
import '../../models/lender_profile.dart';
import '../../services/catalogue_service.dart';
import '../../models/marketplace_filter.dart';
import '../../screens/profile/measurements_screen.dart';
import '../../services/share_service.dart';
import '../../core/constants/app_constants.dart';
import '../../widgets/mehru_avatar.dart';
import '../../widgets/rental_ui.dart';

class OutfitPreviewScreen extends StatefulWidget {
  const OutfitPreviewScreen({
    super.key,
    required this.outfitId,
    this.initialOutfit,
    this.lenderPreview = false,
    this.previewPhotos = const [],
  });
  final String outfitId;
  final Outfit? initialOutfit;
  final bool lenderPreview;
  final List<Object> previewPhotos;
  @override
  State<OutfitPreviewScreen> createState() => _OutfitPreviewScreenState();
}

class _OutfitPreviewScreenState extends State<OutfitPreviewScreen> {
  static final _pkr = NumberFormat('#,##0');
  Outfit? outfit;
  bool loading = true;
  bool loadError = false;
  int imageIndex = 0;
  @override
  void initState() {
    super.initState();
    outfit = widget.initialOutfit;
    if (widget.lenderPreview) {
      loading = false;
    } else {
      _load();
    }
  }

  Future<void> _load() async {
    try {
      final result = await context
          .read<MarketplaceProvider>()
          .fetchOutfitPreview(widget.outfitId);
      if (mounted) {
        setState(() {
          outfit = result;
          loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          loading = false;
          loadError = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final o = outfit;
    return Scaffold(
      backgroundColor: MehruColors.ivory,
      appBar: AppBar(
        backgroundColor: MehruColors.ivory,
        title: Text('Outfit Details', style: MehruTypography.titleMedium()),
        actions: [
          if (o != null && !widget.lenderPreview)
            IconButton(
              tooltip: 'Report listing',
              onPressed: () => openSafetyPage(context, SafetyCaseForm(kind: 'outfit', reference: o.id)),
              icon: const Icon(Icons.flag_outlined),
            ),
          if (o != null && !widget.lenderPreview)
            Consumer<FavouritesProvider>(
              builder: (_, f, _) => IconButton(
                onPressed: () => f.toggle(o.id),
                icon: Icon(
                  f.contains(o.id) ? Icons.favorite : Icons.favorite_border,
                  color: MehruColors.wine,
                ),
              ),
            ),
          if (o != null && !widget.lenderPreview)
            IconButton(
              onPressed: () async {
                try {
                  await ShareService.shareOutfit(o);
                } catch (_) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Sharing is unavailable right now.'),
                      ),
                    );
                  }
                }
              },
              icon: const Icon(Icons.share_outlined),
            ),
        ],
      ),
      body: loading
          ? const Center(
              child: CircularProgressIndicator(color: MehruColors.wine),
            )
          : loadError
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Could not load this outfit.'),
                  TextButton(
                    onPressed: () {
                      setState(() {
                        loading = true;
                        loadError = false;
                      });
                      _load();
                    },
                    child: const Text('Retry'),
                  ),
                ],
              ),
            )
          : o == null
          ? const Center(child: Text('This outfit is no longer available.'))
          : _content(o),
    );
  }

  Widget _content(Outfit o) {
    final canContact = !widget.lenderPreview &&
        context.watch<AuthProvider>().firebaseUser?.uid != o.lenderId;
    final List<Object> images = widget.lenderPreview
        ? widget.previewPhotos
        : <String>{
            if (o.primaryImageUrl?.isNotEmpty == true) o.primaryImageUrl!,
            ...o.imageUrls,
          }.toList();
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        SizedBox(
          height: (MediaQuery.sizeOf(context).height * .43).clamp(200.0, 380.0),
          child: Stack(
            fit: StackFit.expand,
            children: [
              PageView.builder(
                itemCount: images.isEmpty ? 1 : images.length,
                onPageChanged: (i) => setState(() => imageIndex = i),
                itemBuilder: (_, i) => GestureDetector(
                  onTap: images.isEmpty || images[i] is! String
                      ? null
                      : () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                _ZoomImage(url: images[i] as String),
                          ),
                        ),
                  child: images.isEmpty
                      ? const Center(
                          child: Icon(
                            Icons.checkroom,
                            size: 56,
                            color: MehruColors.rose,
                          ),
                        )
                      : images[i] is Uint8List
                      ? Image.memory(
                          images[i] as Uint8List,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) =>
                              const Icon(Icons.broken_image_outlined),
                        )
                      : OutfitPhoto(
                          images[i] as String,
                          fit: BoxFit.cover,
                          fallback: const Center(
                            child: Icon(
                              Icons.checkroom,
                              size: 56,
                              color: MehruColors.rose,
                            ),
                          ),
                        ),
                ),
              ),
              if (images.length > 1)
                Positioned(
                  bottom: 16,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: Text(
                      '${imageIndex + 1} / ${images.length}',
                      style: const TextStyle(
                        color: Colors.white,
                        backgroundColor: Colors.black54,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${o.category}  ·  ${o.city}',
                style: MehruTypography.eyebrow(),
              ),
              const SizedBox(height: 8),
              Text(o.title, style: MehruTypography.displayMedium()),
              const SizedBox(height: 14),
              Text(
                'PKR ${_pkr.format(o.rentalPricePkr)}',
                style: MehruTypography.headlineMedium(color: MehruColors.wine),
              ),
              if (canContact) ...[
                const SizedBox(height: 14),
                if (o.rentalEnabled || o.canOpenDemoCheckout)
                  MehruButton(
                    label: 'Rent this outfit',
                    onPressed: () => _startRental(o),
                  ),
                MehruButton(
                  label: 'Chat with owner',
                  variant: MehruButtonVariant.secondary,
                  onPressed: () => openLenderConversation(context, o.lenderId, outfitId: o.id),
                ),
              ],
              const Divider(height: 24),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (o.standardSize.isNotEmpty)
                    _pill('Size ${o.standardSize}'),
                  if (o.condition.isNotEmpty) _pill(o.condition),
                  if (o.fabric?.isNotEmpty == true) _pill(o.fabric!),
                ],
              ),
              if (o.description.isNotEmpty)
                _section('About this outfit', o.description),
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: const Text('Outfit details'),
                children: [
                  if (o.embellishment?.isNotEmpty == true)
                    ListTile(title: const Text('Embellishment'), subtitle: Text(o.embellishment!)),
                  if (o.pickupSummary?.isNotEmpty == true)
                    ListTile(title: const Text('Collection'), subtitle: Text(o.pickupSummary!)),
                  if (o.rentalEnabled && o.rentalDurationDays != null)
                    ListTile(title: const Text('Rental duration'), subtitle: Text('${o.rentalDurationDays} days')),
                  if (o.includedAccessories.isNotEmpty)
                    ListTile(title: const Text('Included accessories'), subtitle: Text(o.includedAccessories.join(', '))),
                  for (final entry in {
                    'Colours': o.colors,
                    'Occasions': o.occasions,
                    'Style': o.styleTags,
                  }.entries)
                    if (entry.value.isNotEmpty)
                      ListTile(title: Text(entry.key), subtitle: Text(entry.value.join(', '))),
                ],
              ),
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: const Text('Size & Fit'),
                children: [
                  if (o.fabricStretch?.isNotEmpty == true)
                    ListTile(
                      title: const Text('Fabric stretch'),
                      subtitle: Text(o.fabricStretch!),
                    ),
                  if (o.fitDescription?.isNotEmpty == true)
                    ListTile(
                      title: const Text('Fit'),
                      subtitle: Text(o.fitDescription!),
                    ),
                  if (o.alterationPolicy?.isNotEmpty == true)
                    ListTile(
                      title: const Text('Temporary alterations'),
                      subtitle: Text(o.alterationPolicy!),
                    ),
                  ...o.measurements.entries
                      .where((e) => e.value is num)
                      .map(
                        (e) => ListTile(
                          title: Text(_measurementLabels[e.key] ?? e.key),
                          trailing: Text(
                            '${NumberFormat('0.##').format(
                              MeasurementUnit.fromString(o.measurements['unit']?.toString()) == MeasurementUnit.inches
                                  ? e.value as num
                                  : (e.value as num) / UserMeasurements.cmPerInch,
                            )} in',
                          ),
                        ),
                      ),
                  if (!widget.lenderPreview) _fitCompare(o),
                ],
              ),
              if (!widget.lenderPreview) ...[
                _LenderCard(outfit: o),
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: const Text('Reviews'),
                  children: [ReputationSection(key: ValueKey(o.id), id: o.id, outfit: true)],
                ),
              ],
              _Policies(outfit: o),
              if (!widget.lenderPreview) _Related(outfit: o),
              const SizedBox(height: 30),
            ],
          ),
        ),
      ],
    );
  }

  static const _measurementLabels = {
    'shoulderWidth': 'Shoulder width',
    'bust': 'Chest / bust',
    'waist': 'Waist',
    'hips': 'Hips',
    'sleeveLength': 'Sleeve length',
    'outfitLength': 'Outfit length',
    'length': 'Length',
    'width': 'Width',
  };

  Future<void> _startRental(Outfit outfit) async {
    if (outfit.rentalEnabled) {
      await Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => RentalRequestScreen(outfit: outfit, continueToChat: true),
        ),
      );
      return;
    }
    if (!outfit.canOpenDemoCheckout) return;
    final today = RentalDate.today;
    final date = await showDatePicker(
      context: context,
      helpText: 'Choose your event date',
      firstDate: RentalDate.asDate(today),
      lastDate: RentalDate.asDate(today + RentalDate.horizon),
    );
    if (date == null || !mounted) return;
    await openLenderConversation(
      context,
      outfit.lenderId,
      outfitId: outfit.id,
      initialDraft: 'Is this outfit available for ${RentalDate.label(RentalDate.fromDate(date))}?',
    );
  }

  Widget _section(String title, String text) => Padding(
    padding: const EdgeInsets.only(top: 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: MehruTypography.titleMedium()),
        const SizedBox(height: 6),
        Text(text, style: MehruTypography.bodyMedium()),
      ],
    ),
  );
  Widget _pill(String text) => Chip(
    label: Text(text),
    backgroundColor: MehruColors.surface,
    side: const BorderSide(color: MehruColors.beige),
  );
  Widget _fitCompare(Outfit o) => Consumer<ProfileProvider>(
    builder: (context, profile, _) {
      final m = profile.measurements;
      if (m == null || !m.hasAnyMeasurement) {
        return TextButton.icon(
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute<void>(builder: (_) => const MeasurementsScreen()),
          ),
          icon: const Icon(Icons.straighten),
          label: const Text('Add your measurements'),
        );
      }
      final diffs = compareOutfitMeasurements(o, m).descriptions.entries
          .map((entry) => '${entry.key} · ${entry.value}').toList();
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          diffs.isEmpty
              ? 'Measurements are not available for comparison.'
              : '${diffs.join('\n')}\nCompare these measurements with care; this is not a fit guarantee.',
        ),
      );
    },
  );
}

class _LenderCard extends StatelessWidget {
  const _LenderCard({required this.outfit});
  final Outfit outfit;
  @override
  Widget build(
    BuildContext context,
  ) => FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
    future: FirebaseFirestore.instance
        .collection('lenders')
        .doc(outfit.lenderId)
        .get(),
    builder: (context, s) {
      if (s.hasError) return const SizedBox.shrink();
      if (!s.hasData || !s.data!.exists) return const SizedBox.shrink();
      final l = LenderProfile.fromFirestore(s.data!);
      return Card(
        color: MehruColors.surface,
        child: ListTile(
          leading: CircleAvatar(
            backgroundImage: l.logoUrl?.isNotEmpty == true
                ? NetworkImage(l.logoUrl!)
                : null,
            child: l.logoUrl?.isNotEmpty == true
                ? null
                : Text(l.storefrontName.isEmpty ? 'M' : l.storefrontName[0]),
          ),
          title: Text(l.storefrontName),
          subtitle: Text(
            '${l.lenderType.title} · ${l.city}${l.emailVerified ? ' · Email verified' : ''}',
          ),
          isThreeLine: true,
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => PaginatedPublicStorefrontScreen(lenderId: l.uid),
            ),
          ),
        ),
      );
    },
  );
}

class _Policies extends StatefulWidget {
  const _Policies({required this.outfit});
  final Outfit outfit;

  @override
  State<_Policies> createState() => _PoliciesState();
}

class _PoliciesState extends State<_Policies> {
  late final _storefront = FirebaseFirestore.instance
      .collection('lenders')
      .doc(widget.outfit.lenderId)
      .get();

  @override
  Widget build(
    BuildContext context,
  ) => FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
    future: _storefront,
    builder: (context, s) {
      if (!s.hasData || !s.data!.exists) return const SizedBox.shrink();
      final l = LenderProfile.fromFirestore(s.data!);
      final o = widget.outfit;
      String policy(String? override, String fallback) =>
          override?.trim().isNotEmpty == true ? override! : fallback;
      final entries = {
        'General terms': l.generalRentalTerms,
        'Cleaning buffer':
            '${o.cleaningBufferDays ?? l.cleaningPrepDays} day(s) after return',
        'Cleaning requirements': o.cleaningRequirements ?? '',
        'Alterations': policy(o.alterationPolicy, l.alterationPolicy),
        'Late return': l.lateReturnPolicy,
        if (o.dailyLateFeePkr != null)
          'Daily late charge': pkr(o.dailyLateFeePkr!),
        if (o.additionalDailyRatePkr != null)
          'Additional rental day': pkr(o.additionalDailyRatePkr!),
        'Damage': policy(o.damagePolicy, l.damagePolicy),
        'Missing accessories': policy(
          o.missingAccessoryPolicy,
          l.missingAccessoryPolicy,
        ),
      };
      return ExpansionTile(
        tilePadding: EdgeInsets.zero,
        title: const Text('Rental policies'),
        children: entries.entries
            .where((e) => e.value.trim().isNotEmpty)
            .map((e) => ListTile(title: Text(e.key), subtitle: Text(e.value)))
            .toList(),
      );
    },
  );
}

class _Related extends StatelessWidget {
  const _Related({required this.outfit});
  final Outfit outfit;
  @override
  Widget build(BuildContext context) => FutureBuilder<OutfitPageResult>(
    future: CatalogueService().fetchPublishedOutfitsPage(
      filter: MarketplaceFilter(category: outfit.category, city: outfit.city),
      pageSize: 24,
    ),
    builder: (context, s) {
      final list =
          (s.data?.outfits ?? []).where((o) => o.id != outfit.id).toList()
            ..sort((a, b) => _score(b).compareTo(_score(a)));
      final recommendations = list.where((o) => _score(o) > 0).take(4).toList();
      if (recommendations.isEmpty) return const SizedBox.shrink();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('You May Also Like', style: MehruTypography.titleMedium()),
          ...recommendations.map(
            (o) => ListTile(
              title: Text(o.title),
              subtitle: Text(
                'PKR ${NumberFormat('#,##0').format(o.rentalPricePkr)} · ${o.city}',
              ),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      OutfitPreviewScreen(outfitId: o.id, initialOutfit: o),
                ),
              ),
            ),
          ),
        ],
      );
    },
  );
  int _score(Outfit o) {
    var score = 0;
    if (o.category.toLowerCase() == outfit.category.toLowerCase()) score += 4;
    if (o.city.toLowerCase() == outfit.city.toLowerCase()) score += 2;
    score +=
        o.occasions
            .where(
              (x) => outfit.occasions.any(
                (y) => x.toLowerCase() == y.toLowerCase(),
              ),
            )
            .length *
        3;
    score +=
        o.colors
            .where(
              (x) =>
                  outfit.colors.any((y) => x.toLowerCase() == y.toLowerCase()),
            )
            .length *
        2;
    score +=
        o.styleTags
            .where(
              (x) => outfit.styleTags.any(
                (y) => x.toLowerCase() == y.toLowerCase(),
              ),
            )
            .length *
        2;
    if ((o.rentalPricePkr - outfit.rentalPricePkr).abs() <=
        outfit.rentalPricePkr * 0.25) {
      score += 2;
    }
    return score;
  }
}

class PublicStorefrontScreen extends PaginatedPublicStorefrontScreen {
  const PublicStorefrontScreen({super.key, required super.lenderId});
}

class _ZoomImage extends StatelessWidget {
  const _ZoomImage({this.url});
  final String? url;
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(
      backgroundColor: Colors.black,
      foregroundColor: Colors.white,
    ),
    body: Center(
      child: url == null
          ? const Icon(Icons.checkroom, color: Colors.white)
          : InteractiveViewer(
              child: OutfitPhoto(
                url!,
                fallback: const Icon(Icons.broken_image, color: Colors.white),
              ),
            ),
    ),
  );
}

class PaginatedPublicStorefrontScreen extends StatefulWidget {
  const PaginatedPublicStorefrontScreen({super.key, required this.lenderId});
  final String lenderId;
  @override
  State<PaginatedPublicStorefrontScreen> createState() =>
      _PaginatedPublicStorefrontScreenState();
}

class _PaginatedPublicStorefrontScreenState
    extends State<PaginatedPublicStorefrontScreen> {
  final _catalogue = CatalogueService();
  LenderProfile? _lender;
  final Map<String, Outfit> _outfits = {};
  DocumentSnapshot<Map<String, dynamic>>? _cursor;
  bool _loading = true, _loadingMore = false, _hasMore = true, _error = false;
  String _search = '', _category = '';

  @override
  void initState() {
    super.initState();
    _loadInitial();
  }

  Future<void> _loadInitial() async {
    if (_loadingMore) return;
    setState(() {
      _loading = true;
      _error = false;
      _cursor = null;
      _hasMore = true;
      _outfits.clear();
    });
    try {
      final doc = await FirebaseFirestore.instance
          .collection('lenders')
          .doc(widget.lenderId)
          .get();
      if (!doc.exists) throw StateError('Storefront unavailable');
      _lender = LenderProfile.fromFirestore(doc);
      await _loadPage();
    } catch (error) {
      debugPrint('Storefront load: $error');
      _error = true;
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadPage() async {
    final page = await _catalogue.fetchPublishedLenderPage(
      lenderId: widget.lenderId,
      startAfter: _cursor,
    );
    for (final outfit in page.outfits) {
      _outfits[outfit.id] = outfit;
    }
    _cursor = page.lastDocument;
    _hasMore = page.hasMore;
  }

  Future<void> _more() async {
    if (_loadingMore || !_hasMore) return;
    setState(() {
      _loadingMore = true;
      _error = false;
    });
    try {
      do {
        await _loadPage();
      } while (mounted &&
          _hasMore &&
          (_search.isNotEmpty || _category.isNotEmpty));
    } catch (error) {
      debugPrint('Storefront pagination: $error');
      _error = true;
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lender = _lender;
    final outfits = _outfits.values.where(
      (o) =>
          (_category.isEmpty || o.category == _category) &&
          '${o.title} ${o.category}'.toLowerCase().contains(_search),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Storefront')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : lender == null
          ? Center(child: LoadFailure('Storefront unavailable.', _loadInitial))
          : RefreshIndicator(
              onRefresh: _loadInitial,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(20),
                children: [
                  Row(
                    children: [
                      MehruAvatar(
                        name: lender.storefrontName,
                        imageUrl: lender.logoUrl,
                        radius: 32,
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Text(
                          lender.storefrontName,
                          style: MehruTypography.headlineMedium(),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text('${lender.lenderType.title} · ${lender.city}'),
                  ReputationSection(key: ValueKey(lender.uid), id: lender.uid),
                  if (lender.createdAt case final DateTime started)
                    Text(DateTime.now().difference(started).inDays < 30
                        ? 'New to Mehru'
                        : 'Lender since ${DateFormat.yMMM().format(started)}'),
                  if (context.watch<AuthProvider>().firebaseUser?.uid != lender.uid
                      && context.watch<AuthProvider>().firebaseUser?.emailVerified == true) ...[
                    BlockAccountTile(id: lender.uid, name: lender.storefrontName),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.flag_outlined),
                      title: const Text('Report account'),
                      onTap: () => openSafetyPage(context, SafetyCaseForm(kind: 'account', reference: lender.uid)),
                    ),
                  ],
                  if (context.watch<AuthProvider>().firebaseUser?.uid != lender.uid)
                    TextButton.icon(
                      onPressed: () => openLenderConversation(context, lender.uid),
                      icon: const Icon(Icons.chat_bubble_outline),
                      label: const Text('Message storefront'),
                    ),
                  if (lender.emailVerified &&
                      lender.lenderTermsAcceptedAt != null)
                    const Text('Email verified at registration'),
                  if (lender.description.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(lender.description),
                    ),
                  TextField(
                    decoration: const InputDecoration(
                      labelText: 'Search storefront',
                      prefixIcon: Icon(Icons.search),
                    ),
                    onChanged: (value) {
                      setState(() => _search = value.trim().toLowerCase());
                      if (_hasMore && _search.isNotEmpty) _more();
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _category,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Category'),
                    items: ['', ...AppConstants.browseCategories]
                        .map(
                          (v) => DropdownMenuItem(
                            value: v,
                            child: Text(v.isEmpty ? 'All categories' : v),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      setState(() => _category = value ?? '');
                      if (_hasMore && _category.isNotEmpty) _more();
                    },
                  ),
                  if (outfits.isEmpty && !_error && !_loadingMore)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Text('No matching published outfits.'),
                    ),
                  for (final outfit in outfits)
                    ListTile(
                      leading: OutfitThumbnail(outfit.primaryImageUrl),
                      title: Text(outfit.title),
                      subtitle: Text(
                        '${pkr(outfit.rentalPricePkr)} · ${outfit.standardSize}',
                      ),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => OutfitPreviewScreen(
                            outfitId: outfit.id,
                            initialOutfit: outfit,
                          ),
                        ),
                      ),
                    ),
                  if (_loadingMore)
                    const Center(child: CircularProgressIndicator())
                  else if (_error)
                    LoadFailure('Could not load outfits.', _more)
                  else if (_hasMore)
                    TextButton(
                      onPressed: _more,
                      child: const Text('Load more outfits'),
                    ),
                ],
              ),
            ),
    );
  }
}
