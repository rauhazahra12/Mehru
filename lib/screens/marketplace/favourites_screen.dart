import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/mehru_colors.dart';
import '../../providers/favourites_provider.dart';
import '../../widgets/outfit_card.dart';
import 'outfit_preview_screen.dart';
import 'explore_screen.dart';

class FavouritesScreen extends StatefulWidget {
  const FavouritesScreen({super.key, this.onExplore});
  final VoidCallback? onExplore;
  @override
  State<FavouritesScreen> createState() => _FavouritesScreenState();
}
class _FavouritesScreenState extends State<FavouritesScreen> {
  bool _priceAscending = false;
  @override
  void initState() { super.initState(); WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) context.read<FavouritesProvider>().load(); }); }
  @override
  Widget build(BuildContext context) => Consumer<FavouritesProvider>(builder: (context, f, _) {
    final items = [...f.outfits]..sort((a,b) => _priceAscending ? a.rentalPricePkr.compareTo(b.rentalPricePkr) : (b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0)).compareTo(a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0)));
    return Scaffold(backgroundColor: MehruColors.ivory, body: RefreshIndicator(onRefresh: f.load, child: CustomScrollView(slivers: [
      SliverAppBar(pinned: true, backgroundColor: MehruColors.ivory, title: Text('Saved Outfits · ${f.ids.length}')),
      if(items.isNotEmpty) SliverToBoxAdapter(child: Align(alignment:Alignment.centerRight,child:TextButton.icon(onPressed:()=>setState(()=>_priceAscending=!_priceAscending),icon:const Icon(Icons.sort),label:Text(_priceAscending?'Price: low to high':'Recently added')))),
      if (f.loading && items.isEmpty) const SliverFillRemaining(child: Center(child: CircularProgressIndicator(color: MehruColors.wine)))
      else if (f.error != null && items.isEmpty) SliverFillRemaining(child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [const Text('Could not load saved outfits'), TextButton(onPressed: f.load, child: const Text('Retry'))])))
      else if (items.isEmpty) SliverFillRemaining(child: Center(child: Padding(padding: const EdgeInsets.all(28), child: Column(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.favorite_border, size: 42, color: MehruColors.rose), const SizedBox(height: 12), const Text('Your saved outfits will appear here.'), const SizedBox(height: 14), FilledButton(onPressed: widget.onExplore ?? () { Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const ExploreScreen())); }, child: const Text('Explore Outfits'))]))))
      else SliverPadding(padding: const EdgeInsets.all(12), sliver: SliverGrid(delegate: SliverChildBuilderDelegate((context, i) { final o = items[i]; return Stack(children: [OutfitCard(outfit: o, onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => OutfitPreviewScreen(outfitId: o.id, initialOutfit: o)))), Positioned(right: 4, top: 4, child: IconButton.filledTonal(onPressed: () => f.toggle(o.id), icon: const Icon(Icons.favorite, color: MehruColors.wine)))]); }, childCount: items.length), gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, childAspectRatio: .62, crossAxisSpacing: 10, mainAxisSpacing: 10)))
    ])));
  });
}
