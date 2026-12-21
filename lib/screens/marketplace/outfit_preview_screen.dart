import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/theme/mehru_colors.dart';
import '../../core/theme/mehru_typography.dart';
import '../../models/outfit.dart';
import '../../providers/favourites_provider.dart';
import '../../providers/marketplace_provider.dart';
import '../../providers/profile_provider.dart';
import '../../models/user_measurements.dart';
import '../../models/lender_profile.dart';
import '../../services/catalogue_service.dart';
import '../../models/marketplace_filter.dart';
import '../../screens/profile/measurements_screen.dart';
import '../../services/share_service.dart';

class OutfitPreviewScreen extends StatefulWidget {
  const OutfitPreviewScreen({super.key, required this.outfitId, this.initialOutfit});
  final String outfitId;
  final Outfit? initialOutfit;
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
  void initState() { super.initState(); outfit = widget.initialOutfit; _load(); }
  Future<void> _load() async {
    try { final result = await context.read<MarketplaceProvider>().fetchOutfitPreview(widget.outfitId); if (mounted) setState(() { outfit = result; loading = false; }); }
    catch (_) { if (mounted) setState(() { loading = false; loadError = true; }); }
  }
  @override
  Widget build(BuildContext context) {
    final o = outfit;
    return Scaffold(backgroundColor: MehruColors.ivory, appBar: AppBar(backgroundColor: MehruColors.ivory, title: Text('Outfit Details', style: MehruTypography.titleMedium()), actions: [
      if (o != null) Consumer<FavouritesProvider>(builder: (_, f, _) => IconButton(onPressed: () => f.toggle(o.id), icon: Icon(f.contains(o.id) ? Icons.favorite : Icons.favorite_border, color: MehruColors.wine))),
      if (o != null) IconButton(onPressed: () async { try { await ShareService.shareOutfit(o); } catch (_) { if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Sharing is unavailable right now.'))); } }, icon: const Icon(Icons.share_outlined)),
    ]), body: loading ? const Center(child: CircularProgressIndicator(color: MehruColors.wine)) : loadError ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [const Text('Could not load this outfit.'), TextButton(onPressed: () { setState(() { loading = true; loadError = false; }); _load(); }, child: const Text('Retry'))])) : o == null ? const Center(child: Text('This outfit is no longer available.')) : _content(o));
  }
  Widget _content(Outfit o) {
    final images = <String>{if (o.primaryImageUrl?.isNotEmpty == true) o.primaryImageUrl!, ...o.imageUrls}.toList();
    return ListView(padding: EdgeInsets.zero, children: [
      SizedBox(height: 440, child: Stack(fit: StackFit.expand, children: [PageView.builder(itemCount: images.isEmpty ? 1 : images.length, onPageChanged: (i) => setState(() => imageIndex = i), itemBuilder: (_, i) => GestureDetector(onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => _ZoomImage(url: images.isEmpty ? null : images[i]))), child: images.isEmpty ? const Center(child: Icon(Icons.checkroom, size: 56, color: MehruColors.rose)) : Image.network(images[i], fit: BoxFit.cover, errorBuilder: (_, _, _) => const Center(child: Icon(Icons.checkroom, size: 56, color: MehruColors.rose))))), if (images.length > 1) Positioned(bottom: 16, left: 0, right: 0, child: Center(child: Text('${imageIndex + 1} / ${images.length}', style: const TextStyle(color: Colors.white, backgroundColor: Colors.black54))))])),
      Padding(padding: const EdgeInsets.all(22), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${o.category}  ·  ${o.city}', style: MehruTypography.eyebrow()), const SizedBox(height: 8), Text(o.title, style: MehruTypography.displayMedium()), const SizedBox(height: 14), Text('PKR ${_pkr.format(o.rentalPricePkr)}', style: MehruTypography.headlineMedium(color: MehruColors.wine)), if (o.securityDepositPkr > 0) Text('Refundable security deposit · PKR ${_pkr.format(o.securityDepositPkr)}', style: MehruTypography.bodySmall()), const Divider(height: 30), Wrap(spacing: 8, runSpacing: 8, children: [if (o.standardSize.isNotEmpty) _pill('Size ${o.standardSize}'), if (o.condition.isNotEmpty) _pill(o.condition), if (o.fabric?.isNotEmpty == true) _pill(o.fabric!), ...o.colors.map(_pill), ...o.occasions.map(_pill), ...o.styleTags.map(_pill)]), if (o.description.isNotEmpty) _section('About this outfit', o.description), if (o.embellishment?.isNotEmpty == true) _section('Embellishment', o.embellishment!), if (o.pickupSummary?.isNotEmpty == true) _section('Collection', o.pickupSummary!), if (o.rentalDurationDays != null) _section('Rental duration', '${o.rentalDurationDays} days'), if (o.includedAccessories.isNotEmpty) _section('Included accessories', o.includedAccessories.join(', ')), ExpansionTile(title: const Text('Size & Fit'), children: [if (o.fabricStretch?.isNotEmpty == true) ListTile(title: const Text('Fabric stretch'), subtitle: Text(o.fabricStretch!)), if (o.fitDescription?.isNotEmpty == true) ListTile(title: const Text('Fit'), subtitle: Text(o.fitDescription!)), if (o.alterationPolicy?.isNotEmpty == true) ListTile(title: const Text('Temporary alterations'), subtitle: Text(o.alterationPolicy!)), ...o.measurements.entries.where((e) => e.value is num).map((e) => ListTile(title: Text(e.key), trailing: Text('${e.value} ${o.measurements['unit'] ?? 'cm'}'))), _fitCompare(o)]), _LenderCard(outfit: o), _Policies(outfit: o), _Related(outfit: o), const SizedBox(height: 30)])),
    ]);
  }
  Widget _section(String title, String text) => Padding(padding: const EdgeInsets.only(top: 20), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: MehruTypography.titleMedium()), const SizedBox(height: 6), Text(text, style: MehruTypography.bodyMedium())]));
  Widget _pill(String text) => Chip(label: Text(text), backgroundColor: MehruColors.surface, side: const BorderSide(color: MehruColors.beige));
  Widget _fitCompare(Outfit o) => Consumer<ProfileProvider>(builder: (context, profile, _) { final m = profile.measurements; if (m == null || !m.hasAnyMeasurement) return TextButton.icon(onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const MeasurementsScreen())), icon: const Icon(Icons.straighten), label: const Text('Add your measurements')); final own = m.convertedTo(MeasurementUnit.fromString(o.measurements['unit']?.toString() ?? 'cm')); final values = <String, double?>{'bust': own.bust, 'waist': own.waist, 'hips': own.hips, 'shoulderWidth': own.shoulderWidth, 'sleeveLength': own.sleeveLength, 'outfitLength': own.outfitLength}; final diffs = values.entries.where((e) => e.value != null && o.measurements[e.key] is num).map((e) => '${e.key}: ${((o.measurements[e.key] as num).toDouble() - e.value!).abs().toStringAsFixed(1)} ${own.unit.shortLabel} difference').toList(); return Padding(padding: const EdgeInsets.all(16), child: Text(diffs.isEmpty ? 'Measurements are not available for comparison.' : '${diffs.join('\n')}\nCompare these measurements with care; this is not a fit guarantee.')); });
}

class _LenderCard extends StatelessWidget { const _LenderCard({required this.outfit}); final Outfit outfit;
 @override Widget build(BuildContext context) => FutureBuilder<DocumentSnapshot<Map<String,dynamic>>>(future: FirebaseFirestore.instance.collection('lenders').doc(outfit.lenderId).get(), builder: (context,s) { if (s.hasError) return const SizedBox.shrink(); if (!s.hasData || !s.data!.exists) return const SizedBox.shrink(); final l=LenderProfile.fromFirestore(s.data!); return Card(color: MehruColors.surface, child: ListTile(leading: CircleAvatar(backgroundImage: l.logoUrl?.isNotEmpty==true?NetworkImage(l.logoUrl!):null, child:l.logoUrl?.isNotEmpty==true?null:Text(l.storefrontName.isEmpty?'M':l.storefrontName[0])), title:Text(l.storefrontName), subtitle:Text('${l.lenderType.title} · ${l.city}${l.emailVerified?' · Email verified':''}'), isThreeLine:true, trailing: const Icon(Icons.chevron_right), onTap:()=>Navigator.push(context,MaterialPageRoute<void>(builder:(_)=>PaginatedPublicStorefrontScreen(lenderId:l.uid))))); }); }
class _Policies extends StatelessWidget { const _Policies({required this.outfit}); final Outfit outfit; @override Widget build(BuildContext context)=>FutureBuilder<DocumentSnapshot<Map<String,dynamic>>>(future:FirebaseFirestore.instance.collection('lenders').doc(outfit.lenderId).get(),builder:(context,s){if(!s.hasData||!s.data!.exists)return const SizedBox.shrink(); final l=LenderProfile.fromFirestore(s.data!); final entries={'General terms':l.generalRentalTerms,'Cleaning':l.cleaningPrepDays>0?'${l.cleaningPrepDays} day(s) preparation': '', 'Alterations':l.alterationPolicy,'Late return':l.lateReturnPolicy,'Damage':l.damagePolicy,'Missing accessories':l.missingAccessoryPolicy}; return Column(crossAxisAlignment:CrossAxisAlignment.start,children:entries.entries.where((e)=>e.value.trim().isNotEmpty).map((e)=>ListTile(title:Text(e.key),subtitle:Text(e.value))).toList());}); }
class _Related extends StatelessWidget {const _Related({required this.outfit}); final Outfit outfit; @override Widget build(BuildContext context)=>FutureBuilder<OutfitPageResult>(future:CatalogueService().fetchPublishedOutfitsPage(filter:MarketplaceFilter(category:outfit.category,city:outfit.city),pageSize:24),builder:(context,s){final list=(s.data?.outfits??[]).where((o)=>o.id!=outfit.id).toList()..sort((a,b)=>_score(b).compareTo(_score(a)));final recommendations=list.where((o)=>_score(o)>0).take(4).toList();if(recommendations.isEmpty)return const SizedBox.shrink();return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('You May Also Like',style:MehruTypography.titleMedium()),...recommendations.map((o)=>ListTile(title:Text(o.title),subtitle:Text('PKR ${NumberFormat('#,##0').format(o.rentalPricePkr)} · ${o.city}'),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>OutfitPreviewScreen(outfitId:o.id,initialOutfit:o))))) ]);});
 int _score(Outfit o) { var score=0; if(o.category.toLowerCase()==outfit.category.toLowerCase())score+=4; if(o.city.toLowerCase()==outfit.city.toLowerCase())score+=2; score+=o.occasions.where((x)=>outfit.occasions.any((y)=>x.toLowerCase()==y.toLowerCase())).length*3; score+=o.colors.where((x)=>outfit.colors.any((y)=>x.toLowerCase()==y.toLowerCase())).length*2; score+=o.styleTags.where((x)=>outfit.styleTags.any((y)=>x.toLowerCase()==y.toLowerCase())).length*2; if((o.rentalPricePkr-outfit.rentalPricePkr).abs()<=outfit.rentalPricePkr*0.25)score+=2; return score; }
}
class PublicStorefrontScreen extends StatelessWidget { const PublicStorefrontScreen({super.key,required this.lenderId}); final String lenderId;
  @override Widget build(BuildContext context)=>Scaffold(backgroundColor:MehruColors.ivory,appBar:AppBar(title:const Text('Storefront')),body:FutureBuilder<DocumentSnapshot<Map<String,dynamic>>>(future:FirebaseFirestore.instance.collection('lenders').doc(lenderId).get(),builder:(context,s){if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());if(s.hasError||!s.hasData||!s.data!.exists)return const Center(child:Text('This storefront is unavailable.'));final l=LenderProfile.fromFirestore(s.data!);return FutureBuilder<OutfitPageResult>(future:CatalogueService().fetchPublishedOutfitsPage(filter:MarketplaceFilter(city:l.city),pageSize:24),builder:(context,o){if(o.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());if(o.hasError)return Center(child:TextButton(onPressed:()=>Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder:(_)=>PublicStorefrontScreen(lenderId:lenderId))),child:const Text('Retry')));final listings=(o.data?.outfits??[]).where((x)=>x.lenderId==lenderId).toList();return ListView(padding:const EdgeInsets.all(20),children:[Text(l.storefrontName,style:MehruTypography.displayMedium()),Text('${l.lenderType.title} · ${l.city}'),if(l.description.isNotEmpty)Padding(padding:const EdgeInsets.symmetric(vertical:12),child:Text(l.description)),if(listings.isEmpty)const Padding(padding:EdgeInsets.all(32),child:Text('No published outfits are available right now.')),...listings.map((x)=>ListTile(title:Text(x.title),subtitle:Text('PKR ${NumberFormat('#,##0').format(x.rentalPricePkr)} · ${x.standardSize}'),onTap:()=>Navigator.push(context,MaterialPageRoute<void>(builder:(_)=>OutfitPreviewScreen(outfitId:x.id,initialOutfit:x))))) ]);});})); }

class _ZoomImage extends StatelessWidget {
  const _ZoomImage({this.url});
  final String? url;
  @override
  Widget build(BuildContext context) => Scaffold(backgroundColor: Colors.black, appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white), body: Center(child: url == null ? const Icon(Icons.checkroom, color: Colors.white) : InteractiveViewer(child: Image.network(url!, errorBuilder: (_, _, _) => const Icon(Icons.broken_image, color: Colors.white)))));
}

class PaginatedPublicStorefrontScreen extends StatefulWidget {
  const PaginatedPublicStorefrontScreen({super.key, required this.lenderId});
  final String lenderId;
  @override
  State<PaginatedPublicStorefrontScreen> createState() => _PaginatedPublicStorefrontScreenState();
}

class _PaginatedPublicStorefrontScreenState extends State<PaginatedPublicStorefrontScreen> {
  final _catalogue = CatalogueService();
  LenderProfile? _lender;
  final List<Outfit> _outfits = [];
  DocumentSnapshot<Map<String, dynamic>>? _cursor;
  bool _loading = true, _loadingMore = false, _hasMore = true;
  String? _error;
  @override
  void initState() { super.initState(); _loadInitial(); }
  Future<void> _loadInitial() async {
    setState(() { _loading = true; _error = null; });
    try {
      final doc = await FirebaseFirestore.instance.collection('lenders').doc(widget.lenderId).get();
      if (!doc.exists) throw StateError('Storefront unavailable');
      _lender = LenderProfile.fromFirestore(doc);
      await _loadPage();
    } catch (e) { if (mounted) setState(() => _error = e.toString()); }
    if (mounted) setState(() => _loading = false);
  }
  Future<void> _loadPage() async {
    final page = await _catalogue.fetchPublishedLenderPage(lenderId: widget.lenderId, startAfter: _cursor);
    final known = _outfits.map((o) => o.id).toSet();
    _outfits.addAll(page.outfits.where((o) => !known.contains(o.id)));
    _cursor = page.lastDocument;
    _hasMore = page.hasMore;
  }
  Future<void> _more() async {
    if (_loadingMore || !_hasMore) return;
    setState(() { _loadingMore = true; _error = null; });
    try { await _loadPage(); } catch (e) { _error = e.toString(); }
    if (mounted) setState(() => _loadingMore = false);
  }
  @override
  Widget build(BuildContext context) => Scaffold(backgroundColor: MehruColors.ivory, appBar: AppBar(title: const Text('Storefront')), body: _loading ? const Center(child: CircularProgressIndicator()) : _lender == null ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [const Text('Storefront unavailable.'), TextButton(onPressed: _loadInitial, child: const Text('Retry'))])) : RefreshIndicator(onRefresh: _loadInitial, child: ListView(padding: const EdgeInsets.all(20), children: [Text(_lender!.storefrontName, style: MehruTypography.displayMedium()), Text('${_lender!.lenderType.title} · ${_lender!.city}'), if (_lender!.description.isNotEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text(_lender!.description)), if (_outfits.isEmpty && _error == null) const Padding(padding: EdgeInsets.all(32), child: Text('No published outfits are available right now.')), ..._outfits.map((o) => ListTile(title: Text(o.title), subtitle: Text('PKR ${NumberFormat('#,##0').format(o.rentalPricePkr)} · ${o.standardSize}'), onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => OutfitPreviewScreen(outfitId: o.id, initialOutfit: o))))), if (_error != null) Padding(padding: const EdgeInsets.all(8), child: TextButton(onPressed: _more, child: const Text('Could not load more. Retry'))), if (_hasMore) Center(child: TextButton(onPressed: _more, child: Text(_loadingMore ? 'Loading…' : 'Load more outfits')))])));
}
