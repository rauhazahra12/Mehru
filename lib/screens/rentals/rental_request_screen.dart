import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/lender_profile.dart';
import '../../models/outfit.dart';
import '../../models/rental_booking.dart';
import '../../models/rental_payment.dart';
import '../../providers/auth_provider.dart';
import '../../providers/rental_provider.dart';
import '../../repositories/chat_repository.dart';
import '../../widgets/mehru_button.dart';
import '../../widgets/rental_ui.dart';
import 'rental_screens.dart';
import '../chats/chat_screens.dart';

enum _DateField {
  event('Event date'),
  collection('Collection date'),
  returnDate('Return date');

  const _DateField(this.label);
  final String label;
}

class RentalRequestScreen extends StatefulWidget {
  const RentalRequestScreen({
    super.key,
    required this.outfit,
    this.conversationId,
    this.initialPeriod,
    this.revisionOf,
    this.continueToChat = false,
  });
  final Outfit outfit;
  final String? conversationId, revisionOf;
  final RentalPeriod? initialPeriod;
  final bool continueToChat;

  @override
  State<RentalRequestScreen> createState() => _RentalRequestScreenState();
}

class _RentalRequestScreenState extends State<RentalRequestScreen> {
  late Future<LenderProfile> _lender;
  late Stream<Map<int, RentalDayKind>> _availability;
  final _note = TextEditingController();
  final _collectionTime = TextEditingController();
  final _returnTime = TextEditingController();
  int? _event, _start, _end;
  bool _accepted = false, _submitting = false;

  @override
  void initState() {
    super.initState();
    final period = widget.initialPeriod;
    if (period != null) {
      _event = period.event;
      _start = period.start;
      _end = period.end;
      _collectionTime.text = RentalDate.timeInput(period.collectionMinute);
      _returnTime.text = RentalDate.timeInput(period.returnMinute);
    }
    _connect();
  }

  @override
  void dispose() {
    _note.dispose();
    _collectionTime.dispose();
    _returnTime.dispose();
    super.dispose();
  }

  void _connect() {
    final repository = context.read<RentalProvider>().repository;
    _lender = repository.lenderProfile(widget.outfit.lenderId);
    _availability = repository.watchAvailability(widget.outfit.id);
  }

  int? _date(_DateField field) => switch (field) {
    _DateField.event => _event,
    _DateField.collection => _start,
    _DateField.returnDate => _end,
  };

  Future<void> _pickDate(
    _DateField field,
    Map<int, RentalDayKind> locks,
  ) async {
    final today = RentalDate.today;
    final last = today + RentalDate.horizon;
    final current = _date(field);
    final selected = await showDatePicker(
      context: context,
      helpText: field.label,
      currentDate: RentalDate.asDate(today),
      firstDate: RentalDate.asDate(today),
      lastDate: RentalDate.asDate(last),
      initialDate:
          current != null &&
              current >= today &&
              current <= last &&
              !locks.containsKey(current)
          ? RentalDate.asDate(current)
          : null,
      selectableDayPredicate: (date) =>
          !locks.containsKey(RentalDate.fromDate(date)),
      initialEntryMode: DatePickerEntryMode.calendarOnly,
    );
    if (!mounted || selected == null) return;
    final day = RentalDate.fromDate(selected);
    setState(() {
      switch (field) {
        case _DateField.event:
          _event = day;
        case _DateField.collection:
          _start = day;
        case _DateField.returnDate:
          _end = day;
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
      final repository = context.read<RentalProvider>().repository;
      final conversationId = widget.continueToChat
          ? await ChatRepository().start(widget.outfit.lenderId)
          : widget.conversationId;
      final id = await repository.request(
        quote,
        note: _note.text,
        accepted: _accepted,
        conversationId: conversationId,
        revisionOf: widget.revisionOf,
      );
      if (!mounted) return;
      if (!widget.continueToChat) {
        showMessage(context, 'Review the deal in Rental Details.');
      }
      await Navigator.pushReplacement(
        context,
        MaterialPageRoute<void>(
          builder: (_) => widget.continueToChat
              ? ConversationScreen(id: conversationId!, bookingId: id)
              : RentalDetailsScreen(id: id, lender: false),
        ),
      );
    } catch (error) {
      debugPrint('Rental request: $error');
      if (mounted) {
        showMessage(
          context,
          actionError(error, 'Could not send your rental request. Try again.'),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Widget _dateTile(_DateField field, Map<int, RentalDayKind> locks) => ListTile(
    contentPadding: EdgeInsets.zero,
    dense: true,
    title: Text(field.label),
    subtitle: Text(switch (_date(field)) {
      final day? => RentalDate.label(day),
      null => 'Select date',
    }),
    trailing: const Icon(Icons.calendar_today_outlined, size: 20),
    onTap: () => _pickDate(field, locks),
  );

  Widget _timeField(String label, TextEditingController controller) =>
      TextField(
        controller: controller,
        keyboardType: TextInputType.datetime,
        onChanged: (_) => setState(() => _accepted = false),
        decoration: InputDecoration(
          labelText: label,
          hintText: 'HH:mm',
          errorMaxLines: 2,
          errorText:
              controller.text.trim().isNotEmpty &&
                  RentalDate.parseTimeInput(controller.text) == null
              ? 'Enter a time like 14:30.'
              : null,
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        widget.revisionOf == null
            ? 'Review rental deal'
            : 'Review revised deal',
      ),
    ),
    body: FutureBuilder<LenderProfile>(
      future: _lender,
      builder: (context, lender) => StreamBuilder<Map<int, RentalDayKind>>(
        stream: _availability,
        builder: (context, calendar) {
          if (lender.hasError || calendar.hasError) {
            return Center(
              child: LoadFailure(
                'Could not load rental terms and availability.',
                () => setState(_connect),
              ),
            );
          }
          if (!lender.hasData || !calendar.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final locks = calendar.data!;
          final collection = RentalDate.parseTimeInput(_collectionTime.text);
          final returnTime = RentalDate.parseTimeInput(_returnTime.text);
          final period =
              [_event, _start, _end, collection, returnTime].contains(null)
              ? null
              : RentalPeriod(
                  event: _event!,
                  start: _start!,
                  end: _end!,
                  collectionMinute: collection!,
                  returnMinute: returnTime!,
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
                    OutfitThumbnail(widget.outfit.primaryImageUrl, size: 76),
                    Text(
                      widget.outfit.title,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    Text(
                      'In-person collection and return · ${storefront.city}',
                    ),
                    const SizedBox(height: 12),
                    for (final field in _DateField.values)
                      _dateTile(field, locks),
                    const SizedBox(height: 8),
                    const Text('Pakistan time · 24-hour format'),
                    const SizedBox(height: 8),
                    _timeField('Collection time', _collectionTime),
                    const SizedBox(height: 8),
                    _timeField('Return time', _returnTime),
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
                      title: const Text('Estimated total'),
                      trailing: Text(
                        pkr(
                          quote?.totalAmount ??
                              widget.outfit.rentalPricePkr,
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
                    const Text(centralCheckoutPolicy),
                    const Text(
                      'Payment opens once the lender confirms these details.',
                    ),
                    CheckboxListTile(
                      value: _accepted,
                      onChanged: (v) => setState(() => _accepted = v ?? false),
                      title: const Text(
                        'I accept the rental agreement, central payment policy and in-person handover terms.',
                      ),
                    ),
                    if (error != null)
                      Padding(
                        padding: const EdgeInsets.all(10),
                        child: Text(error),
                      ),
                    MehruButton(
                      label: widget.continueToChat
                          ? 'Send request and open chat'
                          : 'Request Deal Confirmation',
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
