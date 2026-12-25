import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/theme/mehru_colors.dart';
import '../../models/outfit.dart';
import '../../models/rental_booking.dart';
import '../../providers/rental_provider.dart';
import '../../widgets/rental_ui.dart';

class AvailabilityCalendar extends StatefulWidget {
  const AvailabilityCalendar({
    super.key,
    required this.locks,
    required this.onSelect,
    this.start,
    this.end,
    this.event,
    this.canManage = false,
  });

  final Map<int, RentalDayKind> locks;
  final ValueChanged<int> onSelect;
  final int? start, end, event;
  final bool canManage;

  @override
  State<AvailabilityCalendar> createState() => _AvailabilityCalendarState();
}

class _AvailabilityCalendarState extends State<AvailabilityCalendar> {
  late DateTime _month;

  @override
  void initState() {
    super.initState();
    final now = RentalDate.asDate(widget.start ?? RentalDate.today);
    _month = DateTime.utc(now.year, now.month);
  }

  @override
  Widget build(BuildContext context) {
    final today = RentalDate.today;
    final last = RentalDate.asDate(today + RentalDate.horizon);
    final first = RentalDate.asDate(today);
    final leading = _month.weekday - 1;
    final days = DateTime.utc(_month.year, _month.month + 1, 0).day;
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              tooltip: 'Previous month',
              onPressed: _month.isAfter(DateTime.utc(first.year, first.month))
                  ? () => setState(
                      () =>
                          _month = DateTime.utc(_month.year, _month.month - 1),
                    )
                  : null,
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Text(
                DateFormat.yMMMM().format(_month),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            IconButton(
              tooltip: 'Next month',
              onPressed: _month.isBefore(DateTime.utc(last.year, last.month))
                  ? () => setState(
                      () =>
                          _month = DateTime.utc(_month.year, _month.month + 1),
                    )
                  : null,
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        Row(
          children: [
            for (final day in ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
              Expanded(child: Center(child: Text(day))),
          ],
        ),
        const SizedBox(height: 6),
        for (var week = 0; week * 7 < leading + days; week++)
          Row(
            children: [
              for (var weekday = 0; weekday < 7; weekday++)
                Expanded(
                  child: _day(week * 7 + weekday - leading + 1, days, today),
                ),
            ],
          ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 5,
          children: [
            _legend('Available', MehruColors.ivory),
            _legend('Reserved', MehruColors.blush),
            _legend('Cleaning buffer', MehruColors.beige),
            _legend('Lender blocked', MehruColors.surfaceWarm),
            if (!widget.canManage) _legend('Selected', MehruColors.wine),
          ],
        ),
      ],
    );
  }

  Widget _legend(String text, Color color) => Chip(
    visualDensity: VisualDensity.compact,
    label: Text(text),
    avatar: CircleAvatar(backgroundColor: color),
  );

  Widget _day(int number, int days, int today) {
    if (number < 1 || number > days) return const SizedBox(height: 42);
    final day = RentalDate.fromDate(
      DateTime.utc(_month.year, _month.month, number),
    );
    final lock = widget.locks[day];
    final selected =
        day == widget.event ||
        (widget.start != null &&
            day >= widget.start! &&
            day <= (widget.end ?? widget.start!));
    final inRange = day >= today && day <= today + RentalDate.horizon;
    final enabled =
        inRange &&
        (lock == null || widget.canManage && lock == RentalDayKind.manual);
    final background = switch (lock) {
      RentalDayKind.rental => MehruColors.blush,
      RentalDayKind.cleaning => MehruColors.beige,
      RentalDayKind.manual => MehruColors.surfaceWarm,
      null => selected ? MehruColors.wine : MehruColors.ivory,
    };
    return Padding(
      padding: const EdgeInsets.all(2),
      child: Semantics(
        selected: selected,
        child: Tooltip(
          message:
              '${RentalDate.label(day)} · ${inRange ? lock?.label ?? 'Available' : 'Outside the booking window'}',
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: enabled ? () => widget.onSelect(day) : null,
            child: Ink(
              height: 38,
              decoration: BoxDecoration(
                color: background,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: enabled ? MehruColors.rose : MehruColors.beige,
                ),
              ),
              child: Center(
                child: Text(
                  '$number',
                  style: TextStyle(
                    color: !inRange
                        ? MehruColors.textSecondary
                        : selected && lock == null
                        ? Colors.white
                        : MehruColors.wine,
                    fontWeight: day == widget.event
                        ? FontWeight.w900
                        : FontWeight.normal,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class ManageAvailabilityScreen extends StatefulWidget {
  const ManageAvailabilityScreen({super.key, required this.outfit});
  final Outfit outfit;

  @override
  State<ManageAvailabilityScreen> createState() =>
      _ManageAvailabilityScreenState();
}

class _ManageAvailabilityScreenState extends State<ManageAvailabilityScreen> {
  late Stream<Map<int, RentalDayKind>> _stream;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _connect();
  }

  void _connect() {
    _stream = context.read<RentalProvider>().repository.watchAvailability(
      widget.outfit.id,
    );
  }

  Future<void> _toggle(int day, bool block) async {
    if (_busy) return;
    if (!await confirmAction(
          context,
          block ? 'Block this date?' : 'Remove manual block?',
          RentalDate.label(day),
        ) ||
        !mounted) {
      return;
    }
    setState(() => _busy = true);
    try {
      await context.read<RentalProvider>().repository.setManualBlock(
        widget.outfit,
        day,
        block: block,
      );
    } catch (error) {
      debugPrint('Changing availability: $error');
      if (mounted) {
        showMessage(
          context,
          actionError(error, 'Could not change availability.'),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Availability')),
    body: StreamBuilder<Map<int, RentalDayKind>>(
      stream: _stream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: LoadFailure(
              'Could not load availability.',
              () => setState(_connect),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final locks = snapshot.data!;
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Text(
                  widget.outfit.title,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const Text(
                  'Select an available day to block it or a manually blocked day to reopen it.',
                ),
                if (_busy) const LinearProgressIndicator(),
                AvailabilityCalendar(
                  locks: locks,
                  canManage: true,
                  onSelect: (day) => _toggle(day, locks[day] == null),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
