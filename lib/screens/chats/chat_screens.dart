import 'dart:collection';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/theme/mehru_colors.dart';
import '../../core/utils/photo_format.dart';
import '../../repositories/chat_repository.dart';
import '../../widgets/mehru_avatar.dart';
import '../../widgets/rental_ui.dart';
import '../marketplace/outfit_preview_screen.dart';
import '../notifications/notification_screen.dart';
import '../rentals/payment_screens.dart';
import '../rentals/rental_screens.dart';

Future<void> openLenderConversation(
  BuildContext context,
  String lenderId, {
  String? outfitId,
  String? bookingId,
}) async {
  try {
    final id = await ChatRepository().start(lenderId);
    if (context.mounted)
      await Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => ConversationScreen(
            id: id,
            outfitId: outfitId,
            bookingId: bookingId,
          ),
        ),
      );
  } catch (e) {
    if (context.mounted)
      showMessage(context, actionError(e, 'Could not open this conversation.'));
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
    body: FirebaseAuth.instance.currentUser?.emailVerified != true
        ? const Center(child: Text('Verify your email to use Chats.'))
        : StreamBuilder<QuerySnapshot<ChatData>>(
            stream: _inbox,
            builder: (context, snapshot) {
              if (snapshot.hasError)
                return Center(
                  child: LoadFailure(
                    'Could not load Chats.',
                    () => setState(() => _inbox = _repository.inbox()),
                  ),
                );
              if (!snapshot.hasData)
                return const Center(child: CircularProgressIndicator());
              final uid = _repository.uid;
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
                  if (rows.isEmpty)
                    Expanded(
                      child: Center(
                        child: Text(
                          _search.isEmpty
                              ? 'No conversations yet. Start one from an outfit or storefront.'
                              : 'No conversations match your search.',
                        ),
                      ),
                    ),
                  if (rows.isNotEmpty)
                    Expanded(
                      child: ListView.builder(
                        itemCount: rows.length,
                        itemBuilder: (context, index) {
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
  });
  final String id;
  final String? outfitId, bookingId;
  @override
  State<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends State<ConversationScreen> {
  final _repository = ChatRepository();
  final _draft = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();
  late final _chat = _repository.conversation(widget.id);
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
      final bytes = await pickPrivatePhoto();
      if (mounted && bytes != null) setState(() => _image = bytes);
    } catch (e) {
      if (mounted)
        showMessage(context, actionError(e, 'Could not select a photograph.'));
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
        imageType: image == null ? null : photoContentType(image),
      );
      if (!mounted) return;
      _draft.clear();
      setState(() {
        _image = null;
        _references = false;
      });
      if (_scroll.hasClients)
        _scroll.animateTo(
          0,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
    } catch (e) {
      if (mounted)
        showMessage(
          context,
          actionError(e, 'Could not send. Your draft is still here.'),
        );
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
      return Scaffold(
        appBar: AppBar(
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
              Flexible(child: Text(name, overflow: TextOverflow.ellipsis)),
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
                          'Keep rental communication and payments within Mehru.',
                        ),
                      ),
                    ),
                    Expanded(
                      child: StreamBuilder<QuerySnapshot<ChatData>>(
                        stream: _messages,
                        builder: (context, messages) {
                          if (messages.hasError)
                            return Center(
                              child: LoadFailure(
                                'Could not load messages.',
                                () {
                                  setState(
                                    () => _messages = _repository.messages(
                                      widget.id,
                                      _limit,
                                    ),
                                  );
                                },
                              ),
                            );
                          if (!messages.hasData)
                            return const Center(
                              child: CircularProgressIndicator(),
                            );
                          final rows = messages.data!.docs;
                          if (rows.isEmpty)
                            return const Center(
                              child: Text(
                                'Say hello to start the conversation.',
                              ),
                            );
                          if (ModalRoute.of(context)?.isCurrent == true &&
                              (!_scroll.hasClients || _scroll.offset < 80)) {
                            final incoming = rows
                                .where((doc) => doc.data()['senderId'] != uid)
                                .firstOrNull;
                            if (incoming != null)
                              _markRead(
                                incoming.data()['senderSequence'] as int,
                              );
                          }
                          final otherRead =
                              data[customer ? 'lenderRead' : 'customerRead']
                                  as int;
                          return NotificationListener<ScrollNotification>(
                            onNotification: (notification) {
                              if (notification is ScrollEndNotification &&
                                  notification.metrics.pixels < 80) {
                                final incoming = rows
                                    .where(
                                      (doc) => doc.data()['senderId'] != uid,
                                    )
                                    .firstOrNull;
                                if (incoming != null)
                                  _markRead(
                                    incoming.data()['senderSequence'] as int,
                                  );
                              }
                              return false;
                            },
                            child: ListView.builder(
                              controller: _scroll,
                              reverse: true,
                              padding: const EdgeInsets.all(14),
                              itemCount:
                                  rows.length + (rows.length == _limit ? 1 : 0),
                              itemBuilder: (context, index) {
                                if (index == rows.length)
                                  return TextButton(
                                    onPressed: () => setState(() {
                                      _limit += 40;
                                      _messages = _repository.messages(
                                        widget.id,
                                        _limit,
                                      );
                                    }),
                                    child: const Text('Load earlier messages'),
                                  );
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
                                            !DateUtils.isSameDay(older, date)))
                                      Padding(
                                        padding: const EdgeInsets.all(10),
                                        child: Text(
                                          DateFormat('EEE, d MMM').format(date),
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
                                        margin: const EdgeInsets.symmetric(
                                          vertical: 4,
                                        ),
                                        padding: const EdgeInsets.symmetric(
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
                                          borderRadius: BorderRadius.circular(
                                            18,
                                          ),
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            SelectableText(
                                              msg['text'] as String,
                                            ),
                                            if (msg['outfitId']
                                                case final String id)
                                              TextButton(
                                                onPressed: () => _openReference(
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
                                                onPressed: () => _openReference(
                                                  booking: id,
                                                  lender: !customer,
                                                ),
                                                child: const Text(
                                                  'View rental',
                                                ),
                                              ),
                                            if (msg['attachment']
                                                case final String attachment)
                                              TextButton(
                                                onPressed:
                                                    !_repository
                                                        .evidence
                                                        .scopedConfigured
                                                    ? null
                                                    : () =>
                                                          showPrivateRentalImage(
                                                            context,
                                                            _repository.evidence
                                                                .readScoped(
                                                                  'chat',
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
                                                if (date == null) 'Sending',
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
                    if (_references &&
                        (widget.outfitId != null || widget.bookingId != null))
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
                    if (_image case final Uint8List image)
                      ListTile(
                        dense: true,
                        leading: Image.memory(image, width: 48),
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
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 4, 8, 10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          if (_repository.evidence.scopedConfigured)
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
