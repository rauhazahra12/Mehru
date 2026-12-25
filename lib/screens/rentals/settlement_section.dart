import 'dart:typed_data';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../core/utils/photo_format.dart';
import '../../models/rental_booking.dart';
import '../../models/rental_payment.dart';
import '../../repositories/payment_repository.dart';
import '../../widgets/mehru_button.dart';
import '../../widgets/mehru_card.dart';
import '../../widgets/rental_ui.dart';
import 'payment_screens.dart';

class SettlementSection extends StatefulWidget {
  const SettlementSection({super.key, required this.booking});
  final RentalBooking booking;
  @override
  State<SettlementSection> createState() => _SettlementSectionState();
}

class _SettlementSectionState extends State<SettlementSection> {
  final _repository = PaymentRepository();
  late final _stream = _repository.watchCharges(widget.booking.id);
  late final _central = _repository.watchPayment(
    widget.booking.id,
    PaymentComponent.central,
  );
  bool _busy = false;

  Future<void> _run(Future<void> Function() operation) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await operation();
    } catch (e) {
      if (mounted) {
        showMessage(
          context,
          actionError(e, 'Could not update the settlement.'),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<PaymentData?>(
    stream: _stream,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return const Text('Could not load the settlement.');
      }
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const LinearProgressIndicator();
      }
      final booking = widget.booking;
      final hasDeposit = booking.deposit > 0;
      final lender = FirebaseAuth.instance.currentUser?.uid == booking.lenderId;
      final record = snapshot.data;
      final items = record?['items'] as Map? ?? const {};
      final accepted = record?['accepted'] as List? ?? const [];
      final disputed = record?['disputed'] as List? ?? const [];
      final responded = record?['respondedAt'] != null;
      final settled = record?['settledAt'] != null;
      final completed = record?['confirmedAt'] != null;
      final open = booking.status == RentalStatus.returned;
      final totals = SettlementAmounts.fromRecords(
        booking.rentalAmount,
        booking.deposit,
        record,
      );
      return MehruCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Additional charges and settlement',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            if (record == null)
              Text(
                hasDeposit
                    ? 'The lender can propose itemized charges or begin a full deposit refund.'
                    : 'The lender can propose itemized charges after return.',
              ),
            for (final type in ChargeType.values)
              if (items[type.name] case final Map item)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('${type.label} · ${pkr(item['amount'] as int)}'),
                  subtitle: Text(
                    '${item['reason']}${accepted.contains(type.name)
                        ? '\nAgreed'
                        : disputed.contains(type.name)
                        ? '\nDisputed'
                        : ''}',
                  ),
                  trailing:
                      item['evidence'] is String &&
                          _repository.evidence.scopedConfigured
                      ? IconButton(
                          tooltip: 'View private charge evidence',
                          onPressed: () => showPrivateRentalImage(
                            context,
                            _repository.evidence.readScoped(
                              'charge',
                              booking.id,
                              type.name,
                              item['evidence'] as String,
                            ),
                          ),
                          icon: const Icon(Icons.photo_outlined),
                        )
                      : null,
                ),
            if (record != null && items.isEmpty)
              const Text('No additional charges proposed.'),
            if (disputed.isNotEmpty)
              Text(
                'Disputed charges are saved for support. ${record?['disputeReason']}',
              ),
            if (responded) ...[
              Text('Agreed charges · ${pkr(totals.charges)}'),
              if (hasDeposit) ...[
                Text('Deposit deduction · ${pkr(totals.deduction)}'),
                Text('Deposit refund · ${pkr(totals.refund)}'),
              ],
              Text('Outstanding amount · ${pkr(totals.outstanding)}'),
              Text('Final rental expense · ${pkr(totals.finalExpense)}'),
            ],
            if (open && !lender && record != null && !responded)
              MehruButton(
                label: 'Review proposed charges',
                onPressed: _busy
                    ? null
                    : () async {
                        final response =
                            await showDialog<
                              (List<String>, List<String>, String)
                            >(
                              context: context,
                              builder: (_) => _ChargeResponse(
                                items: items,
                                hasDeposit: hasDeposit,
                              ),
                            );
                        if (response != null) {
                          await _run(
                            () => _repository.respondToCharges(
                              booking,
                              response.$1,
                              response.$2,
                              response.$3,
                            ),
                          );
                        }
                      },
              ),
            if (open && lender && record == null)
              MehruButton(
                label: 'Review additional charges',
                onPressed: _busy
                    ? null
                    : () async {
                        await showDialog<void>(
                          context: context,
                          barrierDismissible: false,
                          builder: (_) => _ChargeProposal(
                            booking: booking,
                            repository: _repository,
                          ),
                        );
                      },
              ),
            if (open &&
                lender &&
                responded &&
                disputed.isEmpty &&
                !settled &&
                !booking.isCentralPayment)
              MehruButton(
                label: 'Record refund and settlement',
                onPressed: _busy
                    ? null
                    : () async {
                        if (await confirmAction(
                          context,
                          'Record settlement?',
                          'Confirm the simulated deposit refund and any outstanding amount were settled as shown.',
                        )) {
                          await _run(
                            () => _repository.settle(
                              booking.id,
                              acknowledge: false,
                            ),
                          );
                        }
                      },
              ),
            if (booking.isCentralPayment &&
                open &&
                responded &&
                disputed.isEmpty &&
                !settled)
              Text(
                hasDeposit
                    ? 'Mehru will record the agreed refund and any additional lender transfer.'
                    : 'Mehru will record any agreed additional charges.',
              ),
            if (booking.isCentralPayment &&
                open &&
                !lender &&
                settled &&
                !completed)
              StreamBuilder<PaymentData?>(
                stream: _central,
                builder: (context, payment) {
                  final record = payment.data?['finalSettlement'] as Map?;
                  if (record?['status'] == 'outstanding') {
                    return const Text(
                      'Mehru still needs to record the outstanding charges.',
                    );
                  }
                  if (record?['status'] != 'recorded') {
                    return const SizedBox.shrink();
                  }
                  return MehruButton(
                    label: 'Acknowledge final settlement',
                    onPressed: _busy
                        ? null
                        : () async {
                            if (await confirmAction(
                              context,
                              'Acknowledge final settlement?',
                              hasDeposit
                                  ? 'Confirm the recorded deposit refund and agreed transfers.'
                                  : 'Confirm the recorded settlement.',
                            )) {
                              await _run(
                                () => _repository.settle(
                                  booking.id,
                                  acknowledge: true,
                                ),
                              );
                            }
                          },
                  );
                },
              ),
            if (!booking.isCentralPayment &&
                open &&
                !lender &&
                settled &&
                !completed)
              MehruButton(
                label: 'Confirm settlement received',
                onPressed: _busy
                    ? null
                    : () async {
                        if (await confirmAction(
                          context,
                          'Confirm settlement received?',
                          'Confirm that the refund and agreed additional charges have been settled in the simulation.',
                        )) {
                          await _run(
                            () => _repository.settle(
                              booking.id,
                              acknowledge: true,
                            ),
                          );
                        }
                      },
              ),
            if (completed) const Text('Final settlement confirmed.'),
            if (_busy) const LinearProgressIndicator(),
          ],
        ),
      );
    },
  );
}

class _ChargeProposal extends StatefulWidget {
  const _ChargeProposal({required this.booking, required this.repository});
  final RentalBooking booking;
  final PaymentRepository repository;

  @override
  State<_ChargeProposal> createState() => _ChargeProposalState();
}

class _ChargeProposalState extends State<_ChargeProposal> {
  final _form = GlobalKey<FormState>();
  final _amounts = <ChargeType, String>{};
  final _reasons = <ChargeType, String>{};
  final _photos = <ChargeType, Uint8List>{};
  final _selected = <ChargeType>{};
  bool _busy = false;

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      final items = <String, Map<String, dynamic>>{};
      for (final type in _selected) {
        final photo = _photos[type];
        items[type.name] = {
          'amount': int.parse(_amounts[type]!),
          'reason': _reasons[type]!.trim(),
          if (photo != null)
            'evidence': await widget.repository.evidence.uploadScoped(
              scope: 'charge',
              bookingId: widget.booking.id,
              reference: type.name,
              bytes: photo,
              contentType: photoContentType(photo)!,
            ),
        };
      }
      await widget.repository.proposeCharges(widget.booking, items);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        showMessage(context, actionError(e, 'Could not submit the proposal.'));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pick(ChargeType type) async {
    try {
      final image = await pickPrivatePhoto();
      if (image != null && mounted) setState(() => _photos[type] = image);
    } catch (e) {
      if (mounted) {
        showMessage(context, actionError(e, 'Could not select evidence.'));
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: AlertDialog(
      title: const Text('Propose additional charges'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Form(
            key: _form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Enter documented charges only. Leave all items blank if there are no charges.',
                ),
                for (final type in ChargeType.values) ...[
                  CheckboxListTile(
                    title: Text(type.label),
                    value: _selected.contains(type),
                    onChanged: _busy
                        ? null
                        : (value) => setState(() {
                            if (value == true) {
                              _selected.add(type);
                            } else {
                              _selected.remove(type);
                            }
                          }),
                  ),
                  if (_selected.contains(type)) ...[
                    TextFormField(
                      initialValue: _amounts[type],
                      enabled: !_busy,
                      onChanged: (value) => _amounts[type] = value.trim(),
                      validator: (value) {
                        final amount = int.tryParse(value?.trim() ?? '');
                        return amount == null ||
                                amount <= 0 ||
                                amount > 10000000
                            ? 'Enter a valid PKR amount.'
                            : null;
                      },
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Amount in PKR',
                      ),
                    ),
                    TextFormField(
                      initialValue: _reasons[type],
                      enabled: !_busy,
                      onChanged: (value) => _reasons[type] = value,
                      validator: (value) => value?.trim().isNotEmpty == true
                          ? null
                          : 'Explain this charge.',
                      maxLength: 500,
                      decoration: const InputDecoration(
                        labelText: 'Explanation',
                      ),
                    ),
                    if (_photos[type] case final Uint8List image)
                      Image.memory(image, height: 100),
                    if (widget.repository.evidence.scopedConfigured)
                      TextButton.icon(
                        onPressed: _busy ? null : () => _pick(type),
                        icon: const Icon(Icons.add_a_photo_outlined),
                        label: Text(
                          _photos.containsKey(type)
                              ? 'Replace evidence'
                              : 'Add private evidence',
                        ),
                      ),
                  ],
                ],
                if (_busy) const LinearProgressIndicator(),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: const Text('Back'),
        ),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: const Text('Send for review'),
        ),
      ],
    ),
  );
}

class _ChargeResponse extends StatefulWidget {
  const _ChargeResponse({required this.items, required this.hasDeposit});
  final bool hasDeposit;
  final Map items;
  @override
  State<_ChargeResponse> createState() => _ChargeResponseState();
}

class _ChargeResponseState extends State<_ChargeResponse> {
  final _answers = <String, bool>{};
  String _reason = '';

  @override
  Widget build(BuildContext context) {
    final accepted = _answers.entries
        .where((entry) => entry.value)
        .map((entry) => entry.key)
        .toList();
    final disputed = _answers.entries
        .where((entry) => !entry.value)
        .map((entry) => entry.key)
        .toList();
    final ready =
        _answers.length == widget.items.length &&
        (disputed.isEmpty || _reason.isNotEmpty);
    return AlertDialog(
      title: const Text('Review additional charges'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (widget.items.isEmpty)
                Text(
                  widget.hasDeposit
                      ? 'You are agreeing to a full deposit refund.'
                      : 'There are no additional charges to review.',
                ),
              for (final key in widget.items.keys.cast<String>()) ...[
                Text(
                  '${ChargeType.values.byName(key).label} · ${pkr(widget.items[key]['amount'] as int)}',
                ),
                Text('${widget.items[key]['reason']}'),
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('Accept'),
                      selected: _answers[key] == true,
                      onSelected: (_) => setState(() => _answers[key] = true),
                    ),
                    ChoiceChip(
                      label: const Text('Dispute'),
                      selected: _answers[key] == false,
                      onSelected: (_) => setState(() => _answers[key] = false),
                    ),
                  ],
                ),
              ],
              if (disputed.isNotEmpty)
                TextField(
                  maxLength: 500,
                  onChanged: (value) => setState(() => _reason = value.trim()),
                  decoration: const InputDecoration(
                    labelText: 'Reason for dispute',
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
          onPressed: ready
              ? () => Navigator.pop(context, (
                  accepted,
                  disputed,
                  disputed.isEmpty ? '' : _reason,
                ))
              : null,
          child: const Text('Submit response'),
        ),
      ],
    );
  }
}
