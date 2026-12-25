import 'dart:collection';
import 'dart:typed_data';

import '../../repositories/safety_repository.dart';
import '../support/help_centre_screen.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/theme/mehru_colors.dart';
import '../../providers/auth_provider.dart';
import '../../providers/marketplace_provider.dart';
import '../../repositories/chat_repository.dart';
import '../../repositories/rental_repository.dart';
import '../../repositories/catalogue_repository.dart';
import '../../services/catalogue_service.dart';
import '../../models/outfit.dart';
import '../../models/account_mode.dart';
import '../../models/rental_booking.dart';
import '../rentals/rental_request_screen.dart';
import '../../widgets/mehru_avatar.dart';
import '../../widgets/rental_ui.dart';
import '../marketplace/outfit_preview_screen.dart';
import '../notifications/notification_screen.dart';
import '../rentals/payment_screens.dart';
import '../rentals/demo_checkout_screen.dart';
import '../rentals/rental_screens.dart';

Future<void> openLenderConversation(
  BuildContext context,
  String lenderId, {
  String? outfitId,
  String? bookingId,
  String? initialDraft,
}) async {
  try {
    final id = await ChatRepository().start(lenderId);
    if (context.mounted) {
      await Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => ConversationScreen(
            id: id,
            outfitId: outfitId,
            bookingId: bookingId,
            initialDraft: initialDraft,
          ),
        ),
      );
    }
  } catch (e) {
    if (context.mounted) {
      showMessage(context, actionError(e, 'Could not open this conversation.'));
    }
  }
}

class ChatInboxScreen extends StatefulWidget {
  const ChatInboxScreen({super.key});
  @override
  State<ChatInboxScreen> createState() => _ChatInboxScreenState();
}

class _ChatInboxScreenState extends State<ChatInboxScreen> {
  final _repository = ChatRepository();
  late var _inbox = _repository.inbox();
  String _search = '';

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Chats'),
      actions: const [NotificationBell()],
    ),
    body: context.watch<AuthProvider>().firebaseUser?.emailVerified != true
        ? const Center(child: Text('Verify your email to use Chats.'))
        : StreamBuilder<QuerySnapshot<ChatData>>(
            stream: _inbox,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(
                  child: LoadFailure(
                    'Could not load Chats.',
                    () => setState(() => _inbox = _repository.inbox()),
                  ),
                );
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final uid = _repository.uid;
              final auth = context.watch<AuthProvider>();
              final starters = <String, Outfit>{};
              if (_search.isEmpty &&
                  auth.userProfile?.activeMode.value == 'customer') {
                final connected = snapshot.data!.docs
                    .map((row) => row.data()['lenderId'])
                    .toSet();
                for (final outfit
                    in context.watch<MarketplaceProvider>().recentlyAdded) {
                  if (outfit.canOpenDemoCheckout &&
                      outfit.lenderId != uid &&
                      !connected.contains(outfit.lenderId)) {
                    starters.putIfAbsent(outfit.lenderId, () => outfit);
                  }
                }
              }
              final rows =
                  snapshot.data!.docs.where((doc) {
                    final data = doc.data();
                    final name = _other(data, uid);
                    return '$name ${data['latestText'] ?? ''}'
                        .toLowerCase()
                        .contains(_search);
                  }).toList()..sort((a, b) {
                    final left = a.data()['updatedAt'] as Timestamp?;
                    final right = b.data()['updatedAt'] as Timestamp?;
                    return (right?.millisecondsSinceEpoch ?? 0).compareTo(
                      left?.millisecondsSinceEpoch ?? 0,
                    );
                  });
              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: TextField(
                      onChanged: (value) =>
                          setState(() => _search = value.trim().toLowerCase()),
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.search),
                        labelText: 'Search conversations',
                      ),
                    ),
                  ),
                  if (rows.isEmpty && starters.isEmpty)
                    Expanded(
                      child: Center(
                        child: Text(
                          _search.isEmpty
                              ? 'No conversations yet. Start one from an outfit or storefront.'
                              : 'No conversations match your search.',
                        ),
                      ),
                    ),
                  if (rows.isNotEmpty || starters.isNotEmpty)
                    Expanded(
                      child: ListView.builder(
                        itemCount:
                            rows.length +
                            (starters.isEmpty ? 0 : starters.length + 1),
                        itemBuilder: (context, index) {
                          if (index == rows.length) {
                            return const ListTile(
                              title: Text('Start a conversation'),
                            );
                          }
                          if (index > rows.length) {
                            final outfit = starters.values.elementAt(
                              index - rows.length - 1,
                            );
                            return ListTile(
                              leading: OutfitThumbnail(outfit.primaryImageUrl),
                              title: Text(outfit.lenderName ?? outfit.title),
                              subtitle: Text(outfit.title),
                              trailing: const Icon(Icons.chat_bubble_outline),
                              onTap: () => openLenderConversation(
                                context,
                                outfit.lenderId,
                                outfitId: outfit.id,
                              ),
                            );
                          }
                          final row = rows[index];
                          final data = row.data();
                          final name = _other(data, uid);
                          final unread = ChatRepository.unread(data, uid);
                          final at = (data['updatedAt'] as Timestamp?)
                              ?.toDate();
                          return ListTile(
                            leading: MehruAvatar(
                              name: name,
                              imageUrl: _avatar(data, uid),
                              radius: 22,
                            ),
                            title: Text(
                              name,
                              style: TextStyle(
                                fontWeight: unread > 0
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                            subtitle: Text(
                              data['latestText'] as String? ??
                                  'Start the conversation',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: unread > 0
                                ? Badge(label: Text('$unread'))
                                : at == null
                                ? null
                                : Text(DateFormat('d MMM').format(at)),
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute<void>(
                                builder: (_) => ConversationScreen(id: row.id),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                ],
              );
            },
          ),
  );
}

String _other(ChatData data, String uid) =>
    data[uid == data['customerId'] ? 'lenderName' : 'customerName'] as String;
String? _avatar(ChatData data, String uid) =>
    uid == data['customerId'] ? data['lenderAvatar'] as String? : null;

class ConversationScreen extends StatefulWidget {
  const ConversationScreen({
    super.key,
    required this.id,
    this.outfitId,
    this.bookingId,
    this.initialDraft,
  });
  final String id;
  final String? outfitId, bookingId, initialDraft;
  @override
  State<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends State<ConversationScreen> {
  final _repository = ChatRepository();
  late final _draft = TextEditingController(text: widget.initialDraft);
  final _safety = SafetyRepository();
  Stream<bool>? _ownBlock, _incomingBlock;
  final _focus = FocusNode();
  final _scroll = ScrollController();
  late final _chat = _repository.conversation(widget.id);
  final _rentals = RentalRepository();
  Stream<List<RentalBooking>>? _deals;
  String? _latestOutfit, _latestBooking;
  bool _openingDeal = false;
  int _limit = 40;
  late var _messages = _repository.messages(widget.id, _limit);
  var _seen = 0;
  bool _sending = false;
  bool _references = true;
  Uint8List? _image;

  @override
  void dispose() {
    _draft.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    try {
      final bytes = await pickPrivatePhoto(maxSizeMb: 6);
      if (mounted && bytes != null) setState(() => _image = bytes);
    } catch (e) {
      if (mounted) {
        showMessage(context, actionError(e, 'Could not select a photograph.'));
      }
    }
  }

  Future<void> _send() async {
    final text = _draft.text.trim();
    if (_sending || (text.isEmpty && _image == null)) return;
    setState(() => _sending = true);
    try {
      final warning = ChatSafety.needsWarning(text);
      if (warning) {
        final proceed = await showDialog<bool>(
          context: context,
          builder: (_) => const _SafetyWarning(),
        );
        if (proceed != true) {
          if (mounted) _focus.requestFocus();
          return;
        }
      }
      if (!mounted) return;
      final image = _image;
      await _repository.send(
        widget.id,
        text,
        acknowledged: warning,
        outfitId: _references ? widget.outfitId : null,
        bookingId: _references ? widget.bookingId : null,
        image: image,
      );
      if (!mounted) return;
      _draft.clear();
      setState(() {
        _image = null;
        _references = false;
      });
      if (_scroll.hasClients) {
        _scroll.animateTo(
          0,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    } catch (e) {
      if (mounted) {
        showMessage(
          context,
          actionError(e, 'Could not send. Your draft is still here.'),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _markRead(int count) {
    if (count <= _seen) return;
    _seen = count;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      try {
        await _repository.markRead(widget.id, count);
      } catch (_) {
        _seen = 0;
      }
    });
  }

  Future<void> _openDeal(String lenderId, RentalBooking? mostRecent) async {
    if (_openingDeal) return;
    setState(() => _openingDeal = true);
    try {
      final linkedId = widget.bookingId ?? _latestBooking;
      final linked = linkedId == null
          ? mostRecent
          : await _rentals.watchBooking(linkedId).first;
      if (!mounted) return;
      if (linked != null &&
          linked.customerId == _repository.uid &&
          linked.lenderId == lenderId &&
          ![
            RentalStatus.cancelled,
            RentalStatus.expired,
            RentalStatus.rejected,
            RentalStatus.completed,
          ].contains(linked.status)) {
        _openReference(booking: linked.id, lender: false);
        return;
      }
      final id = widget.outfitId ?? _latestOutfit ?? linked?.outfitId;
      Outfit? outfit;
      if (id != null) {
        try {
          outfit = await CatalogueRepository().fetchPublishedOutfitById(id);
        } on FirebaseException catch (e) {
          if (e.code != 'permission-denied') rethrow;
        }
      }
      if (!mounted) return;
      if (outfit == null || outfit.lenderId != lenderId) {
        outfit = await showModalBottomSheet<Outfit>(
          context: context,
          showDragHandle: true,
          isScrollControlled: true,
          builder: (_) => _DealOutfitPicker(lenderId: lenderId),
        );
      }
      if (!mounted || outfit == null) return;
      final selected = outfit;
      if (!selected.rentalEnabled && !selected.canOpenDemoCheckout) {
        showMessage(context, 'This outfit is unavailable for rental.');
        return;
      }
      await Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => selected.canOpenDemoCheckout
              ? DemoCheckoutScreen(outfit: selected)
              : RentalRequestScreen(
                  outfit: selected,
                  conversationId: widget.id,
                ),
        ),
      );
    } catch (e) {
      if (mounted) {
        showMessage(context, actionError(e, 'Could not open the deal.'));
      }
    } finally {
      if (mounted) setState(() => _openingDeal = false);
    }
  }

  void _openReference({String? outfit, String? booking, required bool lender}) {
    if (booking != null) {
      Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => RentalDetailsScreen(id: booking, lender: lender),
        ),
      );
    } else if (outfit != null) {
      Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => OutfitPreviewScreen(outfitId: outfit),
        ),
      );
    }
  }

  @override
  Widget build(
    BuildContext context,
  ) => StreamBuilder<DocumentSnapshot<ChatData>>(
    stream: _chat,
    builder: (context, snapshot) {
      final data = snapshot.data?.data();
      final uid = _repository.uid;
      final name = data == null ? 'Conversation' : _other(data, uid);
      final customer = uid == data?['customerId'];
      final profile = context.watch<AuthProvider>().userProfile;
      final lenderMode =
          profile?.lenderEnabled == true &&
          profile?.activeMode == AccountMode.lender;
      final showDealDone = customer && !lenderMode;
      if (data != null) {
        _deals ??= _rentals.watchConversationDeals(
          widget.id,
          uid,
          customer: customer,
        );
      }
      final other = data == null
          ? null
          : data[customer ? 'lenderId' : 'customerId'] as String;
      if (other != null) {
        _ownBlock ??= _safety.watchOwnBlock(other);
        _incomingBlock ??= _safety.watchIncomingBlock(other);
      }
      return StreamBuilder<bool>(
        stream: _ownBlock,
        builder: (context, ownBlock) => StreamBuilder<bool>(
          stream: _incomingBlock,
          builder: (context, incomingBlock) {
            final canInteract =
                ownBlock.data == false &&
                incomingBlock.data == false &&
                !ownBlock.hasError &&
                !incomingBlock.hasError;
            return Scaffold(
              appBar: AppBar(
                actions: [
                  if (other != null)
                    IconButton(
                      tooltip: 'Conversation safety',
                      icon: const Icon(Icons.shield_outlined),
                      onPressed: () => showModalBottomSheet<void>(
                        context: context,
                        builder: (sheet) => SafeArea(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              BlockAccountTile(id: other, name: name),
                              ListTile(
                                leading: const Icon(Icons.flag_outlined),
                                title: const Text('Report conversation'),
                                onTap: () {
                                  Navigator.pop(sheet);
                                  openSafetyPage(
                                    context,
                                    SafetyCaseForm(
                                      kind: 'conversation',
                                      reference: widget.id,
                                    ),
                                  );
                                },
                              ),
                              ListTile(
                                leading: const Icon(Icons.person_outline),
                                title: const Text('Report account'),
                                onTap: () {
                                  Navigator.pop(sheet);
                                  openSafetyPage(
                                    context,
                                    SafetyCaseForm(
                                      kind: 'account',
                                      reference: other,
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
                title: Row(
                  children: [
                    if (data != null) ...[
                      MehruAvatar(
                        name: name,
                        imageUrl: _avatar(data, uid),
                        radius: 16,
                      ),
                      const SizedBox(width: 10),
                    ],
                    Flexible(
                      child: Text(name, overflow: TextOverflow.ellipsis),
                    ),
                  ],
                ),
              ),
              body: snapshot.hasError
                  ? const Center(
                      child: Text('This conversation could not be opened.'),
                    )
                  : data == null
                  ? const Center(child: CircularProgressIndicator())
                  : SafeArea(
                      child: Column(
                        children: [
                          const ColoredBox(
                            color: MehruColors.blushLight,
                            child: ListTile(
                              dense: true,
                              leading: Icon(Icons.shield_outlined, size: 19),
                              title: Text(
                                'Pay through Mehru checkout. Keep wallet numbers, payment account details and receipts out of chat.',
                              ),
                            ),
                          ),
                          StreamBuilder<List<RentalBooking>>(
                            stream: _deals,
                            builder: (context, deals) {
                              final recent = deals.data?.firstOrNull;
                              return Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                                child: Row(
                                  children: [
                                    if (recent != null)
                                      Expanded(
                                        child: TextButton.icon(
                                          onPressed: () => _openReference(
                                            booking: recent.id,
                                            lender: !customer,
                                          ),
                                          icon: const Icon(
                                            Icons.event_note_outlined,
                                          ),
                                          label: Text(recent.statusLabel),
                                        ),
                                      )
                                    else
                                      const Spacer(),
                                    if (showDealDone && canInteract)
                                      FilledButton.icon(
                                        onPressed: _openingDeal
                                            ? null
                                            : () => _openDeal(
                                                data['lenderId'] as String,
                                                recent,
                                              ),
                                        icon: const Icon(
                                          Icons.handshake_outlined,
                                        ),
                                        label: const Text('Deal Done'),
                                      ),
                                  ],
                                ),
                              );
                            },
                          ),
                          Expanded(
                            child: StreamBuilder<QuerySnapshot<ChatData>>(
                              stream: _messages,
                              builder: (context, messages) {
                                if (messages.hasError) {
                                  return Center(
                                    child: LoadFailure(
                                      'Could not load messages.',
                                      () {
                                        setState(
                                          () => _messages = _repository
                                              .messages(widget.id, _limit),
                                        );
                                      },
                                    ),
                                  );
                                }
                                if (!messages.hasData) {
                                  return const Center(
                                    child: CircularProgressIndicator(),
                                  );
                                }
                                final rows = messages.data!.docs;
                                _latestOutfit = rows
                                    .map((row) => row.data()['outfitId'])
                                    .whereType<String>()
                                    .firstOrNull;
                                _latestBooking = rows
                                    .map((row) => row.data()['bookingId'])
                                    .whereType<String>()
                                    .firstOrNull;
                                if (rows.isEmpty) {
                                  return const Center(
                                    child: Text(
                                      'Say hello to start the conversation.',
                                    ),
                                  );
                                }
                                if (ModalRoute.of(context)?.isCurrent == true &&
                                    (!_scroll.hasClients ||
                                        _scroll.offset < 80)) {
                                  final incoming = rows
                                      .where(
                                        (doc) => doc.data()['senderId'] != uid,
                                      )
                                      .firstOrNull;
                                  if (incoming != null) {
                                    _markRead(
                                      incoming.data()['senderSequence'] as int,
                                    );
                                  }
                                }
                                final otherRead =
                                    data[customer
                                            ? 'lenderRead'
                                            : 'customerRead']
                                        as int;
                                return NotificationListener<ScrollNotification>(
                                  onNotification: (notification) {
                                    if (notification is ScrollEndNotification &&
                                        notification.metrics.pixels < 80) {
                                      final incoming = rows
                                          .where(
                                            (doc) =>
                                                doc.data()['senderId'] != uid,
                                          )
                                          .firstOrNull;
                                      if (incoming != null) {
                                        _markRead(
                                          incoming.data()['senderSequence']
                                              as int,
                                        );
                                      }
                                    }
                                    return false;
                                  },
                                  child: ListView.builder(
                                    controller: _scroll,
                                    reverse: true,
                                    padding: const EdgeInsets.all(14),
                                    itemCount:
                                        rows.length +
                                        (rows.length == _limit ? 1 : 0),
                                    itemBuilder: (context, index) {
                                      if (index == rows.length) {
                                        return TextButton(
                                          onPressed: () => setState(() {
                                            _limit += 40;
                                            _messages = _repository.messages(
                                              widget.id,
                                              _limit,
                                            );
                                          }),
                                          child: const Text(
                                            'Load earlier messages',
                                          ),
                                        );
                                      }
                                      final row = rows[index];
                                      final msg = row.data();
                                      final date = (msg['sentAt'] as Timestamp?)
                                          ?.toDate();
                                      final older = index + 1 < rows.length
                                          ? (rows[index + 1].data()['sentAt']
                                                    as Timestamp?)
                                                ?.toDate()
                                          : null;
                                      final own = msg['senderId'] == uid;
                                      return Column(
                                        children: [
                                          if (date != null &&
                                              (older == null ||
                                                  !DateUtils.isSameDay(
                                                    older,
                                                    date,
                                                  )))
                                            Padding(
                                              padding: const EdgeInsets.all(10),
                                              child: Text(
                                                DateFormat('EEE, d MMM')
                                                    .format(date),
                                              ),
                                            ),
                                          Align(
                                            alignment: own
                                                ? Alignment.centerRight
                                                : Alignment.centerLeft,
                                            child: Container(
                                              constraints: const BoxConstraints(
                                                maxWidth: 400,
                                              ),
                                              margin:
                                                  const EdgeInsets.symmetric(
                                                    vertical: 4,
                                                  ),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 14,
                                                    vertical: 10,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: own
                                                    ? MehruColors.blush
                                                    : MehruColors.surfaceWarm,
                                                border: Border.all(
                                                  color: MehruColors.beige,
                                                ),
                                                borderRadius:
                                                    BorderRadius.circular(18),
                                              ),
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  SelectableText(
                                                    msg['text'] as String,
                                                  ),
                                                  if (!own)
                                                    TextButton(
                                                      onPressed: () =>
                                                          openSafetyPage(
                                                            context,
                                                            SafetyCaseForm(
                                                              kind: 'conversation',
                                                              reference:
                                                                  widget.id,
                                                              messageId: row.id,
                                                            ),
                                                          ),
                                                      child: const Text(
                                                        'Report message',
                                                      ),
                                                    ),
                                                  if (msg['outfitId']
                                                      case final String id)
                                                    TextButton(
                                                      onPressed: () =>
                                                          _openReference(
                                                            outfit: id,
                                                            lender: !customer,
                                                          ),
                                                      child: const Text(
                                                        'View outfit',
                                                      ),
                                                    ),
                                                  if (msg['bookingId']
                                                      case final String id)
                                                    TextButton(
                                                      onPressed: () =>
                                                          _openReference(
                                                            booking: id,
                                                            lender: !customer,
                                                          ),
                                                      child: const Text(
                                                        'View rental',
                                                      ),
                                                    ),
                                                  if (msg['attachment']
                                                      case final String
                                                          attachment)
                                                    TextButton(
                                                      onPressed: () =>
                                                          showPrivateRentalImage(
                                                            context,
                                                            _repository
                                                                .readAttachment(
                                                                  widget.id,
                                                                  row.id,
                                                                  attachment,
                                                                ),
                                                          ),
                                                      child: const Text(
                                                        'View private photograph',
                                                      ),
                                                    ),
                                                  const SizedBox(height: 4),
                                                  Text(
                                                    [
                                                      if (date != null)
                                                        DateFormat('h:mm a')
                                                            .format(date),
                                                      if (own && date != null)
                                                        (msg['senderSequence']
                                                                    as int) <=
                                                                otherRead
                                                            ? 'Read'
                                                            : 'Sent',
                                                      if (date == null)
                                                        'Sending',
                                                    ].join(' · '),
                                                    style: Theme.of(context)
                                                        .textTheme
                                                        .labelSmall,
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
                              },
                            ),
                          ),
                          if (!canInteract)
                            ListTile(
                              title: Text(
                                ownBlock.data == true ||
                                        incomingBlock.data == true
                                    ? 'New messages and deals are blocked.'
                                    : 'Checking conversation availability…',
                              ),
                            ),
                          if (canInteract &&
                              _references &&
                              (widget.outfitId != null ||
                                  widget.bookingId != null))
                            ListTile(
                              dense: true,
                              leading: const Icon(Icons.link),
                              title: Text(
                                widget.bookingId != null
                                    ? 'Rental will be linked'
                                    : 'Outfit will be linked',
                              ),
                              trailing: IconButton(
                                tooltip: 'Remove link',
                                icon: const Icon(Icons.close),
                                onPressed: _sending
                                    ? null
                                    : () => setState(() => _references = false),
                              ),
                            ),
                          if (canInteract && _image != null)
                            ListTile(
                              dense: true,
                              leading: Image.memory(_image!, width: 48),
                              title: const Text('Private photograph'),
                              trailing: IconButton(
                                icon: const Icon(Icons.close),
                                tooltip: 'Remove photograph',
                                onPressed: _sending
                                    ? null
                                    : () => setState(() => _image = null),
                              ),
                            ),
                          if (_sending) const LinearProgressIndicator(),
                          if (canInteract)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(8, 4, 8, 10),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  IconButton(
                                    tooltip: 'Attach a private photograph',
                                    onPressed: _sending ? null : _pick,
                                    icon: const Icon(
                                      Icons.add_photo_alternate_outlined,
                                    ),
                                  ),
                                  Expanded(
                                    child: TextField(
                                      controller: _draft,
                                      focusNode: _focus,
                                      readOnly: _sending,
                                      minLines: 1,
                                      maxLines: 4,
                                      maxLength: 2000,
                                      keyboardType: TextInputType.multiline,
                                      decoration: const InputDecoration(
                                        hintText: 'Write a message',
                                        counterText: '',
                                      ),
                                    ),
                                  ),
                                  IconButton.filled(
                                    tooltip: 'Send',
                                    onPressed: _sending ? null : _send,
                                    icon: const Icon(Icons.send_outlined),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
            );
          },
        ),
      );
    },
  );
}

class _DealOutfitPicker extends StatefulWidget {
  const _DealOutfitPicker({required this.lenderId});
  final String lenderId;
  @override
  State<_DealOutfitPicker> createState() => _DealOutfitPickerState();
}

class _DealOutfitPickerState extends State<_DealOutfitPicker> {
  final _catalogue = CatalogueService();
  final _outfits = <Outfit>[];
  OutfitPageResult? _page;
  bool _busy = false, _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      final result = await _catalogue.fetchPublishedLenderPage(
        lenderId: widget.lenderId,
        startAfter: _page?.lastDocument,
      );
      if (!mounted) return;
      setState(() {
        _outfits.addAll(
          result.outfits.where(
            (outfit) => outfit.rentalEnabled || outfit.canOpenDemoCheckout,
          ),
        );
        _page = result;
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => FractionallySizedBox(
    heightFactor: .7,
    child: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const ListTile(title: Text('Choose an outfit for this deal')),
        for (final outfit in _outfits)
          ListTile(
            leading: OutfitThumbnail(outfit.primaryImageUrl),
            title: Text(outfit.title),
            subtitle: Text(pkr(outfit.rentalPricePkr)),
            onTap: () => Navigator.pop(context, outfit),
          ),
        if (_busy) const LinearProgressIndicator(),
        if (_failed) LoadFailure('Could not load the lender’s outfits.', _load),
        if (!_busy && !_failed && _outfits.isEmpty)
          const Text('No outfits are available for rental.'),
        if (!_busy && !_failed && _page?.hasMore == true)
          TextButton(onPressed: _load, child: const Text('More outfits')),
      ],
    ),
  );
}

class _SafetyWarning extends StatefulWidget {
  const _SafetyWarning();
  @override
  State<_SafetyWarning> createState() => _SafetyWarningState();
}

class _SafetyWarningState extends State<_SafetyWarning> {
  bool _checked = false;
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Keep your rental safe.'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            "Sharing personal contact details or arranging payments outside Mehru's official checkout may expose you to fraud, privacy risks and disputes. We recommend keeping rental communication and payment records within Mehru.",
          ),
          CheckboxListTile(
            value: _checked,
            onChanged: (value) => setState(() => _checked = value == true),
            title: const Text(
              'I understand and accept the risks of sharing this information or arranging transactions outside Mehru.',
            ),
            contentPadding: EdgeInsets.zero,
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: const Text('Edit Message'),
      ),
      FilledButton(
        onPressed: !_checked ? null : () => Navigator.pop(context, true),
        child: const Text('Send Anyway'),
      ),
    ],
  );
}
