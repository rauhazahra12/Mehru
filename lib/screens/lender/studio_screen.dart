import '../mehr/mehr_screen.dart';
import 'package:flutter/material.dart';

import '../notifications/notification_screen.dart';
import '../rentals/payment_screens.dart';
import 'package:provider/provider.dart';

import '../../core/theme/mehru_colors.dart';
import '../../core/theme/mehru_typography.dart';
import '../../models/outfit.dart';
import '../../models/rental_booking.dart';
import '../../providers/auth_provider.dart';
import '../../providers/inventory_provider.dart';
import '../../providers/lender_provider.dart';
import '../../providers/rental_provider.dart';
import '../../widgets/mehru_avatar.dart';
import '../../widgets/mehru_button.dart';
import '../../widgets/mehru_card.dart';
import '../../widgets/rental_ui.dart';
import '../rentals/rental_screens.dart';
import 'outfit_editor_screen.dart';

class StudioScreen extends StatefulWidget {
  const StudioScreen({
    super.key,
    required this.onListings,
    required this.onRentals,
  });
  final VoidCallback onListings, onRentals;

  @override
  State<StudioScreen> createState() => _StudioScreenState();
}

class _StudioScreenState extends State<StudioScreen> {
  Stream<List<Outfit>>? _inventory;
  Stream<List<RentalBooking>>? _rentals;
  String? _uid;

  void _connect(String? uid) {
    _uid = uid;
    _inventory = uid == null
        ? null
        : context.read<InventoryProvider>().watch(uid);
    _rentals = uid == null
        ? null
        : context.read<RentalProvider>().repository.watchBookings(
            uid,
            lender: true,
          );
  }

  Widget _metric(String label, int value) => SizedBox(
    width: 144,
    child: MehruCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$value', style: MehruTypography.headlineMedium()),
          Text(label, style: MehruTypography.bodySmall()),
        ],
      ),
    ),
  );

  Widget _title(String label) => Padding(
    padding: const EdgeInsets.only(top: 22, bottom: 8),
    child: Text(label, style: MehruTypography.titleMedium()),
  );

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final lender = context.watch<LenderProvider>();
    final uid = auth.firebaseUser?.uid;
    final profile = lender.lenderProfile;
    if (uid != _uid) _connect(uid);

    return Scaffold(
      appBar: AppBar(title: const Text('Studio'), actions: const [NotificationBell()]),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
            children: [
              MehruCard(
                backgroundColor: MehruColors.blushLight,
                child: Row(
                  children: [
                    MehruAvatar(
                      name: profile?.storefrontName ?? 'Mehru',
                      imageUrl: profile?.logoUrl,
                      radius: 30,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Welcome, ${profile?.storefrontName ?? auth.userProfile?.fullName ?? 'lender'}',
                            style: MehruTypography.headlineMedium(),
                          ),
                          if (profile != null)
                            Text(
                              '${profile.lenderType.title} · ${profile.city}',
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 15),
              if (lender.errorMessage != null && profile == null && uid != null)
                LoadFailure(
                  'Could not load your storefront.',
                  () => lender.loadLenderData(uid),
                ),
              if (profile != null && auth.firebaseUser?.emailVerified == true) ...[
                MehruCard(
                  backgroundColor: MehruColors.blushLight,
                  onTap: () => Navigator.push(context, MaterialPageRoute<void>(
                    builder: (_) => MehrScreen(lender: profile),
                  )),
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: ClipOval(child: Image.asset('assets/mehr.png', width: 52, height: 52,
                      fit: BoxFit.cover, errorBuilder: (_, _, _) => const Icon(Icons.local_florist_outlined))),
                    title: Text('Meet Mehr', style: MehruTypography.headlineMedium()),
                    subtitle: const Text('Your AI Business Assistant'),
                    trailing: const Icon(Icons.chevron_right),
                  ),
                ),
                const SizedBox(height: 15),
              ],
              MehruButton(
                label: 'Add new outfit',
                icon: Icons.add,
                onPressed: profile == null
                    ? null
                    : () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => OutfitEditorScreen(lender: profile),
                        ),
                      ),
              ),
              Wrap(
                spacing: 8,
                children: [
                  TextButton.icon(
                    onPressed: widget.onListings,
                    icon: const Icon(Icons.checkroom_outlined),
                    label: const Text('Manage listings'),
                  ),
                  TextButton.icon(
                    onPressed: widget.onRentals,
                    icon: const Icon(Icons.event_note_outlined),
                    label: const Text('Manage rentals'),
                  ),
                  TextButton.icon(
                    onPressed: profile == null ? null : () => Navigator.push(context, MaterialPageRoute<void>(
                      builder: (_) => const PaymentSettingsScreen(),
                    )),
                    icon: const Icon(Icons.account_balance_wallet_outlined),
                    label: const Text('Payment settings'),
                  ),
                ],
              ),
              StreamBuilder<List<Outfit>>(
                stream: _inventory,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return LoadFailure(
                      'Could not load inventory.',
                      () => setState(() => _connect(uid)),
                    );
                  }
                  if (!snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final outfits = snapshot.data!;
                  final attention = outfits
                      .where(
                        (o) =>
                            o.status == OutfitStatus.draft ||
                            o.status == OutfitStatus.suspended ||
                            o.isPublished && o.primaryImageUrl == null,
                      )
                      .toList();
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _title('Inventory'),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _metric('Total outfits', outfits.length),
                          _metric(
                            'Published',
                            outfits.where((o) => o.isPublished).length,
                          ),
                          _metric(
                            'Drafts',
                            outfits
                                .where((o) => o.status == OutfitStatus.draft)
                                .length,
                          ),
                          _metric(
                            'Hidden',
                            outfits
                                .where((o) => o.status == OutfitStatus.hidden)
                                .length,
                          ),
                        ],
                      ),
                      _title('Inventory requiring attention'),
                      if (attention.isEmpty)
                        Text(
                          outfits.isEmpty
                              ? 'Add your first outfit to start your collection.'
                              : 'Your inventory is up to date.',
                        ),
                      for (final outfit in attention.take(4))
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: OutfitThumbnail(outfit.primaryImageUrl),
                          title: Text(
                            outfit.title.isEmpty
                                ? 'Untitled outfit'
                                : outfit.title,
                          ),
                          subtitle: Text(
                            outfit.isPublished
                                ? 'Add a cover photograph'
                                : outfit.status.label,
                          ),
                          onTap: widget.onListings,
                        ),
                    ],
                  );
                },
              ),
              StreamBuilder<List<RentalBooking>>(
                stream: _rentals,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return LoadFailure(
                      'Could not load rental activity.',
                      () => setState(() => _connect(uid)),
                    );
                  }
                  if (!snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final bookings = [...snapshot.data!]
                    ..sort(
                      (a, b) => (b.updatedAt?.millisecondsSinceEpoch ?? 0)
                          .compareTo(a.updatedAt?.millisecondsSinceEpoch ?? 0),
                    );
                  final confirmed = bookings
                      .where((b) => b.status == RentalStatus.confirmed)
                      .toList();
                  final active = bookings
                      .where(
                        (b) => [
                          RentalStatus.collected,
                          RentalStatus.overdue,
                        ].contains(b.status),
                      )
                      .toList();
                  final schedule = [
                    for (final b in confirmed)
                      (b.period.start, 'Collection', b),
                    for (final b in [...confirmed, ...active])
                      (b.period.end, 'Return', b),
                  ]..sort((a, b) => a.$1.compareTo(b.$1));
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      LenderEarnings(bookings: bookings),
                      _title('Rentals'),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _metric(
                            'Incoming requests',
                            bookings
                                .where(
                                  (b) =>
                                      b.status == RentalStatus.requested &&
                                      !b.canExpire,
                                )
                                .length,
                          ),
                          _metric('Confirmed rentals', confirmed.length),
                          _metric(
                            'Outfits rented',
                            active.map((b) => b.outfitId).toSet().length,
                          ),
                        ],
                      ),
                      _title('Collection and return schedule'),
                      if (schedule.isEmpty)
                        const Text(
                          'Your confirmed handovers will appear here.',
                        ),
                      for (final item in schedule.take(5))
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.calendar_today_outlined),
                          title: Text('${item.$2} · ${item.$3.title}'),
                          subtitle: Text(RentalDate.label(item.$1)),
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) => RentalDetailsScreen(
                                id: item.$3.id,
                                lender: true,
                              ),
                            ),
                          ),
                        ),
                      _title('Recent rental activity'),
                      if (bookings.isEmpty)
                        const Text(
                          'New requests will appear here as customers discover your outfits.',
                        ),
                      for (final booking in bookings.take(3))
                        RentalCard(booking: booking, lender: true),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
