import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuth;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../repositories/activity_repository.dart';
import '../../repositories/payment_repository.dart';
import '../../widgets/rental_ui.dart';
import '../chats/chat_screens.dart';
import '../rentals/payment_screens.dart';
import '../rentals/rental_screens.dart';

class NotificationBell extends StatelessWidget {
  const NotificationBell({super.key});
  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().firebaseUser;
    if (user?.emailVerified != true) return const SizedBox.shrink();
    return _NotificationBellContent(key: ValueKey(user!.uid));
  }
}

class _NotificationBellContent extends StatefulWidget {
  const _NotificationBellContent({super.key});
  @override
  State<_NotificationBellContent> createState() =>
      _NotificationBellContentState();
}

class _NotificationBellContentState extends State<_NotificationBellContent> {
  final _repository = ActivityRepository();
  late final _inbox = _repository.watch();
  late final _read = _repository.watchRead();

  @override
  Widget build(BuildContext context) => StreamBuilder<Timestamp?>(
    stream: _read,
    builder: (context, read) => StreamBuilder<QuerySnapshot<ActivityData>>(
      stream: _inbox,
      builder: (context, inbox) {
        final count =
            inbox.data?.docs
                .where((doc) => _unread(doc.data(), read.data))
                .length ??
            0;
        return IconButton(
          tooltip: count == 0
              ? 'Notifications'
              : 'Notifications ($count unread)',
          icon: Badge(
            isLabelVisible: count > 0,
            label: Text(count >= 100 ? '99+' : '$count'),
            child: const Icon(Icons.notifications_outlined),
          ),
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute<void>(builder: (_) => const NotificationScreen()),
          ),
        );
      },
    ),
  );
}

bool _unread(ActivityData data, Timestamp? through) {
  final at = data['createdAt'] as Timestamp?;
  return at != null && (through == null || at.compareTo(through) > 0);
}

class NotificationScreen extends StatefulWidget {
  const NotificationScreen({super.key});
  @override
  State<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen> {
  final _repository = ActivityRepository();
  late var _inbox = _repository.watch();
  late final _read = _repository.watchRead();
  late final _platform = PaymentRepository().watchPlatform();

  Future<void> _markAll() async {
    try {
      await _repository.markAllRead();
    } catch (_) {
      if (mounted) {
        showMessage(context, 'Could not mark notifications as read.');
      }
    }
  }

  Future<void> _open(ActivityData event) async {
    final record = event['record'] as String;
    final source = event['source'] as String;
    if (source == 'chat') {
      await Navigator.push(
        context,
        MaterialPageRoute<void>(builder: (_) => ConversationScreen(id: record)),
      );
      return;
    }
    final eventName = event['event'] as String;
    if (source == 'payment' &&
        (record.endsWith('_commission') || record.endsWith('_central')) &&
        (eventName.startsWith('submitted') ||
            eventName == 'refundConfirmed' ||
            eventName == 'payoutResponse')) {
      await Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => PaymentVerificationScreen(paymentId: record),
        ),
      );
      return;
    }
    final id = source == 'payment' ? record.split('_').first : record;
    try {
      final booking =
          (await FirebaseFirestore.instance
                  .collection('bookings')
                  .doc(id)
                  .get())
              .data();
      if (!mounted) return;
      if (booking == null) throw StateError('This rental is unavailable.');
      final lender =
          booking['lenderId'] == FirebaseAuth.instance.currentUser?.uid;
      await Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => RentalDetailsScreen(id: id, lender: lender),
        ),
      );
    } catch (_) {
      if (mounted) showMessage(context, 'This rental could not be opened.');
    }
  }

  String _label(ActivityData data) {
    final event = data['event'] as String;
    if (data['source'] == 'chat') return 'New message';
    if (event.startsWith('submitted')) {
      return 'Payment submitted for verification';
    }
    if (data['source'] == 'payment' && event.startsWith('verified')) {
      return 'Payment verified';
    }
    if (data['source'] == 'payment' && event.startsWith('rejected')) {
      return 'Payment rejected';
    }
    return switch (event) {
      'requested' => 'Deal awaiting your confirmation',
      'awaitingPayment' => 'Deal approved • payment required',
      'rejected' => 'Deal rejected',
      'changesRequested' => 'Lender requested changes to the deal',
      'payoutSent' => 'Lender payout recorded',
      'payoutResponse' => 'Lender responded to payout',
      'depositSettled' => 'Deposit refund and settlement recorded',
      'outstandingSettled' => 'Outstanding settlement recorded',
      'confirmed' => 'Booking confirmed',
      'cancelled' => 'Booking cancelled',
      'expired' => 'Reservation expired',
      'collectionCustomer' ||
      'collectionLender' => 'Collection checklist updated',
      'collected' => 'Collection confirmed',
      'returnCustomer' || 'returnLender' => 'Return checklist updated',
      'returned' => 'Return confirmed',
      'overdue' => 'Rental marked overdue',
      'proposedAt' => 'Additional charges or deposit refund proposed',
      'respondedAt' => 'Charge review received',
      'settledAt' || 'completed' => 'Deposit settlement updated',
      'disputed' => 'Return dispute opened',
      'cashReceived' => 'Cash receipt confirmed',
      'refundRecorded' => 'Cancellation refund recorded',
      'refundConfirmed' => 'Cancellation refund acknowledged',
      _ => 'Rental activity',
    };
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Notifications'),
      actions: [
        IconButton(
          tooltip: 'Mark All as Read',
          icon: const Icon(Icons.done_all),
          onPressed: _markAll,
        ),
      ],
    ),
    body: Column(
      children: [
        StreamBuilder<Map<String, dynamic>?>(
          stream: _platform,
          builder: (context, snapshot) {
            final user = FirebaseAuth.instance.currentUser;
            if (user == null ||
                snapshot.data?['verifierUid'] != user.uid ||
                snapshot.data?['email'] != user.email) {
              return const SizedBox.shrink();
            }
            return ListTile(
              title: const Text('Payment verification & transfers'),
              leading: const Icon(Icons.fact_check_outlined),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => const PaymentVerificationScreen(),
                ),
              ),
            );
          },
        ),
        Expanded(
          child: StreamBuilder<Timestamp?>(
            stream: _read,
            builder: (context, read) =>
                StreamBuilder<QuerySnapshot<ActivityData>>(
                  stream: _inbox,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return Center(
                        child: LoadFailure(
                          'Could not load notifications.',
                          () => setState(() => _inbox = _repository.watch()),
                        ),
                      );
                    }
                    if (!snapshot.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final rows = snapshot.data!.docs;
                    if (rows.isEmpty) {
                      return const Center(child: Text('You’re all caught up.'));
                    }
                    return ListView.separated(
                      itemCount: rows.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final data = rows[index].data();
                        final at = (data['createdAt'] as Timestamp?)?.toDate();
                        final unread = _unread(data, read.data);
                        return ListTile(
                          leading: Icon(
                            data['source'] == 'chat'
                                ? Icons.chat_bubble_outline
                                : Icons.event_note_outlined,
                          ),
                          title: Text(
                            _label(data),
                            style: TextStyle(
                              fontWeight: unread
                                  ? FontWeight.w700
                                  : FontWeight.w400,
                            ),
                          ),
                          subtitle: at == null
                              ? null
                              : Text(DateFormat('d MMM · h:mm a').format(at)),
                          trailing: unread
                              ? const Badge()
                              : const Icon(Icons.chevron_right),
                          onTap: () => _open(data),
                        );
                      },
                    );
                  },
                ),
          ),
        ),
      ],
    ),
  );
}
