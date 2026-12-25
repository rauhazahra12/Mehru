import 'dart:async';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../ai/mehr_repository.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/mehru_colors.dart';
import '../../core/theme/mehru_typography.dart';
import '../../models/lender_profile.dart';
import '../../models/rental_booking.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/agent_mascot.dart';
import '../../widgets/mehru_card.dart';
import '../../widgets/rental_ui.dart';
import '../chats/chat_screens.dart';
import '../lender/outfit_editor_screen.dart';
import '../marketplace/outfit_preview_screen.dart';
import '../rentals/payment_screens.dart' show pickPrivatePhoto;
import '../rentals/rental_screens.dart';
import '../support/help_centre_screen.dart';

class MehrScreen extends StatefulWidget {
  const MehrScreen({super.key, required this.lender});
  final LenderProfile lender;

  @override
  State<MehrScreen> createState() => _MehrScreenState();
}

class _MehrScreenState extends State<MehrScreen> {
  late final _repo = MehrRepository(widget.lender);
  late final _bookings = _repo.recentBookings();
  late final _history = _repo.history
      .orderBy('updatedAt', descending: true)
      .snapshots();
  final _prompt = TextEditingController();
  final _turns = <MehrData>[];
  final _answers = <int, MehrAnswer>{};
  final _draftImages = <int, Uint8List>{};
  String? _thread, _error;
  RentalBooking? _booking;
  Uint8List? _image;
  bool _busy = false;
  int _beforeIndex = 0, _afterIndex = 0;

  @override
  void dispose() {
    _prompt.dispose();
    super.dispose();
  }

  void _start({String? id, Iterable<MehrData> turns = const []}) {
    _prompt.clear();
    setState(() {
      _thread = id;
      _turns
        ..clear()
        ..addAll(turns);
      _answers.clear();
      _draftImages.clear();
      _image = null;
      _error = null;
      _booking = null;
      _beforeIndex = 0;
      _afterIndex = 0;
    });
  }

  Future<void> _pick() async {
    try {
      final photo = await pickPrivatePhoto();
      if (mounted && photo != null) setState(() => _image = photo);
    } catch (error) {
      if (mounted) {
        showMessage(
          context,
          actionError(error, 'Could not open the photograph.'),
        );
      }
    }
  }

  Future<void> _run(
    String text,
    Future<MehrAnswer> Function() operation, {
    Uint8List? image,
  }) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await operation();
      if (!mounted) return;
      setState(() {
        _turns.add({'role': 'lender', 'text': MehrRepository.safeText(text)});
        _turns.add({
          'role': 'mehr',
          'text': MehrRepository.safeText(result.text, 1800),
          'details': result.details
              .where((line) => !line.contains('recorded reference'))
              .take(16)
              .map((line) => MehrRepository.safeText(line, 600))
              .toList(),
          if (result.message != null)
            'draft': MehrRepository.safeText(result.message!, 1500),
        });
        final index = _turns.length - 1;
        _answers[index] = result;
        if (image != null && result.listing != null) {
          _draftImages[index] = image;
        }
        _prompt.clear();
        _image = null;
      });
      try {
        _thread ??= _repo.history.doc().id;
        await _repo.save(_thread!, _turns);
      } catch (_) {
        if (mounted) {
          setState(
            () => _error =
                'The answer is open here. Private history could not be saved.',
          );
        }
      }
    } on TimeoutException {
      if (mounted) {
        setState(
          () => _error = 'The request timed out. Try again when your connection is available.',
        );
      }
    } on FirebaseException catch (error) {
      if (!mounted) return;
      setState(
        () => _error = switch (error.code) {
          'permission-denied' => 'Mehr could not access the record. Check your session and Firestore rules.',
          'failed-precondition' => 'Mehr could not load the records. Check the Firestore indexes and Gemini setup.',
          'resource-exhausted' || 'quota-exceeded' =>
            'The request limit was reached. Try Mehr again later.',
          _ => 'Mehr could not connect. Check your connection and try again.',
        },
      );
    } on StateError catch (error) {
      if (mounted) setState(() => _error = error.message.toString());
    } catch (error) {
      if (!mounted) return;
      final diagnostic = error.toString().toLowerCase();
      setState(
        () =>
            _error = diagnostic.contains('quota') || diagnostic.contains('429')
            ? 'Gemini has reached its request limit. Try again later.'
            : 'Mehr could not complete the request. Check your connection and Gemini configuration.',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _send({String? topic, String? suggestion}) {
    final image = topic == null ? _image : null;
    final text = suggestion ?? _prompt.text.trim();
    if (text.isEmpty && image == null) return;
    final previous =
        _turns.reversed
                .where((turn) => turn['role'] == 'lender')
                .firstOrNull?['text']
            as String?;
    _run(
      image == null ? text : 'Prepare a listing from my garment photograph',
      () => _repo.answer(
        prompt: text,
        bookingId: _booking?.id,
        image: image,
        topic: topic,
        followUp: previous,
      ),
      image: image,
    );
  }

  Future<void> _compare() async {
    final booking = _booking;
    if (booking == null) return;
    final confirmed = await confirmAction(
      context,
      'Compare condition photographs?',
      'The two selected private garment photos will be sent to Gemini. Review the original photos in Rental Details and continue only if both show the garment without payment or personal information.',
    );
    if (!mounted || !confirmed) return;
    await _run(
      'Compare the selected collection and return photographs',
      () => _repo.compare(
        booking.id,
        beforeIndex: _beforeIndex,
        afterIndex: _afterIndex,
      ),
    );
  }

  Future<void> _reviewListing(MehrData listing, Uint8List image) async {
    final edited = await Navigator.push<MehrData>(
      context,
      MaterialPageRoute(builder: (_) => _ListingReview(listing: listing)),
    );
    if (!mounted || edited == null) return;
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => OutfitEditorScreen(
          lender: widget.lender,
          mehrDraft: edited,
          mehrPhoto: image,
        ),
      ),
    );
  }

  Future<void> _editMessage(String message, RentalBooking b) async {
    final id = b.data['conversationId'];
    if (id is! String || id.isEmpty) return;
    final draft = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => _MessageReview(message: message)),
    );
    if (!mounted || draft == null) return;
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) =>
            ConversationScreen(id: id, bookingId: b.id, initialDraft: draft),
      ),
    );
  }

  Widget _answer(MehrAnswer answer, int index) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final line in answer.details)
        Padding(
          padding: const EdgeInsets.only(top: 7),
          child: SelectableText(line),
        ),
      if (answer.message != null) ...[
        const Divider(),
        SelectableText(answer.message!),
        if (answer.bookings.isNotEmpty)
          Wrap(
            children: [
              TextButton(
                onPressed: () =>
                    _editMessage(answer.message!, answer.bookings.first),
                child: const Text('Edit draft'),
              ),
              if (answer.bookings.first.data['conversationId']
                  case final String id)
                TextButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => ConversationScreen(
                        id: id,
                        bookingId: answer.bookings.first.id,
                      ),
                    ),
                  ),
                  child: const Text('Open conversation'),
                ),
            ],
          ),
      ],
      if (answer.listing != null && _draftImages[index] != null) ...[
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Image.memory(
            _draftImages[index]!,
            width: 50,
            fit: BoxFit.cover,
          ),
          title: Text(answer.listing!['title'] as String),
          subtitle: Text(
            answer.listing!['description'] as String,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        OutlinedButton(
          onPressed: () =>
              _reviewListing(answer.listing!, _draftImages[index]!),
          child: const Text('Review listing draft'),
        ),
      ],
      for (final outfit in answer.outfits)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: OutfitThumbnail(outfit.primaryImageUrl),
          title: Text(outfit.title.isEmpty ? 'Untitled outfit' : outfit.title),
          subtitle: Text(
            '${outfit.status.label} · ${pkr(outfit.rentalPricePkr)}',
          ),
          onTap: outfit.lenderId == widget.lender.uid
              ? () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => OutfitEditorScreen(
                      lender: widget.lender,
                      outfit: outfit,
                    ),
                  ),
                )
              : () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => OutfitPreviewScreen(
                      outfitId: outfit.id,
                      initialOutfit: outfit,
                    ),
                  ),
                ),
        ),
      for (final booking in answer.bookings)
        RentalCard(booking: booking, lender: true),
    ],
  );

  Future<void> _openHistory() async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (sheet) => SafeArea(
        child: StreamBuilder<QuerySnapshot<MehrData>>(
          stream: _history,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const Center(
                child: Text('Private history is unavailable.'),
              );
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.data!.docs.isEmpty) {
              return const Center(child: Text('No saved Mehr conversations.'));
            }
            return ListView(
              children: [
                for (final doc in snapshot.data!.docs)
                  ListTile(
                    title: Text(doc['title'] as String),
                    onTap: () {
                      _start(
                        id: doc.id,
                        turns: (doc['turns'] as List).whereType<Map>().map(
                          (value) => Map<String, dynamic>.from(value),
                        ),
                      );
                      Navigator.pop(sheet);
                    },
                    trailing: IconButton(
                      tooltip: 'Delete conversation',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () async {
                        if (!await confirmAction(
                          context,
                          'Delete this conversation?',
                          'This removes it from your private history.',
                        )) {
                          return;
                        }
                        try {
                          await doc.reference.delete();
                          if (mounted && _thread == doc.id) _start();
                        } catch (_) {
                          if (mounted) {
                            showMessage(
                              // ignore: use_build_context_synchronously
                              context,
                              'Could not delete the conversation.',
                            );
                          }
                        }
                      },
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final name = context
        .watch<AuthProvider>()
        .userProfile
        ?.fullName
        .trim()
        .split(RegExp(r'\s+'))
        .firstOrNull;
    return Scaffold(
      backgroundColor: MehruColors.ivory,
      appBar: AppBar(
        title: const Text('Meet Mehr'),
        actions: [
          IconButton(
            tooltip: 'Conversation history',
            onPressed: _busy ? null : _openHistory,
            icon: const Icon(Icons.history),
          ),
          IconButton(
            tooltip: 'New conversation',
            onPressed: _busy ? null : () => _start(),
            icon: const Icon(Icons.add_comment_outlined),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                MehruCard(
                  backgroundColor: MehruColors.blushLight,
                  child: Column(
                    children: [
                      AgentMascot(
                        thinking: _busy,
                        name: 'Mehr',
                        asset: 'assets/mehr.png',
                      ),
                      Text(
                        'Your AI Business Assistant',
                        style: MehruTypography.headlineMedium(
                          color: MehruColors.wine,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Hello, ${name?.isNotEmpty == true ? name : widget.lender.storefrontName}. How can I help with your storefront?',
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final entry in const {
                      'inventory': 'Show my inventory',
                      'deals': 'Deals to confirm',
                      'schedule': 'Check my rental schedule',
                      'earnings': 'This month’s earnings',
                      'demand': 'Shared outfit requests',
                    }.entries)
                      ActionChip(
                        label: Text(entry.value),
                        onPressed: _busy
                            ? null
                            : () => _send(
                                topic: entry.key,
                                suggestion: entry.value,
                              ),
                      ),
                    ActionChip(
                      label: const Text('Compare rental prices'),
                      onPressed: _busy
                          ? null
                          : () {
                              _prompt.text =
                                  'Compare ${AppConstants.browseCategories.first} prices in my city';
                            },
                    ),
                  ],
                ),
                FutureBuilder<List<RentalBooking>>(
                  future: _bookings,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return const Text(
                        'Could not load rentals for selection.',
                      );
                    }
                    final bookings = snapshot.data?.take(40).toList() ?? [];
                    if (bookings.isEmpty) return const SizedBox.shrink();
                    return DropdownButton<RentalBooking>(
                      isExpanded: true,
                      value: _booking,
                      hint: const Text(
                        'Choose a rental for booking assistance',
                      ),
                      items: [
                        for (final b in bookings)
                          DropdownMenuItem(
                            value: b,
                            child: Text(
                              '${b.title} · ${RentalDate.label(b.period.start)}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: _busy
                          ? null
                          : (value) => setState(() {
                              _booking = value;
                              _beforeIndex = 0;
                              _afterIndex = 0;
                            }),
                    );
                  },
                ),
                if (_booking case final RentalBooking booking) ...[
                  Wrap(
                    spacing: 8,
                    children: [
                      TextButton(
                        onPressed: _busy
                            ? null
                            : () => _send(
                                topic: 'payment',
                                suggestion:
                                    'Show payment, payout and settlement',
                              ),
                        child: const Text('Payment and settlement'),
                      ),
                      TextButton(
                        onPressed: _busy
                            ? null
                            : () => _send(
                                topic: 'trust',
                                suggestion: 'Show customer rental history',
                              ),
                        child: const Text('Customer history'),
                      ),
                      TextButton(
                        onPressed: _busy
                            ? null
                            : () {
                                _prompt.text =
                                    'Draft a return reminder for this booking';
                              },
                        child: const Text('Draft a message'),
                      ),
                      TextButton(
                        onPressed: _busy
                            ? null
                            : () => openSafetyPage(
                                context,
                                ContactSupportScreen(
                                  bookingId: booking.id,
                                  payout: true,
                                ),
                              ),
                        child: const Text('Draft payout support email'),
                      ),
                      IconButton(
                        tooltip: 'Clear rental selection',
                        onPressed: _busy
                            ? null
                            : () => setState(() => _booking = null),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  _conditionControls(booking),
                ],
                for (var i = 0; i < _turns.length; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: MehruCard(
                      backgroundColor: _turns[i]['role'] == 'lender'
                          ? MehruColors.blushLight
                          : MehruColors.surfaceWarm,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SelectableText(_turns[i]['text'] as String),
                          if (_answers[i] case final MehrAnswer answer)
                            _answer(answer, i)
                          else ...[
                            for (final line
                                in (_turns[i]['details'] as List? ?? const [])
                                    .whereType<String>())
                              Padding(
                                padding: const EdgeInsets.only(top: 7),
                                child: SelectableText(line),
                              ),
                            if (_turns[i]['draft'] case final String draft)
                              Padding(
                                padding: const EdgeInsets.only(top: 7),
                                child: SelectableText(draft),
                              ),
                          ],
                        ],
                      ),
                    ),
                  ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(_error!),
                  ),
                if (_image case final Uint8List image)
                  ListTile(
                    leading: Image.memory(image, width: 50),
                    title: const Text('Garment photograph for Gemini'),
                    trailing: IconButton(
                      tooltip: 'Remove photograph',
                      onPressed: _busy
                          ? null
                          : () => setState(() => _image = null),
                      icon: const Icon(Icons.close),
                    ),
                  ),
                TextField(
                  controller: _prompt,
                  maxLength: 900,
                  maxLines: 3,
                  minLines: 1,
                  enabled: !_busy,
                  decoration: InputDecoration(
                    hintText: 'Ask Mehr about your business',
                    prefixIcon: IconButton(
                      tooltip: 'Attach garment photo',
                      onPressed: _busy ? null : _pick,
                      icon: const Icon(Icons.add_photo_alternate_outlined),
                    ),
                    suffixIcon: IconButton(
                      tooltip: 'Ask Mehr',
                      onPressed: _busy ? null : () => _send(),
                      icon: const Icon(Icons.send_outlined),
                    ),
                  ),
                ),
                const Text(
                  'Keep wallet numbers, payment proofs and transfer references out of AI chat.',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _conditionControls(RentalBooking b) {
    final before = _repo.evidenceIds(b, returning: false);
    final after = _repo.evidenceIds(b, returning: true);
    if (before.isEmpty || after.isEmpty) return const SizedBox.shrink();
    return ExpansionTile(
      title: const Text('Compare recorded condition photographs'),
      children: [
        for (final returning in [false, true])
          DropdownButton<int>(
            value: returning ? _afterIndex : _beforeIndex,
            isExpanded: true,
            items: [
              for (
                var i = 0;
                i < (returning ? after.length : before.length);
                i++
              )
                DropdownMenuItem(
                  value: i,
                  child: Text(
                    '${returning ? 'Return' : 'Collection'} photo ${i + 1}',
                  ),
                ),
            ],
            onChanged: _busy
                ? null
                : (i) => setState(() {
                    if (returning) {
                      _afterIndex = i!;
                    } else {
                      _beforeIndex = i!;
                    }
                  }),
          ),
        TextButton(
          onPressed: _busy ? null : _compare,
          child: const Text('Compare using Mehr'),
        ),
      ],
    );
  }
}

class _ListingReview extends StatefulWidget {
  const _ListingReview({required this.listing});
  final MehrData listing;
  @override
  State<_ListingReview> createState() => _ListingReviewState();
}

class _ListingReviewState extends State<_ListingReview> {
  static const _fields = {
    'title': 'Title',
    'description': 'Description',
    'colors': 'Visible colours',
    'styleTags': 'Searchable style and pattern tags',
    'embellishment': 'Embellishment',
    'occasions': 'Suitable occasions',
  };
  late final _values = {
    for (final field in _fields.keys)
      field: TextEditingController(
        text: switch (widget.listing[field]) {
          final List values => values.join(', '),
          final String value => value,
          _ => '',
        },
      ),
  };
  late String? _category = widget.listing['category'] as String?;

  @override
  void dispose() {
    for (final controller in _values.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Review listing draft')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text(
          'Confirm the garment’s measurements, fabric, condition, brand and price in the listing before publishing.',
        ),
        DropdownButtonFormField<String>(
          initialValue: _category,
          decoration: const InputDecoration(labelText: 'Category'),
          items: [
            for (final category in AppConstants.browseCategories)
              DropdownMenuItem(value: category, child: Text(category)),
          ],
          onChanged: (value) => _category = value,
        ),
        for (final entry in _fields.entries)
          TextField(
            controller: _values[entry.key],
            maxLines: entry.key == 'description' ? 5 : 1,
            decoration: InputDecoration(labelText: entry.value),
          ),
        FilledButton(
          onPressed: () => Navigator.pop(context, <String, dynamic>{
            'category': _category,
            for (final entry in _values.entries)
              entry.key:
                  ['colors', 'styleTags', 'occasions'].contains(entry.key)
                  ? entry.value.text
                        .split(',')
                        .map((s) => s.trim())
                        .where((s) => s.isNotEmpty)
                        .toList()
                  : entry.value.text.trim(),
          }),
          child: const Text('Continue to Add Outfit'),
        ),
      ],
    ),
  );
}

class _MessageReview extends StatefulWidget {
  const _MessageReview({required this.message});
  final String message;
  @override
  State<_MessageReview> createState() => _MessageReviewState();
}

class _MessageReviewState extends State<_MessageReview> {
  late final _draft = TextEditingController(text: widget.message);

  @override
  void dispose() {
    _draft.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Edit draft')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        TextField(controller: _draft, maxLength: 2000, maxLines: 8),
        FilledButton(
          onPressed: () => Navigator.pop(context, _draft.text),
          child: const Text('Open conversation with draft'),
        ),
      ],
    ),
  );
}
