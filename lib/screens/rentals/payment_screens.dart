import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/mehru_colors.dart';
import '../../core/utils/photo_format.dart';
import '../../core/utils/validators.dart';
import '../../models/rental_booking.dart';
import '../../models/rental_payment.dart';
import '../../repositories/payment_repository.dart';
import '../../widgets/mehru_button.dart';
import '../../widgets/mehru_card.dart';
import '../../widgets/rental_ui.dart';

typedef PaymentData = Map<String, dynamic>;

class PaymentSettingsScreen extends StatefulWidget {
  const PaymentSettingsScreen({super.key});
  @override
  State<PaymentSettingsScreen> createState() => _PaymentSettingsScreenState();
}

class _PaymentSettingsScreenState extends State<PaymentSettingsScreen> {
  final _repo = PaymentRepository();
  final _fields = {
    for (final method in [PaymentMethod.easypaisa, PaymentMethod.jazzcash])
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
      if (mounted)
        showMessage(
          context,
          actionError(e, 'Could not save payment settings.'),
        );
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
        if (snapshot.hasError)
          return Center(
            child: LoadFailure(
              'Could not load payment settings.',
              () => setState(() => _loading = _load()),
            ),
          );
        if (snapshot.connectionState != ConnectionState.done)
          return const Center(child: CircularProgressIndicator());
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text(demoPaymentNotice),
            const SizedBox(height: 12),
            const Text(
              'Your wallet details are shared during checkout for accepted bookings. Verification notices use your registered email.',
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
      if (mounted)
        showMessage(
          context,
          actionError(e, 'Could not update the payment. Please try again.'),
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<PaymentData?>(
    stream: _commission,
    builder: (context, commission) => StreamBuilder<PaymentData?>(
      stream: _lender,
      builder: (context, lender) {
        if (commission.hasError || lender.hasError)
          return const Text('Could not load payment records.');
        if ([commission, lender].any(
          (snapshot) => snapshot.connectionState == ConnectionState.waiting,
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
            checkout && PaymentRepository.ready(commission.data, lender.data);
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
        if (!checkout && commission.data == null && lender.data == null)
          return const SizedBox.shrink();
        return MehruCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                checkout ? 'Split checkout' : 'Payment receipt',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const Text(demoPaymentNotice),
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
                if (customer &&
                    checkout &&
                    [
                      PaymentStatus.awaitingPayment,
                      PaymentStatus.rejected,
                    ].contains(PaymentStatus.of(payment)))
                  MehruButton(
                    label: payment == null
                        ? 'Choose payment method'
                        : 'Resubmit payment',
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            _PaymentForm(booking: booking, part: part),
                      ),
                    ),
                  ),
                if (payment != null &&
                    (payment['recipientId'] == uid || customer))
                  PaymentReviewActions(payment: payment, closed: closed),
              ],
              if (!customer && checkout && lender.data == null)
                TextButton(
                  onPressed: _busy
                      ? null
                      : () => _run(() async {
                          await _repo.refreshCheckoutWallets(booking);
                          if (mounted)
                            showMessage(
                              context,
                              'Checkout wallet details updated.',
                            );
                        }),
                  child: const Text('Share current payment settings'),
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
                            await _run(() => _repo.receiveCash(booking.id));
                          }
                        },
                ),
              if (_busy) const LinearProgressIndicator(),
              if (ready && !_busy)
                TextButton(
                  onPressed: () => _run(() => _repo.confirmBooking(booking.id)),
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
                  if (context.mounted) showMessage(context, 'Receipt copied.');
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
  const _PaymentForm({required this.booking, required this.part});
  final RentalBooking booking;
  final PaymentComponent part;
  @override
  State<_PaymentForm> createState() => _PaymentFormState();
}

class _PaymentFormState extends State<_PaymentForm> {
  final _repo = PaymentRepository();
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _number = TextEditingController();
  final _reference = TextEditingController();
  late final _destination = widget.part == PaymentComponent.commission
      ? _repo.watchPlatform()
      : _repo.watchWallets(widget.booking.id);
  PaymentMethod? _method;
  Uint8List? _image;
  bool _checked = false;
  bool _busy = false;
  bool _saved = false;
  double? _progress;
  String? _email;
  int get _amount => widget.part == PaymentComponent.commission
      ? widget.booking.commission
      : widget.booking.lenderPayment;

  @override
  void dispose() {
    _name.dispose();
    _number.dispose();
    _reference.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    try {
      final bytes = await pickPrivatePhoto();
      if (bytes != null && mounted)
        setState(() {
          _image = bytes;
          _checked = false;
        });
    } catch (e) {
      if (mounted)
        showMessage(context, actionError(e, 'Could not select a screenshot.'));
    }
  }

  Future<void> _submit(PaymentMethod method) async {
    if (!_checked || _busy || !_form.currentState!.validate()) return;
    final image = _image;
    if (method != PaymentMethod.cash && image == null) {
      showMessage(context, 'Attach a screenshot before submitting.');
      return;
    }
    setState(() {
      _busy = true;
      _progress = null;
    });
    try {
      final email = await _repo.submit(
        booking: widget.booking,
        part: widget.part,
        method: method,
        sender: _name.text,
        phone: _number.text,
        reference: _reference.text,
        image: image,
        contentType: image == null ? null : photoContentType(image),
        onProgress: (value) {
          if (mounted) setState(() => _progress = value);
        },
      );
      if (mounted)
        setState(() {
          _email = email;
          _saved = true;
          _image = null;
        });
    } catch (e) {
      if (mounted)
        showMessage(
          context,
          actionError(
            e,
            'Could not submit payment. Check your connection and try again.',
          ),
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _compose() async {
    final subject = 'Mehru payment · ${widget.booking.id}';
    final body =
        'Booking reference: ${widget.booking.id}\nMethod: ${_method!.label}\nAmount: ${pkr(_amount)}\n\nOpen Mehru and review the payment in your verification queue or rental details. This payment is an academic simulation.';
    final uri = Uri(
      scheme: 'mailto',
      path: _email,
      query:
          'subject=${Uri.encodeComponent(subject)}&body=${Uri.encodeComponent(body)}',
    );
    try {
      if (await launchUrl(uri)) return;
    } catch (_) {
      // The device may lack a configured mail handler.
    }
    await Clipboard.setData(
      ClipboardData(text: '${_email ?? ''}\n$subject\n\n$body'),
    );
    if (mounted)
      showMessage(
        context,
        'Email draft copied. You can paste it into your mail app.',
      );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.part.label)),
    body: StreamBuilder<PaymentData?>(
      stream: _destination,
      builder: (context, snapshot) {
        if (_saved)
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const Icon(
                Icons.task_alt_outlined,
                size: 48,
                color: MehruColors.wine,
              ),
              const Text('Awaiting Verification', textAlign: TextAlign.center),
              const Text(
                'The recipient has an in-app notification. You can also send an email from your mail app.',
              ),
              if (_email?.isNotEmpty == true)
                TextButton.icon(
                  onPressed: _compose,
                  icon: const Icon(Icons.mail_outline),
                  label: const Text('Open email draft'),
                ),
              MehruButton(
                label: 'Back to rental',
                onPressed: () => Navigator.pop(context),
              ),
            ],
          );
        if (snapshot.connectionState == ConnectionState.waiting)
          return const Center(child: CircularProgressIndicator());
        final data = snapshot.data ?? const {};
        final methods = [
          for (final method in PaymentMethod.values)
            if (method == PaymentMethod.cash
                ? widget.part == PaymentComponent.lender
                : data[method.name] is Map &&
                      (widget.part != PaymentComponent.commission ||
                          data['verifierUid'] is String))
              method,
        ];
        final method = methods.contains(_method) ? _method : null;
        final account = data[method?.name] as Map?;
        final cash = method == PaymentMethod.cash;
        return Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                pkr(_amount),
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const Text(demoPaymentNotice),
              const SizedBox(height: 12),
              if (methods.isEmpty)
                const Text(
                  'Payment details are unavailable. Try again after the payment settings are configured.',
                ),
              for (final option in methods)
                ChoiceChip(
                  label: Text(option.label),
                  selected: method == option,
                  onSelected: _busy
                      ? null
                      : (_) {
                          setState(() {
                            _method = option;
                            _checked = false;
                          });
                        },
                ),
              if (account != null)
                ListTile(
                  title: Text('${account['name']}'),
                  subtitle: Text('${account['number']}'),
                  trailing: TextButton(
                    onPressed: () async {
                      await Clipboard.setData(
                        ClipboardData(text: '${account['number']}'),
                      );
                      if (context.mounted)
                        showMessage(context, 'Wallet number copied.');
                    },
                    child: const Text('Copy Number'),
                  ),
                ),
              if (method != null && !cash) ...[
                if (!_repo.evidence.scopedConfigured)
                  const Text(
                    'Private screenshot storage is unavailable. Digital proof cannot be submitted yet.',
                  ),
                TextFormField(
                  controller: _name,
                  enabled: !_busy,
                  onChanged: (_) {
                    if (_checked) setState(() => _checked = false);
                  },
                  maxLength: 80,
                  validator: Validators.validateFullName,
                  decoration: const InputDecoration(
                    labelText: 'Sender account holder name',
                  ),
                ),
                TextFormField(
                  controller: _number,
                  enabled: !_busy,
                  onChanged: (_) {
                    if (_checked) setState(() => _checked = false);
                  },
                  keyboardType: TextInputType.phone,
                  validator: Validators.validatePakistaniPhone,
                  decoration: const InputDecoration(
                    labelText: 'Sender wallet number',
                  ),
                ),
                TextFormField(
                  controller: _reference,
                  enabled: !_busy,
                  onChanged: (_) {
                    if (_checked) setState(() => _checked = false);
                  },
                  maxLength: 100,
                  validator: (text) => text?.trim().isNotEmpty == true
                      ? null
                      : 'Enter the transaction reference.',
                  decoration: const InputDecoration(
                    labelText: 'Transaction reference',
                  ),
                ),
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
                                _checked = false;
                              }),
                        child: const Text('Remove'),
                      ),
                  ],
                ),
              ],
              if (method != null) ...[
                CheckboxListTile(
                  value: _checked,
                  onChanged: _busy
                      ? null
                      : (value) => setState(() => _checked = value == true),
                  title: Text(
                    cash
                        ? 'I agree to pay the lender at collection in this simulation.'
                        : 'I confirm these simulated payment details are correct.',
                  ),
                ),
                if (_busy)
                  LinearProgressIndicator(
                    value: _progress == 1 ? null : _progress,
                  ),
                MehruButton(
                  label: cash
                      ? 'Request cash arrangement'
                      : 'Submit payment proof',
                  onPressed:
                      _busy ||
                          !_checked ||
                          !cash && !_repo.evidence.scopedConfigured
                      ? null
                      : () => _submit(method),
                ),
              ],
            ],
          ),
        );
      },
    ),
  );
}

Future<Uint8List?> pickPrivatePhoto() async {
  final file = await ImagePicker().pickImage(
    source: ImageSource.gallery,
    maxWidth: 1600,
    maxHeight: 1600,
    imageQuality: 85,
  );
  if (file == null) return null;
  if (await file.length() > 8 * 1024 * 1024)
    throw StateError('Choose an image under 8 MB.');
  final bytes = await file.readAsBytes();
  if (photoContentType(bytes) == null)
    throw StateError('Choose a JPEG, PNG or WebP image.');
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
          if (snapshot.hasError)
            return const Center(
              child: Text('Could not load the private photograph.'),
            );
          if (!snapshot.hasData)
            return const Center(child: CircularProgressIndicator());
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
      if (mounted)
        showMessage(context, actionError(e, 'Could not update this payment.'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _view() async {
    final proofId = p['proofId'] as String;
    final proof = await _repo.proof(_id, _part, proofId);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Private payment proof'),
        content: Text(
          '${proof['sender']}\n${proof['phone']}\nReference · ${proof['reference']}',
        ),
        actions: [
          TextButton(
            onPressed: !_repo.evidence.scopedConfigured
                ? null
                : () => showPrivateRentalImage(
                    dialogContext,
                    _repo.evidence.readScoped(
                      'payment-${_part.name}',
                      _id,
                      proofId,
                      proof['evidenceId'] as String,
                    ),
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
    if (reason != null && mounted)
      await _run(() => _repo.verify(_id, _part, rejection: reason));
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
    if (amount == null || amount < 0 || amount > (p['amount'] as int)) {
      showMessage(
        context,
        'Enter a refund between zero and ${pkr(p['amount'] as int)}.',
      );
      return;
    }
    final terms = await _textDialog(
      context,
      'Applicable cancellation terms',
      'Explain the agreed refund and settlement',
    );
    if (terms != null && mounted)
      await _run(
        () => _repo.recordCancellationRefund(
          _id,
          _part,
          amount: amount,
          terms: terms,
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
        if (widget.closed && refundable && refund == null) ...[
          const Text('Cancellation refund review is pending.'),
          if (recipient)
            TextButton(
              onPressed: _busy ? null : _refund,
              child: const Text('Record agreed refund'),
            ),
        ],
        if (refund != null) ...[
          Text('Refund obligation · ${pkr(refund['amount'] as int)}'),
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

class CommissionVerificationScreen extends StatefulWidget {
  const CommissionVerificationScreen({super.key, this.paymentId});
  final String? paymentId;

  @override
  State<CommissionVerificationScreen> createState() =>
      _CommissionVerificationScreenState();
}

class _CommissionVerificationScreenState
    extends State<CommissionVerificationScreen> {
  final _repo = PaymentRepository();
  late final _queue = _repo.watchCommissionQueue();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Commission verification')),
    body: StreamBuilder<QuerySnapshot<PaymentData>>(
      stream: _queue,
      builder: (context, snapshot) {
        if (snapshot.hasError)
          return const Center(
            child: Text(
              'Commission verification is unavailable for this account.',
            ),
          );
        if (!snapshot.hasData)
          return const Center(child: CircularProgressIndicator());
        final all = snapshot.data!.docs;
        final docs = [
          ...all.where((d) => d.id == widget.paymentId),
          ...all.where((d) => d.id != widget.paymentId),
        ];
        if (docs.isEmpty)
          return const Center(
            child: Text('No commission proofs have arrived.'),
          );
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
    final gross = completed.fold<int>(
      0,
      (sum, booking) => sum + booking.rentalAmount,
    );
    final commission = completed.fold<int>(
      0,
      (sum, booking) => sum + booking.commission,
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
