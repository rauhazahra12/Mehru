import '../support/review_section.dart';
import '../support/help_centre_screen.dart';

import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/theme/mehru_typography.dart';
import '../../core/utils/photo_format.dart';
import '../../services/private_evidence_service.dart';
import '../../models/outfit.dart';
import '../../models/rental_booking.dart';
import '../../models/rental_payment.dart';
import '../../providers/auth_provider.dart';
import '../../providers/rental_provider.dart';
import '../../widgets/mehru_button.dart';
import '../../widgets/rental_ui.dart';
import 'availability_calendar.dart';
import 'payment_screens.dart';
import 'rental_request_screen.dart';
import '../../repositories/catalogue_repository.dart';
import '../../services/manual_email_service.dart';
import 'settlement_section.dart';
import '../chats/chat_screens.dart';

class RentalsScreen extends StatefulWidget {
  const RentalsScreen({super.key, required this.lender});
  final bool lender;

  @override
  State<RentalsScreen> createState() => _RentalsScreenState();
}

class _RentalsScreenState extends State<RentalsScreen> {
  Stream<List<RentalBooking>>? _stream;
  String? _uid;
  String _filter = 'All rentals';

  Map<String, bool Function(RentalBooking)> get _filters => {
    'All rentals': (_) => true,
    if (widget.lender) ...{
      'Incoming requests': (RentalBooking b) =>
          b.status == RentalStatus.requested,
      'Upcoming collections': (RentalBooking b) =>
          b.status == RentalStatus.confirmed,
      'Upcoming returns': (RentalBooking b) =>
          b.status == RentalStatus.collected && !b.isOverdue,
      'Overdue': (RentalBooking b) => b.isOverdue,
      'Completed rentals': (RentalBooking b) =>
          b.status == RentalStatus.completed,
    } else ...{
      'Pending requests': (RentalBooking b) =>
          b.status == RentalStatus.requested,
      'Upcoming rentals': (RentalBooking b) =>
          b.status == RentalStatus.confirmed,
    },
    'Awaiting payment': (b) => b.status == RentalStatus.awaitingPayment,
    'Active rentals': (b) =>
        [RentalStatus.collected, RentalStatus.overdue].contains(b.status),
    'Rental history': (b) => [
      RentalStatus.returned,
      RentalStatus.completed,
      RentalStatus.disputed,
    ].contains(b.status),
    'Cancelled or rejected': (b) => [
      RentalStatus.cancelled,
      RentalStatus.rejected,
      RentalStatus.expired,
    ].contains(b.status),
  };

  @override
  Widget build(BuildContext context) {
    final uid = context.watch<AuthProvider>().firebaseUser?.uid;
    final rentals = context.read<RentalProvider>().repository;
    if (uid != _uid) {
      _uid = uid;
      _stream = uid == null
          ? null
          : rentals.watchBookings(uid, lender: widget.lender);
    }
    return Scaffold(
      appBar: AppBar(title: Text(widget.lender ? 'Rentals' : 'My rentals')),
      body: StreamBuilder<List<RentalBooking>>(
        stream: _stream,
        builder: (context, snapshot) {
          if (uid == null) {
            return const Center(child: Text('Sign in to view rentals.'));
          }
          if (snapshot.hasError) {
            return Center(
              child: LoadFailure(
                'Could not load rentals.',
                () => setState(
                  () => _stream = rentals.watchBookings(
                    uid,
                    lender: widget.lender,
                  ),
                ),
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final filters = _filters;
          final bookings = snapshot.data!.where(filters[_filter]!).toList();
          if (_filter == 'Upcoming collections' ||
              _filter == 'Upcoming rentals') {
            bookings.sort((a, b) => a.period.start.compareTo(b.period.start));
          } else if (_filter == 'Upcoming returns') {
            bookings.sort((a, b) => a.period.end.compareTo(b.period.end));
          }
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              DropdownButtonFormField<String>(
                initialValue: _filter,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Rental status'),
                items: filters.keys
                    .map(
                      (label) =>
                          DropdownMenuItem(value: label, child: Text(label)),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _filter = v);
                },
              ),
              const SizedBox(height: 14),
              if (bookings.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(28),
                  child: Text(
                    'There are no rentals in this view.',
                    textAlign: TextAlign.center,
                  ),
                ),
              for (final booking in bookings)
                RentalCard(booking: booking, lender: widget.lender),
            ],
          );
        },
      ),
    );
  }
}

class RentalCard extends StatelessWidget {
  const RentalCard({super.key, required this.booking, required this.lender});
  final RentalBooking booking;
  final bool lender;

  @override
  Widget build(BuildContext context) {
    final period = booking.period;
    final action = booking.canExpire
        ? 'Review expired window'
        : switch (booking.status) {
            RentalStatus.requested =>
              lender ? 'Review request' : 'View request',
            RentalStatus.awaitingPayment => 'View reservation',
            RentalStatus.confirmed => 'View collection',
            RentalStatus.collected || RentalStatus.overdue => 'View return',
            _ => 'View details',
          };
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ListTile(
              leading: OutfitThumbnail(booking.imageUrl, size: 54),
              title: Text(booking.title, style: MehruTypography.titleMedium()),
              subtitle: Text(
                '${lender ? booking.customerName : booking.lenderName}\n'
                '${RentalDate.label(period.start)} – ${RentalDate.label(period.end)}',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _open(context),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                '${pkr(booking.rentalAmount)} rental\n'
                'Ref. ${booking.id}\n${booking.isOverdue ? 'Overdue' : booking.statusLabel}',
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: TextButton(
                onPressed: () => _open(context),
                child: Text(action),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _open(BuildContext context) => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => RentalDetailsScreen(id: booking.id, lender: lender),
    ),
  );
}

class RentalPolicyList extends StatelessWidget {
  const RentalPolicyList({
    super.key,
    required this.policies,
    required this.lateFee,
  });
  final Map policies;
  final int lateFee;

  @override
  Widget build(BuildContext context) {
    const labels = {
      'generalTerms': 'Rental terms',
      'pickup': 'Collection and return',
      'cleaning': 'Cleaning',
      'alterations': 'Temporary alterations',
      'lateReturn': 'Late return',
      'damage': 'Damage',
      'missingAccessories': 'Missing accessories',
      'cancellation': 'Cancellation',
      'payment': 'Payment',
      'payout': 'Lender payout',
    };
    return ExpansionTile(
      title: const Text('Rental agreement and policies'),
      children: [
        for (final entry in labels.entries)
          if (policies[entry.key]?.toString().isNotEmpty == true)
            ListTile(
              title: Text(entry.value),
              subtitle: Text(policies[entry.key].toString()),
            ),
        ListTile(
          title: const Text('Agreed daily late charge'),
          trailing: Text(pkr(lateFee)),
        ),
      ],
    );
  }
}

class RentalDetailsScreen extends StatefulWidget {
  const RentalDetailsScreen({
    super.key,
    required this.id,
    required this.lender,
  });
  final String id;
  final bool lender;

  @override
  State<RentalDetailsScreen> createState() => _RentalDetailsScreenState();
}

class _RentalDetailsScreenState extends State<RentalDetailsScreen> {
  late Stream<RentalBooking?> _stream;
  bool _busy = false;
  bool _triedExpiry = false;

  @override
  void initState() {
    super.initState();
    _connect();
  }

  void _connect() {
    _stream = context.read<RentalProvider>().repository.watchBooking(widget.id);
  }

  Future<void> _run(Future<void> Function() work, {String? success}) async {
    if (!mounted || _busy) return;
    setState(() => _busy = true);
    try {
      await work();
      if (mounted && success != null) showMessage(context, success);
    } catch (error) {
      debugPrint('Rental action: $error');
      if (mounted) {
        showMessage(
          context,
          actionError(error, 'Could not update this rental. Try again.'),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _dealEmail(RentalBooking booking, {required bool lender}) async {
    final period = booking.period;
    final requested = booking.status == RentalStatus.requested;
    final subject = requested
        ? 'Review rental deal ${booking.id}'
        : 'Rental deal update ${booking.id}';
    final body = [
      'Customer: ${booking.customerName}',
      'Outfit: ${booking.title}',
      'Booking reference: ${booking.id}',
      'Collection: ${RentalDate.label(period.start)}, ${RentalDate.timeLabel(period.collectionMinute)} PKT',
      'Return: ${RentalDate.label(period.end)}, ${RentalDate.timeLabel(period.returnMinute)} PKT',
      'Agreed rental: ${pkr(booking.rentalAmount)}',
      if (booking.deposit > 0) 'Refundable deposit: ${pkr(booking.deposit)}',
      if (!lender)
        'Expected lender earnings after commission: ${pkr(booking.lenderEarnings)}',
      'Status: ${booking.statusLabel}',
      '',
      requested
          ? 'Open Rentals inside Mehru to review and respond to the deal.'
          : 'Open Rental Details inside Mehru to review the response and next steps.',
    ].join('\n');
    final opened = await composeMehruEmail(subject: subject, body: body);
    if (mounted) {
      showMessage(
        context,
        opened
            ? 'Add the recipient in your mail app and send when ready.'
            : 'Email draft copied. Add the recipient in your mail app.',
      );
    }
  }

  Future<void> _changes(RentalBooking booking) async {
    final result = await showDialog<(String, RentalPeriod?)>(
      context: context,
      builder: (_) => _DealChangesDialog(booking: booking),
    );
    if (result == null || !mounted) return;
    final repo = context.read<RentalProvider>().repository;
    await _run(
      () =>
          repo.requestChanges(booking.id, result.$1, proposedPeriod: result.$2),
      success: 'Changes sent for customer review.',
    );
  }

  Future<void> _reviewRevision(RentalBooking booking) async {
    try {
      final outfit = await CatalogueRepository().fetchPublishedOutfitById(
        booking.outfitId,
      );
      if (outfit == null) {
        throw StateError('The outfit is no longer published.');
      }
      if (!mounted) return;
      final proposed = booking.data['proposedPeriod'] as Map?;
      await Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => RentalRequestScreen(
            outfit: outfit,
            revisionOf: booking.id,
            conversationId: booking.data['conversationId'] as String?,
            initialPeriod: proposed == null
                ? booking.period
                : RentalPeriod.fromMap(Map<String, dynamic>.from(proposed)),
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        showMessage(
          context,
          actionError(e, 'Could not open the revised deal.'),
        );
      }
    }
  }

  Future<void> _reject() async {
    var reason = '';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reject request?'),
        content: TextField(
          maxLength: 500,
          maxLines: 2,
          onChanged: (v) => reason = v,
          decoration: const InputDecoration(labelText: 'Reason (optional)'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Back'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Reject'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final repo = context.read<RentalProvider>().repository;
    await _run(
      () => repo.close(widget.id, RentalStatus.rejected, reason: reason),
      success: 'Request rejected.',
    );
  }

  Future<void> _dispute() async {
    var reason = '';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Open a return dispute'),
        content: TextField(
          maxLength: 500,
          maxLines: 3,
          onChanged: (value) => reason = value,
          decoration: const InputDecoration(labelText: 'Describe the issue'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Back'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Open dispute'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final repo = context.read<RentalProvider>().repository;
    await _run(
      () => repo.reportIssue(widget.id, dispute: reason),
      success: 'Return dispute recorded.',
    );
  }

  Future<void> _handover(
    RentalBooking booking, {
    required bool returning,
  }) async {
    final report = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _HandoverDialog(booking: booking, returning: returning),
    );
    if (report == null || !mounted) return;
    final repo = context.read<RentalProvider>().repository;
    await _run(
      () => repo.handover(widget.id, returning: returning, checklist: report),
      success: 'Your confirmation has been recorded.',
    );
  }

  String _timestamp(Timestamp timestamp) =>
      DateFormat('d MMM y, h:mm a')
          .format(timestamp.toDate().toUtc().add(const Duration(hours: 5)));

  @override
  Widget build(BuildContext context) {
    final repo = context.read<RentalProvider>().repository;
    return Scaffold(
      appBar: AppBar(title: const Text('Rental details')),
      body: StreamBuilder<RentalBooking?>(
        stream: _stream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: LoadFailure(
                'Could not load this rental.',
                () => setState(_connect),
              ),
            );
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final booking = snapshot.data;
          if (booking == null) {
            return const Center(child: Text('This rental is unavailable.'));
          }
          final period = booking.period;
          final lender =
              booking.lenderId ==
              context.watch<AuthProvider>().firebaseUser?.uid;
          if (booking.canExpire && !_triedExpiry) {
            _triedExpiry = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) {
                _run(() => repo.close(widget.id, RentalStatus.expired));
              }
            });
          }
          final timeline =
              (booking.data['statusTimes'] as Map).entries
                  .where((entry) => entry.value is Timestamp)
                  .toList()
                ..sort(
                  (a, b) =>
                      (a.value as Timestamp).compareTo(b.value as Timestamp),
                );
          final accessories = (booking.outfit['accessories'] as List).join(
            ', ',
          );
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: OutfitThumbnail(booking.imageUrl),
                    title: Text(
                      booking.title,
                      style: MehruTypography.titleMedium(),
                    ),
                    subtitle: Text(
                      '${booking.isOverdue ? 'Overdue' : booking.statusLabel} · Ref. ${booking.id}',
                    ),
                  ),
                  Text('Customer · ${booking.customerName}'),
                  Text('Lender · ${booking.lenderName}'),
                  if (!lender)
                    TextButton.icon(
                      onPressed: () => openLenderConversation(
                        context,
                        booking.lenderId,
                        bookingId: booking.id,
                      ),
                      icon: const Icon(Icons.chat_bubble_outline),
                      label: const Text('Message lender'),
                    ),
                  Text(
                    '${booking.outfit['category']} · Size ${booking.outfit['size']} · ${booking.outfit['condition']}',
                  ),
                  Text(
                    'Included accessories · ${accessories.isEmpty ? 'None listed' : accessories}',
                  ),
                  const Divider(height: 26),
                  Text('Event · ${RentalDate.label(period.event)}'),
                  Text(
                    'Collection · ${RentalDate.label(period.start)}, ${RentalDate.timeLabel(period.collectionMinute)} PKT',
                  ),
                  Text(
                    'Return · ${RentalDate.label(period.end)}, ${RentalDate.timeLabel(period.returnMinute)} PKT',
                  ),
                  if ([
                    RentalStatus.confirmed,
                    RentalStatus.collected,
                    RentalStatus.overdue,
                    RentalStatus.returned,
                    RentalStatus.completed,
                    RentalStatus.disputed,
                  ].contains(booking.status))
                    _CollectionPoint(id: booking.id),
                  Text('Rental amount · ${pkr(booking.rentalAmount)}'),
                  if (booking.deposit > 0)
                    Text('Refundable deposit · ${pkr(booking.deposit)}'),
                  Text('Total · ${pkr(booking.total)}'),
                  if (booking.data['agreementAcceptedAt']
                      case final Timestamp accepted)
                    Text('Agreement accepted · ${_timestamp(accepted)} PKT'),
                  if ((booking.data['note'] as String).isNotEmpty)
                    ListTile(
                      title: const Text('Customer note'),
                      subtitle: Text(booking.data['note'] as String),
                    ),
                  if (booking.data['rejectionReason'] case final String reason
                      when reason.isNotEmpty)
                    ListTile(
                      title: const Text('Reason for rejection'),
                      subtitle: Text(reason),
                    ),
                  RentalPolicyList(
                    policies: booking.policies,
                    lateFee: booking.data['dailyLateFeePkr'] as int,
                  ),
                  ExpansionTile(
                    title: const Text('Status timeline'),
                    children: [
                      for (final entry in timeline)
                        ListTile(
                          title: Text(
                            RentalStatus.values
                                .byName(entry.key.toString())
                                .label,
                          ),
                          subtitle: Text(
                            '${_timestamp(entry.value as Timestamp)} PKT',
                          ),
                        ),
                    ],
                  ),
                  for (final key in [
                    'collectionCustomer',
                    'collectionLender',
                    'returnCustomer',
                    'returnLender',
                  ])
                    if (booking.data[key] case final Map record)
                      ExpansionTile(
                        title: Text(
                          '${key.startsWith('return') ? 'Return' : 'Collection'} · ${key.endsWith('Lender') ? 'Lender' : 'Customer'}',
                        ),
                        children: [
                          ListTile(
                            title: Text('Condition · ${record['condition']}'),
                            subtitle: Text('${record['notes']}'),
                          ),
                          ListTile(
                            title: Text(
                              'Accessories checked · ${record['accessories']}',
                            ),
                            subtitle: Text(
                              'Cleaning · ${record['cleaning']}\nMissing accessories · ${record['missingAccessories']}',
                            ),
                          ),
                          for (final ref
                              in (record['evidenceRefs'] as List)
                                  .whereType<String>())
                            TextButton.icon(
                              onPressed: PrivateEvidenceService().isConfigured
                                  ? () => showDialog<void>(
                                      context: context,
                                      builder: (_) => _EvidencePreview(
                                        bookingId: widget.id,
                                        reference: ref,
                                      ),
                                    )
                                  : null,
                              icon: const Icon(Icons.photo_outlined),
                              label: const Text('View private photograph'),
                            ),
                          if (record['confirmedAt'] case final Timestamp stamp)
                            ListTile(title: Text('${_timestamp(stamp)} PKT')),
                        ],
                      ),
                  if (booking.data['actualReturnAt']
                      case final Timestamp actual)
                    ListTile(
                      title: const Text('Return recorded'),
                      subtitle: Text('${_timestamp(actual)} PKT'),
                    ),
                  if (booking.usesDeal &&
                      booking.status == RentalStatus.requested &&
                      !lender)
                    TextButton.icon(
                      onPressed: () => _dealEmail(booking, lender: false),
                      icon: const Icon(Icons.mail_outline),
                      label: const Text('Draft lender verification email'),
                    ),
                  if (booking.usesDeal &&
                      lender &&
                      [
                        RentalStatus.awaitingPayment,
                        RentalStatus.rejected,
                        RentalStatus.changesRequested,
                      ].contains(booking.status))
                    TextButton.icon(
                      onPressed: () => _dealEmail(booking, lender: true),
                      icon: const Icon(Icons.mail_outline),
                      label: const Text('Draft customer status email'),
                    ),
                  if (booking.data['changeRequest'] case final String changes)
                    ListTile(
                      title: const Text('Requested changes'),
                      subtitle: Text(changes),
                    ),
                  if (!lender &&
                      booking.status == RentalStatus.changesRequested)
                    MehruButton(
                      label: 'Review revised deal',
                      onPressed: () => _reviewRevision(booking),
                    ),
                  if (![
                    RentalStatus.requested,
                    RentalStatus.changesRequested,
                    RentalStatus.rejected,
                  ].contains(booking.status))
                    BookingPayments(
                      key: ValueKey('payments-${booking.id}'),
                      booking: booking,
                    ),
                  if (booking.status == RentalStatus.completed)
                    ReviewSection(
                      key: ValueKey(booking.id),
                      booking: booking,
                      lender: lender,
                    ),
                  Wrap(
                    spacing: 8,
                    children: [
                      TextButton.icon(
                        onPressed: () => openSafetyPage(
                          context,
                          SafetyCaseForm(
                            kind: 'booking',
                            reference: booking.id,
                            booking: booking,
                          ),
                        ),
                        icon: const Icon(Icons.flag_outlined),
                        label: const Text('Raise a rental dispute'),
                      ),
                      TextButton(
                        onPressed: () => openSafetyPage(
                          context,
                          ContactSupportScreen(bookingId: booking.id),
                        ),
                        child: const Text('Contact support'),
                      ),
                    ],
                  ),
                  if (booking.expiresAt != null &&
                      [
                        RentalStatus.requested,
                        RentalStatus.awaitingPayment,
                      ].contains(booking.status))
                    Text(
                      'Expires · ${DateFormat('d MMM y, h:mm a').format(booking.expiresAt!.toUtc().add(const Duration(hours: 5)))} PKT',
                    ),
                  if ([
                    RentalStatus.returned,
                    RentalStatus.completed,
                    RentalStatus.disputed,
                  ].contains(booking.status))
                    SettlementSection(
                      key: ValueKey('settlement-${booking.id}'),
                      booking: booking,
                    ),
                  if (booking.data['disputeReason'] case final String reason)
                    ListTile(
                      title: const Text('Dispute reason'),
                      subtitle: Text(reason),
                    ),
                  if (!_busy && booking.status == RentalStatus.returned)
                    TextButton(
                      onPressed: _dispute,
                      child: const Text('Open a return dispute'),
                    ),
                  if (!_busy &&
                      lender &&
                      booking.status == RentalStatus.collected &&
                      booking.isOverdue &&
                      booking.data['actualReturnAt'] == null)
                    TextButton(
                      onPressed: () => _run(() => repo.reportIssue(widget.id)),
                      child: const Text('Mark overdue'),
                    ),
                  if (_busy) const LinearProgressIndicator(),
                  if (!_busy && booking.canExpire)
                    MehruButton(
                      label: 'Close expired booking',
                      onPressed: () => _run(
                        () => repo.close(widget.id, RentalStatus.expired),
                      ),
                    ),
                  if (!_busy && !booking.canExpire) ...[
                    if (lender && booking.status == RentalStatus.requested) ...[
                      TextButton.icon(
                        onPressed: () {
                          final outfit = Outfit.fromMap({
                            'lenderId': booking.lenderId,
                            'title': booking.title,
                          }, id: booking.outfitId);
                          Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  ManageAvailabilityScreen(outfit: outfit),
                            ),
                          );
                        },
                        icon: const Icon(Icons.calendar_month_outlined),
                        label: const Text('View outfit calendar'),
                      ),
                      MehruButton(
                        label: booking.usesDeal
                            ? 'Confirm Deal'
                            : 'Accept and reserve dates',
                        onPressed: () async {
                          if (await confirmAction(
                            context,
                            booking.usesDeal
                                ? 'Confirm this deal?'
                                : 'Reserve these dates?',
                            booking.usesDeal
                                ? '$centralCheckoutPolicy\n\n$lenderPayoutConditions'
                                : 'The rental and cleaning dates will be held while payment is pending.',
                          )) {
                            _run(
                              () => repo.accept(widget.id),
                              success: 'Request accepted. Payment is pending.',
                            );
                          }
                        },
                      ),
                      if (booking.usesDeal)
                        TextButton(
                          onPressed: () => _changes(booking),
                          child: const Text('Request Changes'),
                        ),
                      TextButton(
                        onPressed: _reject,
                        child: Text(
                          booking.usesDeal ? 'Reject Deal' : 'Reject request',
                        ),
                      ),
                    ],
                    if ([
                          RentalStatus.requested,
                          RentalStatus.changesRequested,
                          RentalStatus.awaitingPayment,
                        ].contains(booking.status) ||
                        booking.status == RentalStatus.confirmed &&
                            booking.data['collectionCustomer'] == null &&
                            booking.data['collectionLender'] == null)
                      TextButton(
                        onPressed: () async {
                          if (await confirmAction(
                            context,
                            'Cancel this booking?',
                            'Held dates will be released. Any payments received will be reviewed for refunds under your agreement.',
                          )) {
                            _run(
                              () =>
                                  repo.close(widget.id, RentalStatus.cancelled),
                              success: 'Booking cancelled.',
                            );
                          }
                        },
                        child: Text(
                          booking.status == RentalStatus.requested && !lender
                              ? 'Withdraw request'
                              : 'Cancel booking',
                        ),
                      ),
                    if (booking.status == RentalStatus.confirmed &&
                        booking.data['depositStatus'] == 'held' &&
                        booking.data[booking.confirmationKey(
                              returning: false,
                              lender: lender,
                            )] ==
                            null)
                      MehruButton(
                        label: 'Record collection',
                        onPressed: () => _handover(booking, returning: false),
                      ),
                    if ([
                          RentalStatus.collected,
                          RentalStatus.overdue,
                        ].contains(booking.status) &&
                        booking.data[booking.confirmationKey(
                              returning: true,
                              lender: lender,
                            )] ==
                            null)
                      MehruButton(
                        label: 'Record return',
                        onPressed: () => _handover(booking, returning: true),
                      ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _DealChangesDialog extends StatefulWidget {
  const _DealChangesDialog({required this.booking});
  final RentalBooking booking;
  @override
  State<_DealChangesDialog> createState() => _DealChangesDialogState();
}

class _DealChangesDialogState extends State<_DealChangesDialog> {
  String _reason = '';
  late var _start = widget.booking.period.start;
  late var _end = widget.booking.period.end;
  bool _datesEdited = false;

  Future<void> _pick(bool returning) async {
    final current = returning ? _end : _start;
    final today = RentalDate.today;
    final date = await showDatePicker(
      context: context,
      initialDate: RentalDate.asDate(current < today ? today : current),
      firstDate: RentalDate.asDate(today),
      lastDate: RentalDate.asDate(today + RentalDate.horizon),
    );
    if (date == null || !mounted) return;
    setState(() {
      final day = RentalDate.fromDate(date);
      if (returning) {
        _end = day;
      } else {
        _start = day;
      }
      _datesEdited = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final period = widget.booking.period;
    final proposed = RentalPeriod(
      event: period.event,
      start: _start,
      end: _end,
      collectionMinute: period.collectionMinute,
      returnMinute: period.returnMinute,
    );
    var datesValid = !_datesEdited;
    if (_datesEdited) {
      try {
        proposed.validate(buffer: widget.booking.buffer);
        datesValid = true;
      } on StateError {
        datesValid = false;
      }
    }
    return AlertDialog(
      title: const Text('Request Changes'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              onChanged: (value) => setState(() => _reason = value.trim()),
              maxLength: 500,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Explain the changes',
              ),
            ),
            TextButton(
              onPressed: () => _pick(false),
              child: Text('Proposed collection · ${RentalDate.label(_start)}'),
            ),
            TextButton(
              onPressed: () => _pick(true),
              child: Text('Proposed return · ${RentalDate.label(_end)}'),
            ),
            if (!datesValid)
              const Text(
                'Choose a future rental period that includes the event date.',
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Back'),
        ),
        FilledButton(
          onPressed: _reason.isEmpty || !datesValid
              ? null
              : () => Navigator.pop(context, (
                  _reason,
                  _datesEdited ? proposed : null,
                )),
          child: const Text('Send changes'),
        ),
      ],
    );
  }
}

class _CollectionPoint extends StatefulWidget {
  const _CollectionPoint({required this.id});
  final String id;

  @override
  State<_CollectionPoint> createState() => _CollectionPointState();
}

class _CollectionPointState extends State<_CollectionPoint> {
  late final _stream = context
      .read<RentalProvider>()
      .repository
      .watchCollectionPoint(widget.id);
  @override
  Widget build(BuildContext context) => StreamBuilder<Map<String, dynamic>?>(
    stream: _stream,
    builder: (context, snapshot) {
      final point = snapshot.data;
      if (point == null) return const SizedBox.shrink();
      return ListTile(
        title: const Text('Private collection point'),
        subtitle: Text('${point['address']}\n${point['instructions']}'),
      );
    },
  );
}

class _HandoverDialog extends StatefulWidget {
  const _HandoverDialog({required this.booking, required this.returning});
  final RentalBooking booking;
  final bool returning;
  @override
  State<_HandoverDialog> createState() => _HandoverDialogState();
}

class _HandoverDialogState extends State<_HandoverDialog> {
  final _notes = TextEditingController();
  final _checked = <String>{};
  String _condition = 'As agreed';
  String _cleaning = 'Clean';
  bool _confirmed = false;
  bool _uploading = false;
  final _evidence = PrivateEvidenceService();
  final _refs = <String>[];

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickEvidence() async {
    setState(() => _uploading = true);
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1800,
        maxHeight: 1800,
        imageQuality: 82,
      );
      if (file == null) return;
      if (await file.length() > 8 * 1024 * 1024) {
        throw StateError('Choose a photograph under 8 MB.');
      }
      final bytes = await file.readAsBytes();
      final type = photoContentType(bytes);
      if (type == null) {
        throw StateError('Choose a JPEG, PNG or WebP photograph.');
      }
      final ref = await _evidence.upload(
        bookingId: widget.booking.id,
        returning: widget.returning,
        bytes: bytes,
        contentType: type,
      );
      if (mounted) setState(() => _refs.add(ref));
    } catch (error) {
      debugPrint('Private handover evidence: $error');
      if (mounted) {
        showMessage(
          context,
          actionError(error, 'Could not upload evidence. Try again.'),
        );
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final returning = widget.returning;
    final items = (widget.booking.outfit['accessories'] as List)
        .whereType<String>()
        .toSet();
    final needsNotes =
        _condition == 'Condition issue' || _cleaning == 'Cleaning needed';
    return AlertDialog(
      title: Text(returning ? 'Confirm return' : 'Confirm collection'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: _condition,
                decoration: const InputDecoration(
                  labelText: 'Garment condition',
                ),
                items: ['As agreed', 'Condition issue']
                    .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                    .toList(),
                onChanged: (s) {
                  if (s != null) setState(() => _condition = s);
                },
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _cleaning,
                decoration: const InputDecoration(labelText: 'Cleaning status'),
                items: ['Clean', 'Cleaning needed']
                    .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                    .toList(),
                onChanged: (s) {
                  if (s != null) setState(() => _cleaning = s);
                },
              ),
              if (items.isNotEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: Text('Check each accessory present at handover.'),
                ),
              for (final item in items)
                CheckboxListTile(
                  title: Text(item),
                  value: _checked.contains(item),
                  onChanged: (value) => setState(() {
                    if (value == true) {
                      _checked.add(item);
                    } else {
                      _checked.remove(item);
                    }
                  }),
                ),
              TextField(
                controller: _notes,
                maxLines: 3,
                maxLength: 1000,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: returning
                      ? 'Condition or missing accessory notes'
                      : 'Existing damage notes',
                ),
              ),
              if (_uploading) const LinearProgressIndicator(),
              if (_evidence.isConfigured)
                TextButton.icon(
                  onPressed: _uploading || _refs.length >= 3
                      ? null
                      : _pickEvidence,
                  icon: const Icon(Icons.add_a_photo_outlined),
                  label: Text('Add private photograph (${_refs.length}/3)'),
                ),
              for (var i = 0; i < _refs.length; i++)
                ListTile(
                  title: Text('Private photograph ${i + 1}'),
                  trailing: IconButton(
                    tooltip: 'Remove reference',
                    icon: const Icon(Icons.close),
                    onPressed: _uploading
                        ? null
                        : () => setState(() => _refs.removeAt(i)),
                  ),
                ),
              CheckboxListTile(
                value: _confirmed,
                onChanged: (v) => setState(() => _confirmed = v == true),
                title: Text(
                  returning
                      ? 'I confirm the outfit was returned.'
                      : 'I confirm the outfit was collected.',
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Back'),
        ),
        FilledButton(
          onPressed:
              _uploading ||
                  !_confirmed ||
                  needsNotes && _notes.text.trim().isEmpty
              ? null
              : () => Navigator.pop(context, <String, dynamic>{
                  'condition': _condition,
                  'cleaning': _cleaning,
                  'notes': _notes.text.trim(),
                  'accessories': _checked.toList(),
                  'missingAccessories': items.difference(_checked).toList(),
                  'evidenceRefs': _refs.toList(),
                }),
          child: const Text('Confirm'),
        ),
      ],
    );
  }
}

class _EvidencePreview extends StatefulWidget {
  const _EvidencePreview({required this.bookingId, required this.reference});
  final String bookingId, reference;

  @override
  State<_EvidencePreview> createState() => _EvidencePreviewState();
}

class _EvidencePreviewState extends State<_EvidencePreview> {
  late Future<Uint8List> _image = _load();
  Future<Uint8List> _load() =>
      PrivateEvidenceService().read(widget.bookingId, widget.reference);

  @override
  Widget build(BuildContext context) => Dialog(
    child: SizedBox(
      width: 540,
      height: 420,
      child: FutureBuilder<Uint8List>(
        future: _image,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: LoadFailure(
                'Could not load the photograph.',
                () => setState(() => _image = _load()),
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          return InteractiveViewer(
            child: Image.memory(
              snapshot.data!,
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) =>
                  const Center(child: Text('Photograph unavailable.')),
            ),
          );
        },
      ),
    ),
  );
}
