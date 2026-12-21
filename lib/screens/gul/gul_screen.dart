import 'dart:collection';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../ai/gul_repository.dart';
import '../../core/theme/mehru_colors.dart';
import '../../core/theme/mehru_typography.dart';
import '../../models/outfit.dart';
import '../../models/rental_booking.dart';
import '../../providers/auth_provider.dart';
import '../../providers/profile_provider.dart';
import '../../widgets/mehru_card.dart';
import '../../widgets/outfit_card.dart';
import '../../widgets/rental_ui.dart';
import '../marketplace/outfit_preview_screen.dart';
import '../rentals/payment_screens.dart';
import '../rentals/rental_screens.dart';

class GulScreen extends StatefulWidget {
  const GulScreen({super.key});
  @override
  State<GulScreen> createState() => _GulScreenState();
}

class _GulScreenState extends State<GulScreen> {
  final _repo = GulRepository();
  final _draft = TextEditingController();
  final _scroll = ScrollController();
  final _outfits = <String, Future<Outfit?>>{};
  String? _thread;
  List<GulData> _turns = [];
  RentalBooking? _booking;
  Uint8List? _photo;
  bool _replacement = false;
  bool _thinking = false;
  String? _error;

  @override
  void dispose() {
    _draft.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _newConversation() {
    setState(() {
      _thread = null;
      _turns = [];
      _booking = null;
      _replacement = false;
      _photo = null;
      _error = null;
      _draft.clear();
    });
  }

  Future<void> _pickPhoto() async {
    final consent = await confirmAction(
      context,
      'Use a styling photograph?',
      'This photograph will be sent to Gemini for styling. Choose jewellery, clothing, accessories or inspiration. Keep faces, documents and payment screenshots out of the photograph.',
    );
    if (!consent || !mounted) return;
    try {
      final photo = await pickPrivatePhoto();
      if (photo != null && mounted) setState(() => _photo = photo);
    } catch (e) {
      if (mounted)
        showMessage(
          context,
          actionError(e, 'Could not select this photograph.'),
        );
    }
  }

  Future<void> _ask() async {
    if (_thinking || !mounted) return;
    final prompt = _draft.text.trim();
    if (prompt.isEmpty && _photo == null) return;
    final text = prompt.isEmpty
        ? 'Style an occasion look around this photograph.'
        : prompt;
    final auth = context.read<AuthProvider>();
    final profile = context.read<ProfileProvider>();
    final owner = auth.firebaseUser?.uid;
    if (owner == null) return;
    final prior = List<GulData>.from(_turns);
    final thread = _thread ??= _repo.newConversationId();
    final image = _photo;
    final booking = _booking;
    final replacement = _replacement;
    setState(() {
      _thinking = true;
      _error = null;
    });
    try {
      final result = await _repo.answer(
        prompt: text,
        history: prior,
        customerCity: auth.userProfile?.city,
        preferences: profile.stylePreferences,
        measurements: profile.measurements,
        selected: booking,
        replacement: replacement,
        image: image,
      );
      if (!mounted || auth.firebaseUser?.uid != owner) return;
      final localText = GulRepository.financialText(text)
          ? 'Asked about my rental or payment'
          : GulRepository.redact(text);
      final turns = [
        ...prior,
        {
          'role': 'user',
          'text': localText,
          if (image != null) 'photoUsed': true,
        },
        result.toMap(),
      ];
      setState(() {
        _turns = turns;
        _draft.clear();
        _photo = null;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scroll.hasClients) {
          _scroll.animateTo(
            _scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOut,
          );
        }
      });
      try {
        await _repo.storeConversation(thread, turns, owner);
      } catch (_) {
        if (mounted)
          setState(
            () => _error = 'This conversation could not be saved. The response is still visible here.',
          );
      }
    } catch (e) {
      if (!mounted) return;
      final issue = e.toString().toLowerCase();
      setState(
        () => _error = e is StateError
            ? e.message.toString()
            : issue.contains('quota') ||
                  issue.contains('429') ||
                  issue.contains('resource_exhausted')
            ? 'Gul has reached its usage limit. Try again later.'
            : issue.contains('permission') ||
                  issue.contains('403') ||
                  issue.contains('app check')
            ? 'Gul could not connect to Gemini. Check Firebase AI Logic and App Check configuration.'
            : 'Gul couldn’t finish this request. Your draft is ready to retry.',
      );
    } finally {
      if (mounted) setState(() => _thinking = false);
    }
  }

  Future<void> _chooseRental() async {
    try {
      final future = _repo.recentBookings();
      final booking = await showModalBottomSheet<RentalBooking>(
        context: context,
        showDragHandle: true,
        builder: (context) => FutureBuilder<List<RentalBooking>>(
          future: future,
          builder: (context, snapshot) {
            if (snapshot.hasError)
              return const Center(child: Text('Could not load your rentals.'));
            if (!snapshot.hasData)
              return const Center(child: CircularProgressIndicator());
            final rentals = snapshot.data!;
            if (rentals.isEmpty)
              return const Center(
                child: Text('You have no rental requests yet.'),
              );
            return ListView(
              children: [
                const ListTile(title: Text('Choose a rental')),
                for (final rental in rentals)
                  ListTile(
                    leading: OutfitThumbnail(rental.imageUrl),
                    title: Text(rental.title),
                    subtitle: Text(
                      '${rental.status.label} · ${RentalDate.label(rental.period.event)}',
                    ),
                    onTap: () => Navigator.pop(context, rental),
                  ),
              ],
            );
          },
        ),
      );
      if (!mounted || booking == null) return;
      setState(() {
        _booking = booking;
        _replacement = false;
        _photo = null;
        _draft.text = 'Explain the status and next steps for this rental.';
      });
    } catch (e) {
      if (mounted)
        showMessage(context, actionError(e, 'Could not open your rentals.'));
    }
  }

  Future<void> _saveLook(List<GulData> rows) async {
    final title = rows.length > 1
        ? 'Event wardrobe'
        : rows.single['title'] as String;
    if (!await confirmAction(
          context,
          'Save this look?',
          'Add $title to your private saved looks.',
        ) ||
        !mounted)
      return;
    try {
      await _repo.saveLook(title, rows);
      if (mounted) showMessage(context, 'Look saved.');
    } catch (e) {
      if (mounted)
        showMessage(context, actionError(e, 'Could not save this look.'));
    }
  }

  Future<void> _openLibrary({required bool looks}) async {
    final source = looks ? _repo.looks() : _repo.history();
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheet) => FractionallySizedBox(
        heightFactor: 0.84,
        child: StreamBuilder<QuerySnapshot<GulData>>(
          stream: source,
          builder: (context, snapshot) {
            if (snapshot.hasError)
              return const Center(
                child: Text('Could not load your Gul library.'),
              );
            if (!snapshot.hasData)
              return const Center(child: CircularProgressIndicator());
            final docs = snapshot.data!.docs;
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              children: [
                Text(
                  looks ? 'Saved looks' : 'Conversation history',
                  style: MehruTypography.headlineMedium(),
                ),
                if (docs.isEmpty)
                  const ListTile(title: Text('Nothing saved here yet.')),
                for (final doc in docs)
                  if (looks)
                    ExpansionTile(
                      title: Text(doc.data()['title'] as String),
                      children: [
                        for (final item in _maps(doc.data()['outfits']))
                          _recommendation(item, archived: true),
                        TextButton.icon(
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => _delete(sheet, doc.id, looks: true),
                          label: const Text('Delete saved look'),
                        ),
                      ],
                    )
                  else
                    ListTile(
                      title: Text(doc.data()['title'] as String),
                      trailing: IconButton(
                        tooltip: 'Delete conversation',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => _delete(sheet, doc.id, looks: false),
                      ),
                      onTap: () {
                        setState(() {
                          _thread = doc.id;
                          _turns = _maps(doc.data()['turns']);
                          _booking = null;
                          _replacement = false;
                          _photo = null;
                          _error = null;
                          _draft.clear();
                        });
                        Navigator.pop(sheet);
                      },
                    ),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _delete(
    BuildContext sheet,
    String doc, {
    required bool looks,
  }) async {
    if (!await confirmAction(
      sheet,
      looks ? 'Delete saved look?' : 'Delete conversation?',
      'This entry will be removed from your private Gul library.',
    ))
      return;
    try {
      if (looks) {
        await _repo.deleteLook(doc);
      } else {
        await _repo.deleteConversation(doc);
        if (mounted && _thread == doc) _newConversation();
      }
    } catch (e) {
      if (sheet.mounted)
        showMessage(sheet, actionError(e, 'Could not delete this entry.'));
    }
  }

  static List<GulData> _maps(dynamic value) => value is List
      ? value.whereType<Map>().map((entry) => GulData.from(entry)).toList()
      : [];

  Widget _recommendation(
    GulData row, {
    bool archived = false,
    bool individual = false,
  }) {
    final id = row['id'] as String;
    final event = row['event'] as String?;
    final fit = row['fit'] as Map? ?? const {};
    final start = row['start'] as int;
    final end = row['end'] as int;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: MehruCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              [
                if (event != null) event,
                RentalDate.label(row['day'] as int),
              ].join(' · '),
              style: MehruTypography.eyebrow(),
            ),
            Text(
              '${pkr(row['rental'] as int)} rental · ${pkr(row['deposit'] as int)} refundable deposit',
            ),
            if (start != end)
              Text(
                'Rental window · ${RentalDate.label(start)} to ${RentalDate.label(end)}',
              ),
            if (archived)
              const Text(
                'Price and dates reflect the original recommendation.',
              ),
            FutureBuilder<Outfit?>(
              future: _outfits.putIfAbsent(id, () => _repo.outfit(id)),
              builder: (context, snapshot) {
                void open(Outfit outfit) => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => OutfitPreviewScreen(
                      outfitId: outfit.id,
                      initialOutfit: outfit,
                    ),
                  ),
                );
                final outfit = snapshot.data;
                if (outfit == null)
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('${row['title']}'),
                    subtitle: Text(
                      snapshot.connectionState == ConnectionState.waiting
                          ? 'Loading outfit…'
                          : 'This listing is currently unavailable.',
                    ),
                  );
                return Wrap(
                  spacing: 14,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    OutfitCard(
                      outfit: outfit,
                      width: 165,
                      onTap: () => open(outfit),
                    ),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 260),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${row['reason']}'),
                          if (fit.isNotEmpty)
                            Text(
                              fit.entries
                                  .map(
                                    (entry) => '${entry.key} · ${entry.value}',
                                  )
                                  .join('\n'),
                            ),
                          if (outfit.fabricStretch?.isNotEmpty == true)
                            Text('Stretch · ${outfit.fabricStretch}'),
                          if (outfit.alterationPolicy?.isNotEmpty == true)
                            Text('Alterations · ${outfit.alterationPolicy}'),
                          TextButton(
                            onPressed: () => open(outfit),
                            child: const Text('View Outfit'),
                          ),
                          if (individual)
                            TextButton.icon(
                              onPressed: () => _saveLook([row]),
                              icon: const Icon(Icons.bookmark_add_outlined),
                              label: const Text('Save look'),
                            ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _bookingSummary(GulData data) => MehruCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${data['title']} · ${data['status']}',
          style: MehruTypography.titleMedium(),
        ),
        Text('Collection · ${data['collection']}'),
        Text('Return · ${data['return']}'),
        Text('Rental · ${pkr(data['rental'] as int)}'),
        Text('Refundable deposit · ${pkr(data['deposit'] as int)}'),
        Text(
          'Mehru · ${pkr(data['commission'] as int)} · ${data['commissionStatus']}',
        ),
        Text(
          'Lender · ${pkr(data['lenderAmount'] as int)} · ${data['lenderStatus']}',
        ),
        if (data['commissionReason'] case final String reason)
          Text('Mehru rejection reason · $reason'),
        if (data['lenderReason'] case final String reason)
          Text('Lender rejection reason · $reason'),
        if (data['hasSettlement'] == true) ...[
          Text('Agreed charges · ${pkr(data['charges'] as int)}'),
          Text('Deposit deduction · ${pkr(data['deduction'] as int)}'),
          Text('Refund · ${pkr(data['refund'] as int)}'),
          Text('Outstanding · ${pkr(data['outstanding'] as int)}'),
        ],
        if (data['agreement'] case final Map agreement)
          ExpansionTile(
            title: const Text('Rental agreement'),
            children: [
              for (final key in [
                'pickup',
                'cleaning',
                'alterations',
                'lateReturn',
                'damage',
                'missingAccessories',
                'cancellation',
                'generalTerms',
              ])
                if (agreement[key] case final String value
                    when value.isNotEmpty)
                  ListTile(title: Text(value)),
            ],
          ),
        TextButton(
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) =>
                  RentalDetailsScreen(id: data['id'] as String, lender: false),
            ),
          ),
          child: const Text('Open rental'),
        ),
      ],
    ),
  );

  Widget _turn(GulData turn) {
    final user = turn['role'] == 'user';
    final cards = _maps(turn['cards']);
    final plan = turn['plan'] == true;
    final rent = cards.fold<int>(
      0,
      (sum, item) => sum + (item['rental'] as int),
    );
    final deposit = cards.fold<int>(
      0,
      (sum, item) => sum + (item['deposit'] as int),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: user ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 620),
            margin: const EdgeInsets.symmetric(vertical: 8),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: user ? MehruColors.blush : MehruColors.surfaceWarm,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: MehruColors.beige),
            ),
            child: SelectableText(
              '${turn['text']}${turn['photoUsed'] == true ? '\nStyling photo used' : ''}',
            ),
          ),
        ),
        if (turn['booking'] case final Map booking)
          _bookingSummary(GulData.from(booking)),
        for (final row in cards)
          _recommendation(row, individual: !plan, archived: true),
        if (plan && cards.isNotEmpty) ...[
          Text(
            'Combined rental · ${pkr(rent)}',
            style: MehruTypography.titleMedium(),
          ),
          Text('Refundable deposits · ${pkr(deposit)}'),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => _saveLook(cards),
              icon: const Icon(Icons.bookmark_add_outlined),
              label: const Text('Save event looks'),
            ),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final first = auth.userProfile?.fullName
        .trim()
        .split(RegExp(r'\s+'))
        .firstOrNull;
    final verified = auth.firebaseUser?.emailVerified == true;
    final profile = context.watch<ProfileProvider>();
    return Scaffold(
      backgroundColor: MehruColors.ivory,
      appBar: AppBar(
        title: const Text('Meet Gul'),
        actions: [
          IconButton(
            tooltip: 'New conversation',
            onPressed: !_thinking && verified ? _newConversation : null,
            icon: const Icon(Icons.edit_note),
          ),
          PopupMenuButton<String>(
            enabled: !_thinking && verified,
            onSelected: (item) => _openLibrary(looks: item == 'looks'),
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'history',
                child: Text('Conversation history'),
              ),
              PopupMenuItem(value: 'looks', child: Text('Saved looks')),
            ],
          ),
        ],
      ),
      body: verified
          ? Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: SafeArea(
                  child: Column(
                    children: [
                      Expanded(
                        child: ListView(
                          controller: _scroll,
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                          children: [
                            if (_turns.isEmpty) ...[
                              _GulMascot(thinking: _thinking),
                              Text(
                                'Your AI Stylist',
                                textAlign: TextAlign.center,
                                style: MehruTypography.headlineMedium(),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Hello${first?.isNotEmpty == true ? ', $first' : ''}. What are you dressing for?',
                                textAlign: TextAlign.center,
                                style: MehruTypography.bodyMedium(),
                              ),
                              const SizedBox(height: 16),
                              Wrap(
                                alignment: WrapAlignment.center,
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  for (final prompt in [
                                    'Find a Mehndi look',
                                    'Plan Barat and Walima looks',
                                    'Style my jewellery',
                                    'Help me understand my rental',
                                  ])
                                    ActionChip(
                                      label: Text(prompt),
                                      onPressed: _thinking
                                          ? null
                                          : () {
                                              if (prompt ==
                                                  'Help me understand my rental') {
                                                _chooseRental();
                                              } else if (prompt ==
                                                  'Style my jewellery') {
                                                _draft.text = 'Help me style this jewellery.';
                                                _pickPhoto();
                                              } else {
                                                _draft.text = prompt;
                                              }
                                            },
                                    ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Text(
                                profile.stylePreferences?.gulConsent == true
                                    ? 'Uses your saved style profile and measurements with your permission.'
                                    : 'You can enable personal styling in your style preferences.',
                                textAlign: TextAlign.center,
                                style: MehruTypography.bodySmall(),
                              ),
                            ],
                            for (final turn in _turns) _turn(turn),
                            if (_thinking && _turns.isNotEmpty)
                              const LinearProgressIndicator(),
                            if (_error != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Text(
                                  _error!,
                                  style: const TextStyle(
                                    color: MehruColors.error,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (_booking != null)
                        ListTile(
                          dense: true,
                          leading: const Icon(Icons.event_note_outlined),
                          title: Text(_booking!.title),
                          subtitle: _replacement
                              ? const Text(
                                  'Finding replacements for the original dates',
                                )
                              : null,
                          trailing: Wrap(
                            children: [
                              if (!_replacement &&
                                  [
                                    RentalStatus.cancelled,
                                    RentalStatus.rejected,
                                    RentalStatus.expired,
                                  ].contains(_booking!.status))
                                TextButton(
                                  onPressed: _thinking
                                      ? null
                                      : () => setState(() {
                                          _replacement = true;
                                          _draft.text = 'Find a replacement for this event using the original dates and budget.';
                                        }),
                                  child: const Text('Find replacement'),
                                ),
                              IconButton(
                                tooltip: 'Remove selected rental',
                                icon: const Icon(Icons.close),
                                onPressed: _thinking
                                    ? null
                                    : () => setState(() {
                                        _booking = null;
                                        _replacement = false;
                                      }),
                              ),
                            ],
                          ),
                        ),
                      if (_photo case final Uint8List photo)
                        ListTile(
                          dense: true,
                          leading: Image.memory(photo, width: 50),
                          title: const Text('Styling photograph'),
                          trailing: IconButton(
                            tooltip: 'Remove photograph',
                            icon: const Icon(Icons.close),
                            onPressed: _thinking
                                ? null
                                : () => setState(() => _photo = null),
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(8, 4, 8, 10),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            IconButton(
                              tooltip: 'Choose a rental',
                              onPressed: _thinking ? null : _chooseRental,
                              icon: const Icon(Icons.event_note_outlined),
                            ),
                            IconButton(
                              tooltip: 'Attach a styling photograph',
                              onPressed: _thinking ? null : _pickPhoto,
                              icon: const Icon(
                                Icons.add_photo_alternate_outlined,
                              ),
                            ),
                            Expanded(
                              child: TextField(
                                controller: _draft,
                                minLines: 1,
                                maxLines: 4,
                                maxLength: 1500,
                                readOnly: _thinking,
                                keyboardType: TextInputType.multiline,
                                decoration: const InputDecoration(
                                  hintText: 'Ask Gul',
                                  counterText: '',
                                ),
                              ),
                            ),
                            IconButton.filled(
                              tooltip: 'Send to Gul',
                              onPressed: _thinking ? null : _ask,
                              icon: const Icon(Icons.arrow_upward_rounded),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            )
          : const Center(child: Text('Verify your email to use Gul.')),
    );
  }
}

class _GulMascot extends StatefulWidget {
  const _GulMascot({required this.thinking});
  final bool thinking;
  @override
  State<_GulMascot> createState() => _GulMascotState();
}

class _GulMascotState extends State<_GulMascot> with TickerProviderStateMixin {
  late final _float = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2100),
  )..repeat(reverse: true);
  late final _greeting = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 760),
  )..forward();

  @override
  void dispose() {
    _float.dispose();
    _greeting.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: widget.thinking ? 'Gul is thinking' : 'Gul, the flower mascot',
    child: AnimatedBuilder(
      animation: Listenable.merge([_float, _greeting]),
      child: ClipOval(
        child: Image.asset(
          'assets/gul.png',
          width: 146,
          height: 152,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => const Icon(
            Icons.local_florist,
            color: MehruColors.rose,
            size: 120,
          ),
        ),
      ),
      builder: (context, child) {
        final reduce = MediaQuery.disableAnimationsOf(context);
        final lift = reduce
            ? 0.0
            : Curves.easeInOut.transform(_float.value) * 7;
        final scale = reduce
            ? 1.0
            : 0.88 + 0.12 * Curves.easeOutBack.transform(_greeting.value);
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 19),
          child: Column(
            children: [
              Transform.translate(
                offset: Offset(0, -lift),
                child: Transform.scale(
                  scale: widget.thinking && !reduce
                      ? scale + _float.value * 0.035
                      : scale,
                  child: child,
                ),
              ),
              if (widget.thinking) const Text('Gul is thinking…'),
            ],
          ),
        );
      },
    ),
  );
}
