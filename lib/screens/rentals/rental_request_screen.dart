import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/lender_profile.dart';
import '../../models/outfit.dart';
import '../../models/rental_booking.dart';
import '../../providers/auth_provider.dart';
import '../../providers/rental_provider.dart';
import '../../widgets/mehru_button.dart';
import '../../widgets/rental_ui.dart';
import 'availability_calendar.dart';
import 'rental_screens.dart';

enum _DateField { event, collection, returnDate }

class RentalRequestScreen extends StatefulWidget {
  const RentalRequestScreen({super.key, required this.outfit});
  final Outfit outfit;

  @override
  State<RentalRequestScreen> createState() => _RentalRequestScreenState();
}

class _RentalRequestScreenState extends State<RentalRequestScreen> {
  late Future<LenderProfile> _lender;
  late Stream<Map<int, RentalDayKind>> _availability;
  final _note = TextEditingController();
  _DateField _field = _DateField.event;
  int? _event, _start, _end, _collection, _return;
  bool _accepted = false, _submitting = false;

  @override
  void initState() {
    super.initState();
    _connect();
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _connect() {
    final repository = context.read<RentalProvider>().repository;
    _lender = repository.lenderProfile(widget.outfit.lenderId);
    _availability = repository.watchAvailability(widget.outfit.id);
  }

  void _select(int day) => setState(() {
    switch (_field) {
      case _DateField.event:
        _event = day;
        _field = _DateField.collection;
      case _DateField.collection:
        _start = day;
        _field = _DateField.returnDate;
      case _DateField.returnDate:
        _end = day;
    }
    _accepted = false;
  });

  Future<void> _time({required bool returning}) async {
    final value = returning ? _return : _collection;
    final selected = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: (value ?? 720) ~/ 60,
        minute: (value ?? 720) % 60,
      ),
    );
    if (mounted && selected != null)
      setState(() {
        final minute = selected.hour * 60 + selected.minute;
        if (returning) {
          _return = minute;
        } else {
          _collection = minute;
        }
        _accepted = false;
      });
  }

  Future<void> _submit(RentalQuote quote) async {
    final auth = context.read<AuthProvider>();
    if (auth.firebaseUser?.emailVerified != true ||
        auth.userProfile?.profileCompleted != true) {
      showMessage(
        context,
        'Verify your email and complete your profile to request a rental.',
      );
      return;
    }
    setState(() => _submitting = true);
    try {
      final id = await context.read<RentalProvider>().repository.request(
        quote,
        note: _note.text,
        accepted: _accepted,
      );
      if (!mounted) return;
      showMessage(context, 'Rental request sent.');
      await Navigator.pushReplacement(
        context,
        MaterialPageRoute<void>(
          builder: (_) => RentalDetailsScreen(id: id, lender: false),
        ),
      );
    } catch (error) {
      debugPrint('Rental request: $error');
      if (mounted)
        showMessage(
          context,
          actionError(error, 'Could not send your rental request. Try again.'),
        );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Widget _dateChip(_DateField field, String label, int? date) => ChoiceChip(
    selected: _field == field,
    label: Text(date == null ? label : '$label · ${RentalDate.label(date)}'),
    onSelected: (_) => setState(() => _field = field),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Request rental')),
    body: FutureBuilder<LenderProfile>(
      future: _lender,
      builder: (context, lender) => StreamBuilder<Map<int, RentalDayKind>>(
        stream: _availability,
        builder: (context, calendar) {
          if (lender.hasError || calendar.hasError)
            return Center(
              child: LoadFailure(
                'Could not load rental terms and availability.',
                () => setState(_connect),
              ),
            );
          if (!lender.hasData || !calendar.hasData)
            return const Center(child: CircularProgressIndicator());
          final locks = calendar.data!;
          final period =
              [_event, _start, _end, _collection, _return].contains(null)
              ? null
              : RentalPeriod(
                  event: _event!,
                  start: _start!,
                  end: _end!,
                  collectionMinute: _collection!,
                  returnMinute: _return!,
                );
          final storefront = lender.data!;
          final quote = period == null
              ? null
              : RentalQuote(widget.outfit, storefront, period);
          final policyQuote =
              quote ??
              RentalQuote(
                widget.outfit,
                storefront,
                const RentalPeriod(
                  event: 0,
                  start: 0,
                  end: 0,
                  collectionMinute: 0,
                  returnMinute: 0,
                ),
              );
          String? error;
          if (quote != null) {
            try {
              quote.validate();
              if (quote.period
                  .reservedDays(quote.buffer)
                  .any(locks.containsKey)) {
                error = 'The rental or cleaning period overlaps an unavailable date.';
              }
            } on StateError catch (e) {
              error = e.message;
            }
          }
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: AbsorbPointer(
                absorbing: _submitting,
                child: ListView(
                  padding: const EdgeInsets.all(20),
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  children: [
                    Text(
                      widget.outfit.title,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    Text(
                      'In-person collection and return · ${storefront.city}',
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 6,
                      children: [
                        _dateChip(_DateField.event, 'Event', _event),
                        _dateChip(_DateField.collection, 'Collection', _start),
                        _dateChip(_DateField.returnDate, 'Return', _end),
                      ],
                    ),
                    AvailabilityCalendar(
                      locks: locks,
                      onSelect: _select,
                      start: _start,
                      end: _end,
                      event: _event,
                    ),
                    ListTile(
                      title: const Text('Preferred collection time'),
                      subtitle: Text(
                        _collection == null
                            ? 'Choose time (PKT)'
                            : RentalDate.timeLabel(_collection!),
                      ),
                      leading: const Icon(Icons.schedule),
                      onTap: () => _time(returning: false),
                    ),
                    ListTile(
                      title: const Text('Preferred return time'),
                      subtitle: Text(
                        _return == null
                            ? 'Choose time (PKT)'
                            : RentalDate.timeLabel(_return!),
                      ),
                      leading: const Icon(Icons.schedule),
                      onTap: () => _time(returning: true),
                    ),
                    ListTile(
                      title: const Text('Rental amount'),
                      trailing: Text(
                        pkr(
                          quote?.rentalAmount ?? widget.outfit.rentalPricePkr,
                        ),
                      ),
                      subtitle: Text(
                        '${policyQuote.includedDays} rental day(s) included · ${policyQuote.buffer} cleaning day(s) after return',
                      ),
                    ),
                    ListTile(
                      title: const Text('Refundable deposit'),
                      trailing: Text(pkr(widget.outfit.securityDepositPkr)),
                    ),
                    ListTile(
                      title: const Text('Estimated total'),
                      trailing: Text(
                        pkr(
                          quote?.totalAmount ??
                              widget.outfit.rentalPricePkr +
                                  widget.outfit.securityDepositPkr,
                        ),
                      ),
                    ),
                    RentalPolicyList(
                      policies: policyQuote.policies,
                      lateFee: widget.outfit.dailyLateFeePkr ?? 0,
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _note,
                      maxLines: 3,
                      maxLength: 500,
                      decoration: const InputDecoration(
                        labelText: 'Note for the lender (optional)',
                      ),
                    ),
                    CheckboxListTile(
                      value: _accepted,
                      onChanged: (v) => setState(() => _accepted = v ?? false),
                      title: const Text(
                        'I accept the rental agreement and the in-person handover terms.',
                      ),
                    ),
                    if (error != null)
                      Padding(
                        padding: const EdgeInsets.all(10),
                        child: Text(error),
                      ),
                    MehruButton(
                      label: 'Send rental request',
                      isLoading: _submitting,
                      onPressed: quote == null || error != null || !_accepted
                          ? null
                          : () => _submit(quote),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    ),
  );
}
