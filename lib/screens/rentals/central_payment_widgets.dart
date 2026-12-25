part of 'payment_screens.dart';

class _CentralBookingPayment extends StatefulWidget {
  const _CentralBookingPayment({required this.booking});
  final RentalBooking booking;

  @override
  State<_CentralBookingPayment> createState() => _CentralBookingPaymentState();
}

class _CentralBookingPaymentState extends State<_CentralBookingPayment> {
  final _repo = PaymentRepository();
  late final _payment = _repo.watchPayment(
    widget.booking.id,
    PaymentComponent.central,
  );
  bool _busy = false;

  Future<void> _respond({required bool dispute}) async {
    String? issue;
    if (dispute) {
      issue = await _textDialog(
        context,
        'Report a payout issue',
        'Describe the issue',
      );
      if (issue == null || !mounted) return;
    } else if (!await confirmAction(
      context,
      'Acknowledge payout?',
      'Confirm that you received the simulated lender payout.',
    )) {
      return;
    }
    if (!mounted) return;
    setState(() => _busy = true);
    try {
      await _repo.respondToPayout(widget.booking.id, issue: issue);
    } catch (e) {
      if (mounted) {
        showMessage(
          context,
          actionError(e, 'Could not record your payout response.'),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<PaymentData?>(
    stream: _payment,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return const Text('Could not load the Mehru payment.');
      }
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const LinearProgressIndicator();
      }
      final booking = widget.booking;
      final payment = snapshot.data;
      final uid = FirebaseAuth.instance.currentUser?.uid;
      final customer = uid == booking.customerId;
      final active =
          booking.status == RentalStatus.awaitingPayment && !booking.canExpire;
      final closed = [
        RentalStatus.cancelled,
        RentalStatus.expired,
      ].contains(booking.status);
      if (!active && payment == null) return const SizedBox.shrink();
      final status = PaymentStatus.of(payment);
      final payout = payment?['payout'] as Map?;
      final finalSettlement = payment?['finalSettlement'] as Map?;
      return MehruCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              active ? 'Pay Mehru' : 'Mehru payment receipt',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Text('Rental amount · ${pkr(booking.rentalAmount)}'),
            if (booking.deposit > 0)
              Text('Refundable security deposit · ${pkr(booking.deposit)}'),
            Text('Payment status · ${status.label}'),
            if (payment?['rejectionReason'] case final String reason)
              Text('Reason · $reason'),
            if (active) const Text(centralCheckoutPolicy),
            if (active &&
                customer &&
                [
                  PaymentStatus.awaitingPayment,
                  PaymentStatus.rejected,
                ].contains(status))
              MehruButton(
                label: payment == null
                    ? 'Open checkout'
                    : 'Resubmit payment proof',
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => _PaymentForm(
                      booking: booking,
                      part: PaymentComponent.central,
                    ),
                  ),
                ),
              ),
            if (payment != null && customer)
              PaymentReviewActions(payment: payment, closed: closed),
            if (payment != null && (customer || uid == booking.lenderId))
              Wrap(
                children: [
                  TextButton(
                    onPressed: () => openSafetyPage(
                      context,
                      SafetyCaseForm(
                        kind: 'booking',
                        reference: booking.id,
                        booking: booking,
                        relatedRecord: '${booking.id}_central',
                      ),
                    ),
                    child: Text(
                      customer
                          ? 'Raise a payment dispute'
                          : 'Raise a payout dispute',
                    ),
                  ),
                  if (finalSettlement != null)
                    TextButton(
                      onPressed: () => openSafetyPage(
                        context,
                        SafetyCaseForm(
                          kind: 'booking',
                          reference: booking.id,
                          booking: booking,
                          relatedRecord: '${booking.id}/financials/settlement',
                        ),
                      ),
                      child: const Text('Raise a settlement dispute'),
                    ),
                ],
              ),
            if (payment != null && !customer) ...[
              const Divider(),
              Text('Net lender earnings · ${pkr(booking.lenderEarnings)}'),
              Text('Mehru commission · ${pkr(booking.commission)}'),
              Text('Payout · ${payoutStatusLabel(payout)}'),
              if (payout?['issue'] case final String issue)
                Text('Reported issue · $issue'),
              if (payout?['transferDate'] case final int day)
                Text('Transfer date · ${RentalDate.label(day)}'),
              if (payout?['reference'] case final String reference)
                Text('Transfer reference · $reference'),
              if (payout?['evidence'] case final String evidenceId)
                TextButton(
                  onPressed: !_repo.evidence.scopedConfigured
                      ? null
                      : () => showPrivateRentalImage(
                          context,
                          _repo.evidence.readScoped(
                            'lender-payout',
                            booking.id,
                            'initial',
                            evidenceId,
                          ),
                        ),
                  child: const Text('View private payout evidence'),
                ),
              if (payout?['status'] == 'sent')
                Wrap(
                  spacing: 8,
                  children: [
                    FilledButton(
                      onPressed: _busy ? null : () => _respond(dispute: false),
                      child: const Text('Acknowledge receipt'),
                    ),
                    TextButton(
                      onPressed: _busy ? null : () => _respond(dispute: true),
                      child: const Text('Report a payout issue'),
                    ),
                  ],
                ),
            ],
            if (payment?['depositRefundStatus'] case final String refundStatus
                when booking.deposit > 0)
              Text(
                'Deposit refund · ${switch (refundStatus) {
                  'sent' => 'Recorded',
                  'received' => 'Acknowledged',
                  _ => 'None due',
                }}',
              ),
            if (finalSettlement != null)
              Text(
                'Final settlement · ${switch (finalSettlement['status']) {
                  'outstanding' => 'Outstanding charges pending',
                  'confirmed' => 'Confirmed',
                  _ => 'Recorded',
                }}',
              ),
            if (payment != null)
              TextButton.icon(
                icon: const Icon(Icons.receipt_long_outlined),
                label: const Text('Copy receipt'),
                onPressed: () async {
                  await Clipboard.setData(
                    ClipboardData(
                      text: [
                        'Mehru · Payment receipt',
                        booking.id,
                        booking.title,
                        'Rental ${pkr(booking.rentalAmount)}',
                        if (booking.deposit > 0)
                          'Refundable deposit ${pkr(booking.deposit)}',
                        'Payment to Mehru ${pkr(booking.total)} · ${status.label}',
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
  );
}

class _CentralFinanceActions extends StatefulWidget {
  const _CentralFinanceActions({super.key, required this.payment});
  final PaymentData payment;
  @override
  State<_CentralFinanceActions> createState() => _CentralFinanceActionsState();
}

class _CentralFinanceActionsState extends State<_CentralFinanceActions> {
  final _repo = PaymentRepository();
  String get _id => widget.payment['bookingId'] as String;
  late final _wallets = _repo.watchWallets(_id);
  late final _charges = _repo.watchCharges(_id);
  bool _busy = false;

  Future<void> _run(Future<void> Function() operation) async {
    if (_busy || !mounted) return;
    setState(() => _busy = true);
    try {
      await operation();
    } catch (e) {
      if (mounted) {
        showMessage(
          context,
          actionError(e, 'Could not record the simulated transfer.'),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _recordPayout() async {
    final eligibleAt = widget.payment['payoutEligibleAt'] as Timestamp;
    final result = await showDialog<(String, DateTime, Uint8List?)>(
      context: context,
      builder: (_) => _PayoutDialog(
        allowEvidence: _repo.evidence.scopedConfigured,
        eligibleAt: eligibleAt,
      ),
    );
    if (result == null || !mounted) return;
    await _run(
      () => _repo.recordPayout(_id, result.$1, result.$2, image: result.$3),
    );
  }

  Future<void> _recordSettlement(SettlementAmounts totals) async {
    String? refund, charges;
    if (totals.refund > 0) {
      refund = await _textDialog(
        context,
        'Record deposit refund',
        'Simulated customer refund reference',
      );
      if (refund == null || !mounted) return;
    }
    if (totals.deduction > 0) {
      charges = await _textDialog(
        context,
        'Record additional lender payment',
        'Simulated lender transfer reference',
      );
      if (charges == null || !mounted) return;
    }
    if (!await confirmAction(
      context,
      'Record these transfers?',
      'Confirm that the simulated refund and agreed payout shown here were recorded.',
    )) {
      return;
    }
    await _run(
      () => _repo.recordCentralSettlement(
        _id,
        refundRef: refund,
        chargeRef: charges,
      ),
    );
  }

  Future<void> _recordOutstanding() async {
    final reference = await _textDialog(
      context,
      'Record outstanding settlement',
      'Simulated transfer reference',
    );
    if (reference != null) {
      await _run(() => _repo.closeOutstanding(_id, reference));
    }
  }

  Future<void> _email(
    String subject,
    String detail, {
    String? recipient,
  }) async {
    final opened = await composeMehruEmail(
      recipient: recipient,
      subject: 'Mehru · $subject',
      body:
          'Booking reference: $_id\n$detail\n\nOpen Mehru to review the record. This transfer is an academic simulation.',
    );
    if (mounted && !opened) {
      showMessage(context, 'Email draft copied. Paste it into your mail app.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final payment = widget.payment;
    final payout = payment['payout'] as Map?;
    final settlement = payment['finalSettlement'] as Map?;
    final refund = payment['refund'] as Map?;
    final deposit = payment['deposit'] as int;
    final held = settlement != null || refund != null ? 0 : deposit;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Divider(),
        Text(
          payment['lenderName'] as String,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        Text('Verified customer payment · ${pkr(payment['amount'] as int)}'),
        Text('Mehru commission · ${pkr(payment['commission'] as int)}'),
        Text(
          'Lender payout · ${pkr(payment['lenderEarnings'] as int)} · ${payoutStatusLabel(payout)}',
        ),
        if (deposit > 0) Text('Deposit balance · ${pkr(held)}'),
        StreamBuilder<PaymentData?>(
          stream: _wallets,
          builder: (context, snapshot) {
            final wallet = snapshot.data?['easypaisa'] as Map?;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (wallet != null)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('${wallet['name']}'),
                    subtitle: Text('Easypaisa · ${wallet['number']}'),
                    trailing: TextButton(
                      onPressed: () async {
                        await Clipboard.setData(
                          ClipboardData(text: '${wallet['number']}'),
                        );
                        if (context.mounted) {
                          showMessage(context, 'Payout number copied.');
                        }
                      },
                      child: const Text('Copy Number'),
                    ),
                  ),
                if (wallet == null &&
                    snapshot.connectionState != ConnectionState.waiting)
                  const Text('Payout wallet details are unavailable.'),
                if (payment['payoutEligibleAt'] == null &&
                    payment['refundReviewAt'] == null)
                  const Text(
                    'Payout opens after both collection checklists are complete.',
                  ),
                if (payment['payoutEligibleAt'] != null &&
                    payout == null &&
                    payment['refundReviewAt'] == null)
                  FilledButton(
                    onPressed: _busy || wallet == null ? null : _recordPayout,
                    child: const Text('Record lender payout'),
                  ),
                if (payout != null) ...[
                  Text(
                    'Reference · ${payout['reference']} · ${RentalDate.label(payout['transferDate'] as int)}',
                  ),
                  if (payout['issue'] case final String issue)
                    Text('Payout issue · $issue'),
                  if (payout['evidence'] case final String evidence)
                    TextButton(
                      onPressed: !_repo.evidence.scopedConfigured
                          ? null
                          : () => showPrivateRentalImage(
                              context,
                              _repo.evidence.readScoped(
                                'lender-payout',
                                _id,
                                'initial',
                                evidence,
                              ),
                            ),
                      child: const Text('View private payout evidence'),
                    ),
                  TextButton(
                    onPressed: () => _email(
                      'Lender payout recorded',
                      'Simulated lender payout: ${pkr(payment['lenderEarnings'] as int)}.',
                      recipient: snapshot.data?['email'] as String?,
                    ),
                    child: const Text('Draft lender payout email'),
                  ),
                ],
              ],
            );
          },
        ),
        if (payment['refundReviewAt'] == null)
          StreamBuilder<PaymentData?>(
            stream: _charges,
            builder: (context, snapshot) {
              final record = snapshot.data;
              if (record == null || record['respondedAt'] == null) {
                return const SizedBox.shrink();
              }
              if ((record['disputed'] as List).isNotEmpty) {
                return const Text(
                  'Settlement is paused while charges are disputed.',
                );
              }
              final totals = SettlementAmounts.fromRecords(
                payment['rentalAmount'] as int,
                deposit,
                record,
              );
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Divider(),
                  if (deposit > 0) ...[
                    Text('Customer refund · ${pkr(totals.refund)}'),
                    Text(
                      'Additional lender payment from deposit · ${pkr(totals.deduction)}',
                    ),
                  ],
                  Text('Outstanding charges · ${pkr(totals.outstanding)}'),
                  if (settlement == null)
                    FilledButton(
                      onPressed: _busy ? null : () => _recordSettlement(totals),
                      child: const Text('Record settlement'),
                    ),
                  if (settlement?['status'] == 'outstanding')
                    TextButton(
                      onPressed: _busy ? null : _recordOutstanding,
                      child: const Text('Record outstanding settlement'),
                    ),
                  if (settlement != null && totals.refund > 0)
                    TextButton(
                      onPressed: () => _email(
                        'Deposit settlement recorded',
                        'Recorded customer deposit refund: ${pkr(totals.refund)}.',
                      ),
                      child: const Text('Draft customer refund email'),
                    ),
                ],
              );
            },
          ),
        if (refund != null)
          TextButton(
            onPressed: () => _email(
              'Cancellation refund recorded',
              'Recorded refund: ${pkr(refund['amount'] as int)}.',
            ),
            child: const Text('Draft cancellation refund email'),
          ),
        TextButton(
          onPressed: () => _email(
            'Payment verified',
            'The simulated Easypaisa payment of ${pkr(payment['amount'] as int)} was verified.',
          ),
          child: const Text('Draft verification email'),
        ),
        if (_busy) const LinearProgressIndicator(),
      ],
    );
  }
}

class _StudioPayoutRow extends StatefulWidget {
  const _StudioPayoutRow({super.key, required this.booking});
  final RentalBooking booking;
  @override
  State<_StudioPayoutRow> createState() => _StudioPayoutRowState();
}

class _StudioPayoutRowState extends State<_StudioPayoutRow> {
  late final _stream = PaymentRepository().watchPayment(
    widget.booking.id,
    PaymentComponent.central,
  );
  @override
  Widget build(BuildContext context) => StreamBuilder<PaymentData?>(
    stream: _stream,
    builder: (context, snapshot) {
      final payout = snapshot.data?['payout'] as Map?;
      final status = snapshot.hasError
          ? 'Unavailable'
          : payoutStatusLabel(payout);
      return ListTile(
        title: Text(widget.booking.title),
        subtitle: Text('${pkr(widget.booking.lenderEarnings)} · $status'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) =>
                RentalDetailsScreen(id: widget.booking.id, lender: true),
          ),
        ),
      );
    },
  );
}

class _PayoutDialog extends StatefulWidget {
  const _PayoutDialog({required this.allowEvidence, required this.eligibleAt});
  final bool allowEvidence;
  final Timestamp eligibleAt;
  @override
  State<_PayoutDialog> createState() => _PayoutDialogState();
}

class _PayoutDialogState extends State<_PayoutDialog> {
  String _reference = '';
  DateTime? _date;
  Uint8List? _image;
  bool _confirmed = false;

  Future<void> _pick() async {
    try {
      final image = await pickPrivatePhoto();
      if (mounted && image != null) setState(() => _image = image);
    } catch (e) {
      if (mounted) {
        showMessage(context, actionError(e, 'Could not select evidence.'));
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Record lender payout'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(demoPaymentNotice),
          TextField(
            maxLength: 80,
            onChanged: (text) => setState(() {
              _reference = text.trim();
              _confirmed = false;
            }),
            decoration: const InputDecoration(
              labelText: 'Simulated transfer reference',
            ),
          ),
          TextButton(
            onPressed: () async {
              final today = RentalDate.asDate(RentalDate.today);
              final eligibleDay = RentalDate.fromDate(
                widget.eligibleAt.toDate().toUtc().add(
                  const Duration(hours: 5),
                ),
              );
              final date = await showDatePicker(
                context: context,
                firstDate: RentalDate.asDate(eligibleDay),
                lastDate: today,
                initialDate: _date ?? today,
              );
              if (date != null && mounted) {
                setState(() {
                  _date = date;
                  _confirmed = false;
                });
              }
            },
            child: Text(
              _date == null
                  ? 'Choose transfer date'
                  : RentalDate.label(RentalDate.fromDate(_date!)),
            ),
          ),
          if (_image case final Uint8List image)
            Image.memory(image, height: 90),
          if (widget.allowEvidence)
            TextButton(
              onPressed: _pick,
              child: Text(
                _image == null ? 'Add private evidence' : 'Replace evidence',
              ),
            ),
          CheckboxListTile(
            value: _confirmed,
            onChanged: (value) => setState(() => _confirmed = value == true),
            title: const Text(
              'I confirm the manual simulated transfer was recorded.',
            ),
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
        onPressed: !_confirmed || _reference.isEmpty || _date == null
            ? null
            : () => Navigator.pop(context, (_reference, _date!, _image)),
        child: const Text('Mark Payout as Sent'),
      ),
    ],
  );
}
