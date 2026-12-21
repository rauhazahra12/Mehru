import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/mehru_typography.dart';
import '../../models/outfit.dart';
import '../../providers/auth_provider.dart';
import '../../providers/inventory_provider.dart';
import '../../providers/lender_provider.dart';
import '../../repositories/inventory_repository.dart';
import '../../widgets/mehru_button.dart';
import '../../widgets/rental_ui.dart';
import '../marketplace/outfit_preview_screen.dart';
import '../rentals/availability_calendar.dart';
import 'outfit_editor_screen.dart';

class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key});

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  Stream<List<Outfit>>? _stream;
  String? _uid;
  OutfitStatus? _status;
  String _search = '';
  String _sort = 'Newest';
  final _saving = <String>{};

  void _edit([Outfit? outfit]) {
    final lender = context.read<LenderProvider>().lenderProfile;
    if (lender == null) return;
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => OutfitEditorScreen(lender: lender, outfit: outfit),
      ),
    );
  }

  Future<void> _change(Outfit outfit, OutfitStatus status) async {
    if (status == OutfitStatus.published) {
      _edit(outfit);
      return;
    }
    if (!await confirmAction(
          context,
          '${status.label} listing?',
          switch (status) {
            OutfitStatus.archived => 'Archiving removes this listing from the marketplace and preserves rental history.',
            OutfitStatus.hidden =>
              'Customers will no longer see this outfit in the marketplace.',
            _ => 'Customers will see this outfit in the marketplace.',
          },
        ) ||
        !mounted)
      return;
    setState(() => _saving.add(outfit.id));
    try {
      await context.read<InventoryProvider>().repository.changeStatus(
        outfit,
        status,
      );
      if (mounted) showMessage(context, 'Listing updated.');
    } catch (error) {
      debugPrint('Listing status: $error');
      if (mounted)
        showMessage(
          context,
          actionError(error, 'Could not update the listing.'),
        );
    } finally {
      if (mounted) setState(() => _saving.remove(outfit.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = context.watch<AuthProvider>().firebaseUser?.uid;
    final lender = context.watch<LenderProvider>();
    final inventory = context.read<InventoryProvider>();
    if (_uid != uid) {
      _uid = uid;
      _stream = uid == null ? null : inventory.watch(uid);
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Listings')),
      body: StreamBuilder<List<Outfit>>(
        stream: _stream,
        builder: (context, snapshot) {
          final outfits = (snapshot.data ?? [])
              .where(
                (o) =>
                    (_status == null || o.status == _status) &&
                    '${o.title} ${o.category}'.toLowerCase().contains(_search),
              )
              .toList();
          int date(Outfit o) => o.createdAt?.millisecondsSinceEpoch ?? 0;
          outfits.sort(
            (a, b) => switch (_sort) {
              'Oldest' => date(a).compareTo(date(b)),
              'Rental price' => a.rentalPricePkr.compareTo(b.rentalPricePkr),
              _ => date(b).compareTo(date(a)),
            },
          );
          return ListView(
            padding: const EdgeInsets.all(20),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            children: [
              MehruButton(
                label: 'Add new outfit',
                icon: Icons.add,
                onPressed: lender.lenderProfile == null ? null : () => _edit(),
              ),
              if (lender.errorMessage != null &&
                  lender.lenderProfile == null &&
                  uid != null)
                LoadFailure(
                  'Could not load your storefront.',
                  () => lender.loadLenderData(uid),
                ),
              const SizedBox(height: 12),
              TextField(
                decoration: const InputDecoration(
                  labelText: 'Search title or category',
                  prefixIcon: Icon(Icons.search),
                ),
                onChanged: (v) =>
                    setState(() => _search = v.trim().toLowerCase()),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: [
                  for (final status in [null, ...OutfitStatus.values])
                    ChoiceChip(
                      label: Text(status?.label ?? 'All outfits'),
                      selected: _status == status,
                      onSelected: (_) => setState(() => _status = status),
                    ),
                ],
              ),
              DropdownButton<String>(
                value: _sort,
                items: ['Newest', 'Oldest', 'Rental price']
                    .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _sort = v);
                },
              ),
              if (snapshot.hasError && uid != null)
                LoadFailure(
                  'Could not load inventory.',
                  () => setState(() => _stream = inventory.watch(uid)),
                )
              else if (!snapshot.hasData && uid != null)
                const Center(child: CircularProgressIndicator())
              else if (outfits.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 36),
                  child: Text(
                    'No outfits match this view.',
                    textAlign: TextAlign.center,
                  ),
                ),
              for (final outfit in outfits)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ListTile(
                          leading: OutfitThumbnail(outfit.primaryImageUrl),
                          title: Text(
                            outfit.title.isEmpty
                                ? 'Untitled outfit'
                                : outfit.title,
                            style: MehruTypography.titleMedium(),
                          ),
                          subtitle: Text(
                            '${outfit.category} · ${outfit.status.label}\n${pkr(outfit.rentalPricePkr)} rental · ${pkr(outfit.securityDepositPkr)} deposit',
                          ),
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) => OutfitPreviewScreen(
                                outfitId: outfit.id,
                                initialOutfit: outfit,
                                lenderPreview: true,
                                previewPhotos: {
                                  if (outfit.primaryImageUrl != null)
                                    outfit.primaryImageUrl!,
                                  ...outfit.imageUrls,
                                }.toList(),
                              ),
                            ),
                          ),
                          trailing: _saving.contains(outfit.id)
                              ? const CircularProgressIndicator()
                              : PopupMenuButton<String>(
                                  onSelected: (choice) {
                                    if (choice == 'edit') {
                                      _edit(outfit);
                                    } else if (choice == 'calendar') {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute<void>(
                                          builder: (_) =>
                                              ManageAvailabilityScreen(
                                                outfit: outfit,
                                              ),
                                        ),
                                      );
                                    } else {
                                      _change(
                                        outfit,
                                        OutfitStatus.fromString(choice),
                                      );
                                    }
                                  },
                                  itemBuilder: (_) => [
                                    const PopupMenuItem(
                                      value: 'calendar',
                                      child: Text('Availability calendar'),
                                    ),
                                    if (InventoryRepository.transitions(
                                      outfit.status,
                                    ).isNotEmpty)
                                      const PopupMenuItem(
                                        value: 'edit',
                                        child: Text('Edit outfit'),
                                      ),
                                    for (final status
                                        in InventoryRepository.transitions(
                                          outfit.status,
                                        ))
                                      PopupMenuItem(
                                        value: status.value,
                                        child: Text(switch (status) {
                                          OutfitStatus.published =>
                                            outfit.status == OutfitStatus.hidden
                                                ? 'Republish outfit'
                                                : 'Publish draft',
                                          OutfitStatus.hidden => 'Hide outfit',
                                          _ => 'Archive outfit',
                                        }),
                                      ),
                                  ],
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
