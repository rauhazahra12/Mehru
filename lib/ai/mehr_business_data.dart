part of 'mehr_repository.dart';

class _MehrBusinessData {
  _MehrBusinessData(this._repo);
  final MehrRepository _repo;
  FirebaseFirestore get _db => _repo._db;
  String get _uid => _repo.lender.uid;
  static const _server = MehrRepository._server;

  Future<List<Outfit>> _inventory() async {
    final docs = await _db
        .collection('outfits')
        .where('lenderId', isEqualTo: _uid)
        .limit(31)
        .get(_server);
    _repo._identity();
    return docs.docs
        .map(Outfit.fromFirestore)
        .where((o) => o.lenderId == _uid)
        .toList();
  }

  Future<MehrAnswer> inventory() async {
    final all = await _inventory();
    final outfits = all.take(30).toList();
    return MehrAnswer(
      outfits.isEmpty
          ? 'Your inventory is empty.'
          : 'Here is your storefront inventory.',
      details: [
        '${outfits.where((o) => o.isPublished).length} published · ${outfits.where((o) => !o.isPublished).length} unpublished',
        if (all.length > 30) 'These counts cover the first 30 records.',
      ],
      outfits: outfits.take(6).toList(),
    );
  }

  static int? _day(Object? raw) {
    if (raw is! String || !RegExp(r'^\d{4}-\d\d-\d\d$').hasMatch(raw)) {
      return null;
    }
    final date = DateTime.tryParse(raw);
    if (date == null || !date.toIso8601String().startsWith(raw)) return null;
    return RentalDate.fromDate(date);
  }

  Future<Map<int, String>> _locks(Outfit outfit, int start, int end) async {
    if (outfit.lenderId != _uid || end < start || end - start > 15) {
      throw StateError('Choose a valid date range for one of your outfits.');
    }
    final matches = await _db
        .collection('rental_locks')
        .where('outfitId', isEqualTo: outfit.id)
        .where('day', isGreaterThanOrEqualTo: start)
        .where('day', isLessThanOrEqualTo: end)
        .limit(16)
        .get(_server);
    _repo._identity();
    return {
      for (final doc in matches.docs)
        if (doc['outfitId'] == outfit.id)
          doc['day'] as int: doc['kind'] as String,
    };
  }

  bool _withinRentalHorizon(int day) =>
      day >= RentalDate.today && day <= RentalDate.today + RentalDate.horizon;

  Future<MehrAnswer> availability(MehrData request) async {
    final start = _day(request['start']);
    final end = _day(request['end']) ?? start;
    if (start == null ||
        end == null ||
        !_withinRentalHorizon(start) ||
        !_withinRentalHorizon(end) ||
        end < start ||
        end - start > 8) {
      return const MehrAnswer(
        'Give the collection and return dates in Pakistan time, covering up to nine days.',
      );
    }
    final all = (await _inventory()).where((o) => o.isPublished).toList();
    final outfits = all.take(20).toList();
    final results = await Future.wait([
      for (final o in outfits)
        _locks(
          o,
          start,
          end +
              (o.cleaningBufferDays ?? _repo.lender.cleaningPrepDays)
                  .clamp(0, 7)
                  .toInt(),
        ),
    ]);
    final available = <Outfit>[];
    final blocked = <String>[];
    for (var i = 0; i < outfits.length; i++) {
      final outfit = outfits[i];
      final days = end - start + 1;
      final buffer = outfit.cleaningBufferDays ?? _repo.lender.cleaningPrepDays;
      if (results[i].isEmpty &&
          days + buffer <= RentalDate.maxReservedDays &&
          (days <= (outfit.rentalDurationDays ?? 1) ||
              (outfit.additionalDailyRatePkr ?? 0) > 0)) {
        available.add(outfit);
      } else {
        final reason = results[i].values
            .toSet()
            .map((value) => RentalDayKind.values.byName(value).label)
            .join(', ');
        blocked.add(
          '${outfit.title}: ${reason.isEmpty ? 'Rental duration or cleaning buffer leaves no valid window' : reason}',
        );
      }
    }
    return MehrAnswer(
      '${available.length} of ${outfits.length} checked published outfits have an open calendar for ${RentalDate.label(start)} to ${RentalDate.label(end)}.',
      details: [
        ...blocked.take(8),
        'Pending requests can still affect this window. Recheck through the rental calendar before agreeing to a deal.',
        if (all.length > 20) 'Availability is limited to the first 20 published items in the inventory sample.',
      ],
      outfits: available.take(6).toList(),
    );
  }

  Future<MehrAnswer> schedule({bool deals = false}) async {
    final all = await _repo._bookings();
    final sample = all.take(40).toList();
    final pending = sample
        .where((b) => b.status == RentalStatus.requested && !b.canExpire)
        .toList();
    if (deals) {
      return MehrAnswer(
        pending.isEmpty
            ? 'No active deals await your confirmation in the checked bookings.'
            : '${pending.length} deal requests are awaiting your confirmation.',
        details: [
          if (all.length > 40)
            'This covers the 40 most recent booking requests.',
        ],
        bookings: pending.take(6).toList(),
      );
    }

    final active = sample
        .where(
          (b) =>
              [
                RentalStatus.awaitingPayment,
                RentalStatus.confirmed,
                RentalStatus.collected,
                RentalStatus.overdue,
              ].contains(b.status) &&
              !b.canExpire,
        )
        .toList();
    final upcoming =
        active.where((b) => b.period.start >= RentalDate.today).toList()
          ..sort((a, b) => a.period.start.compareTo(b.period.start));
    final overdue = active
        .where((b) => b.isOverdue && b.data['actualReturnAt'] == null)
        .toList();
    final alerts = <String>[];
    for (final next in [...pending, ...upcoming]) {
      final related = active.where(
        (prior) => prior.outfitId == next.outfitId && prior.id != next.id,
      );
      for (final prior in related) {
        final overlaps =
            next.period.start <= prior.period.end + prior.buffer &&
            prior.period.start <= next.period.end + next.buffer;
        final late =
            overdue.contains(prior) &&
            next.period.start <= RentalDate.today + prior.buffer + 2;
        if (overlaps || late) {
          alerts.add(
            '${next.title} · ${RentalDate.label(next.period.start)}: '
            '${late ? 'previous return is overdue' : 'rental or cleaning periods may overlap'}.',
          );
          break;
        }
      }
    }
    for (var i = 0; i < pending.length; i++) {
      for (final other in pending.skip(i + 1)) {
        final b = pending[i];
        if (b.outfitId == other.outfitId &&
            b.period.start <= other.period.end + other.buffer &&
            other.period.start <= b.period.end + b.buffer) {
          alerts.add(
            '${b.title}: pending requests compete for the same rental or cleaning dates.',
          );
        }
      }
    }
    final selected = {
      ...overdue,
      ...upcoming,
      ...pending,
      ...active,
    }.take(6).toList();
    return MehrAnswer(
      '${pending.length} pending confirmations · ${upcoming.length} upcoming rentals · ${overdue.length} overdue returns in the checked bookings.',
      details: [
        for (final b in upcoming.take(5))
          '${b.title}: collect ${RentalDate.label(b.period.start)} at ${RentalDate.timeLabel(b.period.collectionMinute)} PKT.',
        for (final b
            in active
                .where((b) => b.status != RentalStatus.awaitingPayment)
                .take(5))
          '${b.title}: return ${RentalDate.label(b.period.end)} at ${RentalDate.timeLabel(b.period.returnMinute)} PKT.',
        ...alerts.toSet().take(6),
        if (alerts.isNotEmpty || overdue.isNotEmpty) 'Check the return status and contact the customer. If the garment may be late, offer an available alternative or agree on updated arrangements together.',
        if (all.length > 40) 'This covers the 40 most recent booking requests.',
      ],
      bookings: selected,
    );
  }

  Future<MehrAnswer> pricing(MehrData request) async {
    final category = MehrRepository._choice(
      request['category'],
      AppConstants.browseCategories,
    );
    final occasion = MehrRepository._choice(
      request['occasion'],
      AppConstants.browseOccasions,
    );
    final condition = MehrRepository._choice(
      request['condition'],
      AppConstants.outfitConditions,
    );
    if (category == null) {
      return const MehrAnswer(
        'Which outfit category should I compare? You can include an occasion and condition.',
      );
    }
    final docs = await _db
        .collection('outfits')
        .where('status', isEqualTo: 'published')
        .where('city', isEqualTo: _repo.lender.city)
        .where('category', isEqualTo: category)
        .limit(41)
        .get(_server);
    _repo._identity();
    final matches =
        docs.docs
            .take(40)
            .map(Outfit.fromFirestore)
            .where(
              (o) =>
                  o.isPublished &&
                  o.lenderId != _uid &&
                  o.city == _repo.lender.city &&
                  o.category == category &&
                  o.rentalPricePkr > 0 &&
                  (condition == null || condition == o.condition) &&
                  (occasion == null || o.occasions.contains(occasion)),
            )
            .toList()
          ..sort((a, b) => a.rentalPricePkr.compareTo(b.rentalPricePkr));
    final sampleNote = [
      category,
      _repo.lender.city,
      ?occasion,
      ?condition,
    ].join(' · ');
    if (matches.length < 3) {
      return MehrAnswer(
        'There are too few comparable published listings to suggest a range.',
        details: [
          '$sampleNote · ${matches.length} matches in up to 40 listings checked.',
        ],
        outfits: matches.take(3).toList(),
      );
    }
    final low = matches[(matches.length - 1) ~/ 4].rentalPricePkr;
    final high = matches[((matches.length - 1) * 3 / 4).ceil()].rentalPricePkr;
    final netLow = low - rentalCommission(low);
    final netHigh = high - rentalCommission(high);
    final demand = await _readDemand();
    final requests = demand
        .where(
          (d) =>
              d['category'] == category &&
              (occasion == null || d['occasion'] == occasion),
        )
        .length;
    return MehrAnswer(
      'Comparable rental prices suggest PKR $low–$high.',
      details: [
        '$sampleNote · ${matches.length} matching advertised prices from up to 40 listings checked.',
        'Estimated commission: PKR ${rentalCommission(low)}–${rentalCommission(high)}.',
        'Expected lender payout: PKR $netLow–$netHigh before any separate settlement.',
        'Advertised prices and shared requests can differ from completed rentals.',
        if (requests > 0)
          '$requests current opt-in requests in the city sample match this category and occasion filter.'
        else
          'No matching opt-in requests in the checked demand sample.',
      ],
      outfits: matches.take(4).toList(),
    );
  }

  Future<List<MehrData>> _readDemand() async {
    final snapshot = await _db
        .collection('marketplace_demand')
        .where('city', isEqualTo: _repo.lender.city)
        .where('expiresAt', isGreaterThan: Timestamp.now())
        .limit(40)
        .get(_server);
    _repo._identity();
    return snapshot.docs
        .map((doc) => doc.data())
        .where(
          (d) =>
              d['city'] == _repo.lender.city &&
              d['eventDay'] is int &&
              _withinRentalHorizon(d['eventDay'] as int) &&
              d['budget'] is int &&
              d['category'] is String &&
              d['occasion'] is String &&
              d['color'] is String,
        )
        .toList();
  }

  Future<MehrAnswer> demand() async {
    final requests = await _readDemand();
    if (requests.isEmpty) {
      return const MehrAnswer(
        'There are no active opt-in outfit requests for your city in the checked records.',
      );
    }
    final outfits = (await _inventory())
        .where((o) => o.isPublished)
        .take(20)
        .toList();
    final matches = <Outfit>{};
    final opportunities = <String>[];
    final counts = <String, int>{};
    final budgets = <int>[];
    for (final d in requests) {
      final bucket = '${d['category']} · ${d['occasion']}';
      // ignore: avoid_types_as_parameter_names
      counts.update(bucket, (co) => co + 1, ifAbsent: () => 1);
      budgets.add(d['budget'] as int);
    }
    for (final d in requests.take(10)) {
      final day = d['eventDay'] as int;
      final candidates = outfits
          .where(
            (o) =>
                o.category == d['category'] &&
                o.rentalPricePkr <= (d['budget'] as int) &&
                o.occasions.contains(d['occasion']) &&
                o.colors.any(
                  (color) => _matchesColor(color, d['color'] as String),
                ),
          )
          .take(2);
      for (final outfit in candidates) {
        if ((await _locks(outfit, day, day)).isNotEmpty) continue;
        matches.add(outfit);
        opportunities.add(
          '${outfit.title} · ${d['color']} ${d['occasion']} request · '
          'PKR ${d['budget']} maximum · ${RentalDate.label(day)}.',
        );
      }
    }
    final ranked = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    budgets.sort();
    return MehrAnswer(
      '${requests.length} active opt-in outfit requests in the checked city records.',
      details: [
        for (final entry in ranked.take(4))
          '${entry.key}: ${entry.value} requests.',
        'Shared rental budgets: PKR ${budgets.first}–${budgets.last}.',
        'The app uses explicitly shared outfit requests for these demand signals.',
        if (opportunities.isEmpty)
          'No matching published outfit was found in the availability sample.',
        ...opportunities.take(6),
        if (opportunities.isNotEmpty) 'Matches reflect the event day. Confirm the full collection, return and cleaning window before agreeing.',
      ],
      outfits: matches.take(6).toList(),
    );
  }

  bool _matchesColor(String listed, String wanted) {
    final color = listed.toLowerCase();
    final query = wanted.toLowerCase();
    const similar = {
      'green': ['emerald', 'mint', 'olive'],
      'red': ['wine', 'crimson', 'burgundy', 'maroon'],
      'blue': ['navy', 'teal'],
      'pink': ['rose', 'blush'],
      'yellow': ['gold', 'mustard'],
      'white': ['ivory', 'cream'],
    };
    return color.contains(query) ||
        (similar[query]?.any(color.contains) ?? false);
  }

  Future<MehrData?> _payment(RentalBooking b) async {
    if (!b.isCentralPayment) return null;
    final record =
        (await _db
                .collection('rental_payments')
                .doc('${b.id}_central')
                .get(_server))
            .data();
    _repo._identity();
    if (record != null &&
        (record['bookingId'] != b.id ||
            record['lenderId'] != _uid ||
            record['component'] != 'central')) {
      throw StateError('The payment record does not match the rental.');
    }
    return record;
  }

  Future<MehrAnswer> payment(RentalBooking b) async {
    final p = await _payment(b);
    final record =
        (await _db
                .collection('bookings')
                .doc(b.id)
                .collection('financials')
                .doc('settlement')
                .get(_server))
            .data();
    _repo._identity();
    final payout = p?['payout'] as Map?;
    final settlement = p?['finalSettlement'] as Map?;
    final amounts = SettlementAmounts.fromRecords(
      b.rentalAmount,
      b.deposit,
      record,
    );
    final disputed = (record?['disputed'] as List?)?.isNotEmpty ?? false;
    return MehrAnswer(
      b.isCentralPayment ? MehrRepository._workflow : 'Open Rental Details for this historical booking’s payment records.',
      bookings: [b],
      details: [
        'Deal: ${b.statusLabel}.',
        if (b.isCentralPayment)
          'Customer payment: ${PaymentStatus.of(p).label}.',
        'Rental PKR ${b.rentalAmount} · commission PKR ${b.commission} · expected lender earnings PKR ${b.lenderEarnings}.',
        if (b.deposit > 0) 'Recorded refundable deposit: PKR ${b.deposit}.',
        if (payout != null)
          'Payout ${payoutStatusLabel(payout)}: PKR ${payout['amount']} · recorded reference ${payout['reference']}.',
        if (b.isCentralPayment && payout == null)
          p?['refundReviewAt'] != null
              ? 'Cancellation refund is under review.'
              : p?['payoutEligibleAt'] != null
              ? 'Eligible for payout. No transfer is recorded.'
              : 'No payout is recorded. Eligibility follows payment verification and both collection checklists.',
        if (record != null && record['respondedAt'] == null)
          'Charges are awaiting the customer’s review.',
        if (record?['respondedAt'] != null)
          'Agreed charges PKR ${amounts.charges} · deposit deduction PKR ${amounts.deduction} · calculated deposit refund PKR ${amounts.refund} · excess charges PKR ${amounts.outstanding}.',
        if (disputed) 'Disputed items require manual review. The calculation uses agreed items.',
        if (settlement != null)
          'Settlement ${settlement['status']} · deposit applied to lender settlement PKR ${settlement['deduction']} · remaining outstanding PKR ${settlement['status'] == 'outstanding' ? settlement['outstanding'] : 0}.',
        if (record?['respondedAt'] != null && settlement == null) 'No central settlement transfer is recorded for these calculated amounts.',
      ],
    );
  }

  Future<MehrAnswer> earnings({
    required bool previous,
    required bool allTime,
  }) async {
    final all = await _repo._bookings();
    final sample = all.take(40).toList();
    final central = sample.where((b) => b.isCentralPayment).toList();
    final records = await Future.wait(central.map(_payment));
    final date = RentalDate.asDate(RentalDate.today);
    final start = DateTime.utc(date.year, date.month - (previous ? 1 : 0));
    final end = DateTime.utc(start.year, start.month + 1);
    bool inPeriod(Object? stamp) {
      if (stamp is! Timestamp) return false;
      final local = stamp.toDate().toUtc().add(const Duration(hours: 5));
      return allTime || (!local.isBefore(start) && local.isBefore(end));
    }

    var gross = 0, fees = 0, pending = 0, sent = 0, received = 0, disputed = 0;
    for (var index = 0; index < central.length; index++) {
      final p = records[index];
      final b = central[index];
      if (p?['status'] != PaymentStatus.verified.name) continue;
      if (inPeriod(p?['reviewedAt'])) {
        gross += b.rentalAmount;
        fees += b.commission;
      }
      final payout = p?['payout'] as Map?;
      if (payout == null) {
        if (p?['refundReviewAt'] == null && inPeriod(p?['payoutEligibleAt'])) {
          pending += b.lenderEarnings;
        }
        continue;
      }
      final amount = payout['amount'] as int;
      if (inPeriod(payout['sentAt'])) {
        sent += amount;
        if (payout['status'] == 'disputed') disputed += amount;
      }
      if (payout['status'] == 'received' && inPeriod(payout['respondedAt'])) {
        received += amount;
      }
    }
    final completed = sample
        .where(
          (b) =>
              b.status == RentalStatus.completed &&
              inPeriod((b.data['statusTimes'] as Map?)?['completed']),
        )
        .toList();
    final counts = <String, (String, int)>{};
    for (final b in completed) {
      counts.update(
        b.outfitId,
        (old) => (old.$1, old.$2 + 1),
        ifAbsent: () => (b.title, 1),
      );
    }
    final ranked = counts.values.toList()..sort((a, b) => b.$2.compareTo(a.$2));
    return MehrAnswer(
      allTime
          ? 'Central payments across checked dates'
          : previous
          ? 'Last month’s central payments'
          : 'This month’s central payments',
      details: [
        'Verified gross rental payments PKR $gross · commission PKR $fees · net rental amount PKR ${gross - fees}.',
        'Eligible payouts awaiting a recorded transfer: PKR $pending.',
        'Recorded as sent: PKR $sent, including PKR $disputed marked disputed.',
        'Acknowledged as received: PKR $received. Transfers and acknowledgements can fall in different months.',
        'Completed rentals: ${completed.length}. Totals exclude deposits, refunds, additional settlements and historical checkout.',
        for (final entry in ranked.take(3))
          '${entry.$1}: ${entry.$2} completed rentals.',
        if (all.length > 40) 'These figures cover the 40 most recent booking requests and may omit earlier bookings.',
      ],
      bookings: completed.take(6).toList(),
    );
  }

  Future<MehrAnswer> trust(RentalBooking b) async {
    final data = await Future.wait([
      _db
          .collection('bookings')
          .where('lenderId', isEqualTo: _uid)
          .where('customerId', isEqualTo: b.customerId)
          .limit(41)
          .get(_server),
      _db
          .collection('rental_reviews')
          .where('authorId', isEqualTo: _uid)
          .where('subjectId', isEqualTo: b.customerId)
          .limit(21)
          .get(_server),
    ]);
    _repo._identity();
    final completed = data.first.docs
        .take(40)
        .map(RentalBooking.fromDoc)
        .where(
          (r) =>
              r.lenderId == _uid &&
              r.customerId == b.customerId &&
              r.status == RentalStatus.completed,
        )
        .toList();
    final recorded = completed
        .where((r) => r.data['actualReturnAt'] is Timestamp)
        .toList();
    final onTime = recorded
        .where(
          (r) => !(r.data['actualReturnAt'] as Timestamp).toDate().isAfter(
            RentalDate.atTime(r.period.end, r.period.returnMinute),
          ),
        )
        .length;
    final reviews = data.last.docs
        .take(20)
        .map((doc) => doc.data())
        .where(
          (r) =>
              r['authorId'] == _uid &&
              r['subjectId'] == b.customerId &&
              r['role'] == 'lender',
        )
        .toList();
    final sum = reviews.fold<int>(
      0,
      (total, r) => total + ((r['ratings'] as Map)['overall'] as int),
    );
    return MehrAnswer(
      'Customer history with your storefront',
      details: [
        'Email verification was required when the booking was created.',
        'Booking: ${b.statusLabel} · payment: ${b.data['paymentStatus']}.',
        '${completed.length} completed rentals · $onTime of ${recorded.length} recorded returns on time.',
        if (reviews.isNotEmpty)
          'Your verified feedback: ${(sum / reviews.length).toStringAsFixed(1)} / 5 across ${reviews.length} reviews.'
        else
          'There are no verified reviews from your storefront for this customer.',
        if (data.first.docs.length > 40 || data.last.docs.length > 20)
          'Counts cover up to 40 bookings and 20 reviews.',
      ],
      bookings: [b],
    );
  }

  Future<MehrAnswer> message(RentalBooking b, String task) async {
    final id = b.data['conversationId'];
    if (id is! String || !RegExp(r'^[A-Za-z0-9_-]{1,200}$').hasMatch(id)) {
      return MehrAnswer(
        'This rental has no linked conversation.',
        bookings: [b],
      );
    }
    final result = await _repo._ai.structured(
      instructions: '''
Return JSON {message: string}. Draft a courteous lender message based on the
given task and records. Omit personal details, exact address, references,
unverified claims or transfer instructions. Refer customers to the official
Mehru Easypaisa checkout after confirmation. For disputes or charges, invite
review of the evidence and terms, without assigning liability. This is a draft.
''',
      input: {
        'task': task,
        'bookingStatus': b.statusLabel,
        'collection': RentalDate.label(b.period.start),
        'collectionTimePakistan': RentalDate.timeLabel(
          b.period.collectionMinute,
        ),
        'return': RentalDate.label(b.period.end),
        'returnTimePakistan': RentalDate.timeLabel(b.period.returnMinute),
      },
    );
    _repo._identity();
    final text = MehrRepository._field(result['message'], 1500);
    if (text.isEmpty || ChatSafety.needsWarning(text)) {
      throw StateError(
        'Mehr could not prepare a draft that keeps the conversation and payment in Mehru.',
      );
    }
    return MehrAnswer(
      'Review and edit the draft before sending it in Mehru chat.',
      message: text,
      bookings: [b],
    );
  }
}
