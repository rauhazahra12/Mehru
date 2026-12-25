import '../support/help_centre_screen.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../services/manual_email_service.dart';
import 'rental_screens.dart';

import '../../core/theme/mehru_colors.dart';
import '../../core/utils/photo_format.dart';
import '../../core/utils/validators.dart';
import '../../models/rental_booking.dart';
import '../../models/outfit.dart';
import '../../models/rental_payment.dart';
import '../../repositories/payment_repository.dart';
import '../../repositories/user_repository.dart';
import '../../widgets/mehru_button.dart';
import '../../widgets/mehru_card.dart';
import '../../widgets/rental_ui.dart';

part 'central_payment_widgets.dart';

typedef PaymentData = Map<String, dynamic>;

Widget demoPaymentForm(Outfit outfit) => _PaymentForm(
  booking: RentalBooking(outfit.id, {
    'outfitSnapshot': {
      'title': outfit.title,
      'imageUrl': outfit.primaryImageUrl,
    },
    'rentalAmount': outfit.rentalPricePkr,
    'totalAmount': outfit.rentalPricePkr,
  }),
  part: PaymentComponent.central,
  demo: true,
);

class PaymentSettingsScreen extends StatefulWidget {
  const PaymentSettingsScreen({super.key});
  @override
  State<PaymentSettingsScreen> createState() => _PaymentSettingsScreenState();
}

class _PaymentSettingsScreenState extends State<PaymentSettingsScreen> {
  final _repo = PaymentRepository();
  final _fields = {
    for (final method in [PaymentMethod.easypaisa])
      method: (TextEditingController(), TextEditingController()),
  };
  bool _busy = false;
  late Future<void> _loading = _load();

  Future<void> _load() async {
    final data = await _repo.settings();
    if (!mounted) return;
    for (final entry in _fields.entries) {
      final wallet = data?[entry.key.name] as Map?;
      entry.value.$1.text = wallet?['name'] as String? ?? '';
      entry.value.$2.text = wallet?['number'] as String? ?? '';
    }
  }

  @override
  void dispose() {
    for (final pair in _fields.values) {
      pair.$1.dispose();
      pair.$2.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      await _repo.saveSettings({
        for (final entry in _fields.entries)
          entry.key: (entry.value.$1.text.trim(), entry.value.$2.text.trim()),
      });
      if (mounted) showMessage(context, 'Payment settings saved.');
    } catch (e) {
      if (mounted) {
        showMessage(
          context,
          actionError(e, 'Could not save payment settings.'),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Payment settings')),
    body: FutureBuilder<void>(
      future: _loading,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: LoadFailure(
              'Could not load payment settings.',
              () => setState(() => _loading = _load()),
            ),
          );
        }
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text(demoPaymentNotice),
            const SizedBox(height: 12),
            const Text(
              'Your Easypaisa details are used by Mehru for simulated payouts after verification and collection.',
            ),
            for (final entry in _fields.entries) ...[
              const SizedBox(height: 20),
              Text(
                entry.key.label,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              TextField(
                controller: entry.value.$1,
                maxLength: 80,
                decoration: const InputDecoration(
                  labelText: 'Account holder name',
                ),
              ),
              TextField(
                controller: entry.value.$2,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Wallet number'),
              ),
            ],
            const SizedBox(height: 20),
            MehruButton(
              label: 'Save payment settings',
              onPressed: _busy ? null : _save,
            ),
            if (_busy) const LinearProgressIndicator(),
          ],
        );
      },
    ),
  );
}

class BookingPayments extends StatefulWidget {
  const BookingPayments({super.key, required this.booking});
  final RentalBooking booking;
  @override
  State<BookingPayments> createState() => _BookingPaymentsState();
}

class _BookingPaymentsState extends State<BookingPayments> {
  final _repo = PaymentRepository();
  late final _commission = _repo.watchPayment(
    widget.booking.id,
    PaymentComponent.commission,
  );
  late final _lender = _repo.watchPayment(
    widget.booking.id,
    PaymentComponent.lender,
  );
  bool _busy = false;
  bool _attemptedConfirmation = false;

  Future<void> _run(Future<void> Function() action) async {
    if (_busy || !mounted) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (e) {
      if (mounted) {
        showMessage(
          context,
          actionError(e, 'Could not update the payment. Please try again.'),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => widget.booking.isCentralPayment
      ? _CentralBookingPayment(booking: widget.booking)
      : StreamBuilder<PaymentData?>(
          stream: _commission,
          builder: (context, commission) => StreamBuilder<PaymentData?>(
            stream: _lender,
            builder: (context, lender) {
              if (commission.hasError || lender.hasError) {
                return const Text('Could not load payment records.');
              }
              if ([commission, lender].any(
                (snapshot) =>
                    snapshot.connectionState == ConnectionState.waiting,
              )) {
                return const LinearProgressIndicator();
              }
              final booking = widget.booking;
              final uid = FirebaseAuth.instance.currentUser?.uid;
              final customer = uid == booking.customerId;
              final checkout =
                  booking.status == RentalStatus.awaitingPayment &&
                  !booking.canExpire;
              final ready =
                  checkout &&
                  PaymentRepository.ready(commission.data, lender.data);
              if (ready && !_attemptedConfirmation) {
                _attemptedConfirmation = true;
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  _run(() => _repo.confirmBooking(booking.id));
                });
              }
              final closed = [
                RentalStatus.cancelled,
                RentalStatus.expired,
              ].contains(booking.status);
              if (!checkout && commission.data == null && lender.data == null) {
                return const SizedBox.shrink();
              }
              return MehruCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      checkout
                          ? 'Historical payment record'
                          : 'Payment receipt',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    Text(
                      'Rental ${pkr(booking.rentalAmount)} · Refundable deposit ${pkr(booking.deposit)}',
                    ),
                    Text('Total ${pkr(booking.total)}'),
                    for (final (part, payment) in [
                      (PaymentComponent.commission, commission.data),
                      (PaymentComponent.lender, lender.data),
                    ]) ...[
                      const Divider(),
                      Text(
                        part.label,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        pkr(
                          part == PaymentComponent.commission
                              ? booking.commission
                              : booking.lenderPayment,
                        ),
                      ),
                      Text(_paymentLabel(payment)),
                      if (payment?['rejectionReason'] case final String reason)
                        Text('Reason · $reason'),
                      if (payment?['reviewedAt'] case final Timestamp at)
                        Text(
                          'Reviewed ${MaterialLocalizations.of(context).formatShortDate(at.toDate())}',
                        ),

                      if (payment != null &&
                          (payment['recipientId'] == uid || customer))
                        PaymentReviewActions(payment: payment, closed: closed),
                    ],
                    if (checkout && !ready)
                      TextButton(
                        onPressed: () => openSafetyPage(
                          context,
                          ContactSupportScreen(bookingId: booking.id),
                        ),
                        child: const Text(
                          'Get help with this historical payment',
                        ),
                      ),
                    if (!customer &&
                        booking.status == RentalStatus.confirmed &&
                        lender.data?['method'] == 'cash' &&
                        lender.data?['cashReceivedAt'] == null)
                      MehruButton(
                        label: 'Confirm cash received',
                        onPressed: _busy
                            ? null
                            : () async {
                                if (await confirmAction(
                                  context,
                                  'Confirm cash received?',
                                  'Record simulated cash receipt before closing collection.',
                                )) {
                                  await _run(
                                    () => _repo.receiveCash(booking.id),
                                  );
                                }
                              },
                      ),
                    if (_busy) const LinearProgressIndicator(),
                    if (ready && !_busy)
                      TextButton(
                        onPressed: () =>
                            _run(() => _repo.confirmBooking(booking.id)),
                        child: const Text('Confirm booking'),
                      ),
                    TextButton.icon(
                      icon: const Icon(Icons.receipt_long_outlined),
                      label: const Text('Copy receipt'),
                      onPressed: () async {
                        await Clipboard.setData(
                          ClipboardData(
                            text: [
                              'Mehru · Simulated rental receipt',
                              booking.id,
                              booking.title,
                              'Rental ${pkr(booking.rentalAmount)}',
                              'Refundable deposit ${pkr(booking.deposit)}',
                              'Total ${pkr(booking.total)}',
                              'Mehru ${pkr(booking.commission)} · ${_paymentLabel(commission.data)}',
                              'Lender ${pkr(booking.lenderPayment)} · ${_paymentLabel(lender.data)}',
                            ].join('\n'),
                          ),
                        );
                        if (context.mounted) {
                          showMessage(context, 'Receipt copied.');
                        }
                      },
                    ),
                  ],
                ),
              );
            },
          ),
        );
}

String _paymentLabel(PaymentData? payment) {
  final status = PaymentStatus.of(payment);
  if (payment == null) return status.label;
  final method = PaymentMethod.values.byName(payment['method'] as String);
  if (method == PaymentMethod.cash && status == PaymentStatus.verified) {
    return payment['cashReceivedAt'] == null
        ? 'Cash arranged · receipt pending'
        : 'Cash received';
  }
  return '${method.label} · ${status.label}';
}

class _PaymentForm extends StatefulWidget {
  const _PaymentForm({
    required this.booking,
    required this.part,
    this.demo = false,
  });
  final RentalBooking booking;
  final PaymentComponent part;
  final bool demo;
  @override
  State<_PaymentForm> createState() => _PaymentFormState();
}

class _PaymentFormState extends State<_PaymentForm> {
  final _repo = PaymentRepository();
  final _senderForm = GlobalKey<FormState>();
  final _senderPlatform = TextEditingController();
  final _senderNumber = TextEditingController();
  late Future<void> _savedAccount = _loadAccount();
  late final _destination = widget.demo
      ? Stream<PaymentData?>.value(null)
      : widget.part != PaymentComponent.lender
      ? _repo.watchPlatform()
      : _repo.watchWallets(widget.booking.id);
  PaymentMethod? _method;
  Uint8List? _image;
  bool _busy = false;
  bool _saved = false;
  String? _email;
  bool get _central => widget.part == PaymentComponent.central;
  int get _amount => switch (widget.part) {
    PaymentComponent.central => widget.booking.total,
    PaymentComponent.commission => widget.booking.commission,
    PaymentComponent.lender => widget.booking.lenderPayment,
  };

  Future<void> _loadAccount() async {
    final account = await UserRepository().fetchPaymentAccount(
      widget.booking.customerId,
    );
    if (!mounted || account == null) return;
    _senderPlatform.text = account['platform'] ?? '';
    _senderNumber.text = account['number'] ?? '';
  }

  @override
  void dispose() {
    _senderPlatform.dispose();
    _senderNumber.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    try {
      final bytes = await pickPrivatePhoto(maxSizeMb: 6);
      if (bytes != null && mounted) {
        setState(() {
          _image = bytes;
        });
      }
    } catch (e) {
      if (mounted) {
        showMessage(context, actionError(e, 'Could not select a screenshot.'));
      }
    }
  }

  Future<void> _submit(PaymentMethod method) async {
    if (_busy) return;
    final image = _image;
    if (image == null) {
      showMessage(context, 'Attach a screenshot before submitting.');
      return;
    }
    final fieldsValid = _senderForm.currentState!.validate();
    if (!fieldsValid ||
        Validators.validatePaymentPlatform(_senderPlatform.text) != null ||
        Validators.validatePakistaniPhone(_senderNumber.text) != null) {
      showMessage(
        context,
        'Enter the sender platform and a valid mobile number.',
      );
      return;
    }
    if (widget.demo) {
      setState(() {
        _saved = true;
        _image = null;
      });
      return;
    }
    setState(() {
      _method = method;
      _busy = true;
    });
    try {
      final email = await _repo.submit(
        booking: widget.booking,
        part: widget.part,
        method: method,
        image: image,
        senderPlatform: _senderPlatform.text,
        senderNumber: _senderNumber.text,
      );
      if (mounted) {
        setState(() {
          _email = email;
          _saved = true;
          _image = null;
        });
      }
    } catch (e) {
      if (mounted) {
        showMessage(
          context,
          actionError(
            e,
            'Could not submit payment. Check your connection and try again.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _compose() async {
    final subject = 'Mehru payment · ${widget.booking.id}';
    final body =
        'Booking reference: ${widget.booking.id}\nMethod: ${_method!.label}\nAmount: ${pkr(_amount)}\n\nOpen Mehru and review the payment in your verification queue or rental details.';
    if (await composeMehruEmail(
      recipient: _email,
      subject: subject,
      body: body,
    )) {
      return;
    }
    if (mounted) {
      showMessage(
        context,
        'Email draft copied. You can paste it into your mail app.',
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Checkout')),
    body: widget.demo
        ? _checkout()
        : FutureBuilder<void>(
            future: _savedAccount,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Center(
                  child: LoadFailure(
                    'Could not load your payment account.',
                    () => setState(() => _savedAccount = _loadAccount()),
                  ),
                );
              }
              return _checkout();
            },
          ),
  );

  Widget _checkout() => StreamBuilder<PaymentData?>(
    stream: _destination,
    builder: (context, snapshot) {
      if (_saved) {
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Icon(
              Icons.task_alt_outlined,
              size: 48,
              color: MehruColors.wine,
            ),
            Text(
              widget.demo ? 'Test checkout complete' : 'Awaiting Verification',
              textAlign: TextAlign.center,
            ),
            Text(
              widget.demo
                  ? 'Your screenshot was accepted for this example checkout.'
                  : 'The recipient has an in-app notification. You can also send an email from your mail app.',
            ),
            if (_email?.isNotEmpty == true)
              TextButton.icon(
                onPressed: _compose,
                icon: const Icon(Icons.mail_outline),
                label: const Text('Open email draft'),
              ),
            MehruButton(
              label: widget.demo ? 'Back to chat' : 'Back to rental',
              onPressed: () => Navigator.pop(context),
            ),
          ],
        );
      }
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const Center(child: CircularProgressIndicator());
      }
      final data = snapshot.data ?? const {};
      final methods = [
        for (final option in [PaymentMethod.easypaisa, PaymentMethod.jazzcash])
          if (widget.demo ||
              (data[option.name] is Map && data['verifierUid'] is String))
            option,
      ];
      final method = methods.contains(_method)
          ? _method
          : _method == null && methods.isNotEmpty
          ? methods.first
          : null;
      final account = data[method?.name] as Map?;
      final easypaisaLogo = method == PaymentMethod.easypaisa
          ? Image.asset(
              'assets/easypaisa.png',
              width: 72,
              semanticLabel: 'Easypaisa',
            )
          : null;
      return Form(
        key: _senderForm,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              pkr(_amount),
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const Text(
              'Enter the account you paid from and attach the confirmation screenshot.',
            ),
            if (_central) ...[
              ListTile(
                leading: OutfitThumbnail(widget.booking.imageUrl),
                title: Text(widget.booking.title),
                subtitle: widget.demo
                    ? null
                    : Text('Booking ${widget.booking.id}'),
              ),
            ],
            const SizedBox(height: 12),
            if (methods.isEmpty)
              const Text(
                'Payment details are unavailable. Try again after the payment settings are configured.',
              ),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final option in methods)
                  ChoiceChip(
                    label: Text(option.label),
                    selected: method == option,
                    onSelected: _busy
                        ? null
                        : (_) {
                            setState(() {
                              _method = option;
                            });
                          },
                  ),
              ],
            ),
            if (widget.demo && method != null)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: easypaisaLogo,
                title: Text('Mehru ${method.label}'),
                subtitle: const Text(
                  '0300 000 0000 · Example number. Do not transfer.',
                ),
              ),
            if (account != null)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: easypaisaLogo,
                title: Text('${account['name']}'),
                subtitle: Text('${account['number']}'),
                trailing: IconButton(
                  tooltip: 'Copy wallet number',
                  onPressed: () async {
                    await Clipboard.setData(
                      ClipboardData(text: '${account['number']}'),
                    );
                    if (context.mounted) {
                      showMessage(context, 'Wallet number copied.');
                    }
                  },
                  icon: const Icon(Icons.copy),
                ),
              ),
            if (method != null) ...[
              const SizedBox(height: 12),
              const Text('Mehru uses these details to review this payment.'),
              const SizedBox(height: 8),
              TextFormField(
                controller: _senderPlatform,
                enabled: !_busy,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(labelText: 'Sender platform'),
                validator: Validators.validatePaymentPlatform,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _senderNumber,
                enabled: !_busy,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Sender mobile number',
                ),
                validator: Validators.validatePakistaniPhone,
              ),
              const SizedBox(height: 12),
              if (_image != null)
                Image.memory(_image!, height: 160, fit: BoxFit.contain),
              Wrap(
                children: [
                  TextButton.icon(
                    onPressed: _busy ? null : _pick,
                    icon: const Icon(Icons.add_photo_alternate_outlined),
                    label: Text(
                      _image == null
                          ? 'Select screenshot'
                          : 'Replace screenshot',
                    ),
                  ),
                  if (_image != null)
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => setState(() {
                              _image = null;
                            }),
                      child: const Text('Remove'),
                    ),
                ],
              ),
              if (_busy) const LinearProgressIndicator(),
              MehruButton(
                label: 'Submit payment proof',
                onPressed: _busy ? null : () => _submit(method),
              ),
            ],
          ],
        ),
      );
    },
  );
}

Future<Uint8List?> pickPrivatePhoto({int maxSizeMb = 8}) async {
  final file = await ImagePicker().pickImage(
    source: ImageSource.gallery,
    maxWidth: 1600,
    maxHeight: 1600,
    imageQuality: 85,
  );
  if (file == null) return null;
  if (await file.length() > maxSizeMb * 1024 * 1024) {
    throw StateError('Choose an image under $maxSizeMb MB.');
  }
  final bytes = await file.readAsBytes();
  if (photoContentType(bytes) == null) {
    throw StateError('Choose a JPEG, PNG or WebP image.');
  }
  return bytes;
}

Future<void> showPrivateRentalImage(
  BuildContext context,
  Future<Uint8List> image,
) => showDialog<void>(
  context: context,
  builder: (_) => AlertDialog(
    title: const Text('Private photograph'),
    content: SizedBox(
      width: 500,
      height: 360,
      child: FutureBuilder<Uint8List>(
        future: image,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(
              child: Text('Could not load the private photograph.'),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          return InteractiveViewer(
            child: Image.memory(snapshot.data!, fit: BoxFit.contain),
          );
        },
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Close'),
      ),
    ],
  ),
);

class PaymentReviewActions extends StatefulWidget {
  const PaymentReviewActions({
    super.key,
    required this.payment,
    this.closed = false,
  });
  final PaymentData payment;
  final bool closed;
  @override
  State<PaymentReviewActions> createState() => _PaymentReviewActionsState();
}

class _PaymentReviewActionsState extends State<PaymentReviewActions> {
  final _repo = PaymentRepository();
  bool _busy = false;
  PaymentData get p => widget.payment;
  String get _id => p['bookingId'] as String;
  PaymentComponent get _part =>
      PaymentComponent.values.byName(p['component'] as String);

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } catch (e) {
      if (mounted) {
        showMessage(context, actionError(e, 'Could not update this payment.'));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _view() async {
    final proofId = p['proofId'] as String;
    final proof = await _repo.proof(_id, _part, proofId);
    if (!mounted) return;
    final evidenceId = proof['evidenceId'] as String;
    final lastFour = proof['accountLastFour'] as String?;
    final sender = proof['senderAccount'] as Map?;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Private payment proof'),
        content: Text(
          sender != null
              ? "${sender['platform']} · ${sender['number']}"
              : lastFour == null
              ? 'Open the confirmation screenshot to review the payment.'
              : 'Match the payment confirmation against the registered account ending in $lastFour.',
        ),
        actions: [
          TextButton(
            onPressed:
                evidenceId != 'firestore_$proofId' &&
                    !_repo.evidence.scopedConfigured
                ? null
                : () => showPrivateRentalImage(
                    dialogContext,
                    _repo.readProofImage(_id, _part, proofId, evidenceId),
                  ),
            child: const Text('View screenshot'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _reject() async {
    final reason = await _textDialog(
      context,
      'Reject Payment',
      'Reason for rejection',
    );
    if (reason != null && mounted) {
      await _run(() => _repo.verify(_id, _part, rejection: reason));
    }
  }

  Future<void> _refund() async {
    final amountText = await _textDialog(
      context,
      'Record refund obligation',
      'Agreed refund in PKR',
      number: true,
    );
    if (amountText == null || !mounted) return;
    final amount = int.tryParse(amountText);
    final minimum = _part == PaymentComponent.central ? p['deposit'] as int : 0;
    if (amount == null || amount < minimum || amount > (p['amount'] as int)) {
      showMessage(
        context,
        'Enter a refund from ${pkr(minimum)} to ${pkr(p['amount'] as int)}.',
      );
      return;
    }
    final terms = await _textDialog(
      context,
      'Applicable cancellation terms',
      'Explain the agreed refund and settlement',
    );
    if (terms == null || !mounted) return;
    String? reference;
    if (_part == PaymentComponent.central && amount > 0) {
      reference = await _textDialog(
        context,
        'Record manual refund',
        'Simulated transfer reference',
      );
      if (reference == null || !mounted) return;
    }
    await _run(
      () => _repo.recordCancellationRefund(
        _id,
        _part,
        amount: amount,
        terms: terms,
        manualReference: reference,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    final recipient = uid == p['recipientId'];
    final refund = p['refund'] as Map?;
    final cash = p['method'] == 'cash';
    final refundable =
        PaymentStatus.of(p) == PaymentStatus.verified &&
        (!cash || p['cashReceivedAt'] != null);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (p['proofId'] is String)
          TextButton(
            onPressed: _busy ? null : () => _run(_view),
            child: const Text('View private proof'),
          ),
        if (recipient &&
            PaymentStatus.of(p) == PaymentStatus.awaitingVerification) ...[
          FilledButton(
            onPressed: _busy
                ? null
                : () async {
                    if (await confirmAction(
                      context,
                      cash
                          ? 'Approve cash arrangement?'
                          : 'Confirm Payment Received?',
                      cash
                          ? 'Confirm that this customer can pay at collection.'
                          : 'Confirm that you reviewed and received this simulated payment.',
                    )) {
                      await _run(() => _repo.verify(_id, _part));
                    }
                  },
            child: Text(
              cash ? 'Approve Cash at Collection' : 'Confirm Payment Received',
            ),
          ),
          TextButton(
            onPressed: _busy ? null : _reject,
            child: Text(cash ? 'Reject cash arrangement' : 'Reject Payment'),
          ),
        ],
        if (recipient &&
            _part == PaymentComponent.central &&
            PaymentStatus.of(p) == PaymentStatus.rejected)
          TextButton(
            onPressed: () async {
              final opened = await composeMehruEmail(
                subject: 'Mehru payment review · $_id',
                body:
                    'Booking reference: $_id\nYour simulated Easypaisa payment proof was rejected. Open Mehru to review the reason and submit an updated proof.',
              );
              if (context.mounted && !opened) {
                showMessage(context, 'Email draft copied.');
              }
            },
            child: const Text('Draft rejection email'),
          ),
        if (widget.closed && refundable && refund == null) ...[
          const Text('Cancellation refund review is pending.'),
          if (recipient)
            TextButton(
              onPressed: _busy ? null : _refund,
              child: const Text('Record agreed refund'),
            ),
        ],
        if (refund != null) ...[
          Text('Recorded refund · ${pkr(refund['amount'] as int)}'),
          if (refund['depositAmount'] case final int deposit when deposit > 0)
            Text('Refundable deposit included · ${pkr(deposit)}'),
          Text('${refund['terms']}'),
          if (refund['confirmedAt'] != null)
            const Text('Customer confirmed settlement.'),
          if (!recipient && refund['confirmedAt'] == null)
            TextButton(
              onPressed: _busy
                  ? null
                  : () =>
                        _run(() => _repo.recordCancellationRefund(_id, _part)),
              child: const Text('Confirm refund settlement'),
            ),
        ],
        if (_busy) const LinearProgressIndicator(),
      ],
    );
  }
}

Future<String?> _textDialog(
  BuildContext context,
  String title,
  String label, {
  bool number = false,
}) async {
  var text = '';
  return showDialog<String>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: Text(title),
        content: TextField(
          autofocus: true,
          keyboardType: number ? TextInputType.number : TextInputType.text,
          maxLength: number ? 9 : 500,
          maxLines: number ? 1 : 3,
          onChanged: (value) => setState(() => text = value.trim()),
          decoration: InputDecoration(labelText: label),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Back'),
          ),
          FilledButton(
            onPressed: text.isEmpty ? null : () => Navigator.pop(context, text),
            child: const Text('Continue'),
          ),
        ],
      ),
    ),
  );
}

class PaymentVerificationScreen extends StatefulWidget {
  const PaymentVerificationScreen({super.key, this.paymentId});
  final String? paymentId;

  @override
  State<PaymentVerificationScreen> createState() =>
      _PaymentVerificationScreenState();
}

class _PaymentVerificationScreenState extends State<PaymentVerificationScreen> {
  final _repo = PaymentRepository();
  late final _queue = _repo.watchVerificationQueue();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Payment verification & transfers')),
    body: StreamBuilder<QuerySnapshot<PaymentData>>(
      stream: _queue,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(
            child: Text(
              'Payment verification is unavailable for this account.',
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final all = snapshot.data!.docs;
        final docs = [
          ...all.where((d) => d.id == widget.paymentId),
          ...all.where((d) => d.id != widget.paymentId),
        ];
        if (docs.isEmpty) {
          return const Center(child: Text('No payment proofs have arrived.'));
        }
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(demoPaymentNotice),
            for (final doc in docs)
              MehruCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Booking ${doc.data()['bookingId']}'),
                    Text(
                      '${pkr(doc.data()['amount'] as int)} · ${_paymentLabel(doc.data())}',
                    ),
                    PaymentReviewActions(
                      key: ValueKey(doc.id),
                      payment: doc.data(),
                      closed: doc.data()['refundReviewAt'] != null,
                    ),
                    if (doc.data()['component'] == 'central' &&
                        PaymentStatus.of(doc.data()) == PaymentStatus.verified)
                      _CentralFinanceActions(
                        key: ValueKey('finance-${doc.id}'),
                        payment: doc.data(),
                      ),
                  ],
                ),
              ),
          ],
        );
      },
    ),
  );
}

class LenderEarnings extends StatelessWidget {
  const LenderEarnings({super.key, required this.bookings});
  final List<RentalBooking> bookings;

  @override
  Widget build(BuildContext context) {
    final completed = bookings
        .where((booking) => booking.status == RentalStatus.completed)
        .toList();
    final centralPayouts = bookings
        .where(
          (booking) =>
              booking.isCentralPayment &&
              [
                RentalStatus.confirmed,
                RentalStatus.collected,
                RentalStatus.overdue,
                RentalStatus.returned,
                RentalStatus.disputed,
                RentalStatus.completed,
              ].contains(booking.status),
        )
        .toList();
    final gross = completed.fold<int>(
      0,
      (su, booking) => su + booking.rentalAmount,
    );
    final commission = completed.fold<int>(
      0,
      (su, booking) => su + booking.commission,
    );
    return MehruCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Earnings', style: Theme.of(context).textTheme.titleLarge),
          Text('Gross rental earnings · ${pkr(gross)}'),
          Text('Mehru commission · ${pkr(commission)}'),
          Text('Net rental earnings · ${pkr(gross - commission)}'),
          Text('Completed rentals · ${completed.length}'),
          if (centralPayouts.isNotEmpty)
            ExpansionTile(
              title: const Text('Mehru payouts'),
              children: [
                const Padding(
                  padding: EdgeInsets.all(12),
                  child: Text(lenderPayoutConditions),
                ),
                for (final booking in centralPayouts)
                  _StudioPayoutRow(key: ValueKey(booking.id), booking: booking),
              ],
            ),
          ExpansionTile(
            title: const Text('Transaction history'),
            children: [
              if (completed.isEmpty)
                const ListTile(title: Text('No completed rentals yet.')),
              for (final booking in completed)
                ListTile(
                  title: Text(booking.title),
                  subtitle: Text(booking.id),
                  trailing: Text(
                    pkr(booking.rentalAmount - booking.commission),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
