import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

import 'lender_profile.dart';
import 'outfit.dart';
import 'rental_payment.dart';

enum RentalStatus {
  requested('Requested'),
  changesRequested('Changes requested'),
  awaitingPayment('Awaiting payment'),
  confirmed('Confirmed'),
  collected('Collected'),
  returned('Returned'),
  completed('Completed'),
  rejected('Rejected'),
  cancelled('Cancelled'),
  expired('Expired'),
  overdue('Overdue'),
  disputed('Disputed');

  const RentalStatus(this.label);
  final String label;
}

enum RentalDayKind {
  rental('Reserved'),
  cleaning('Cleaning buffer'),
  manual('Lender blocked');

  const RentalDayKind(this.label);
  final String label;
}

/// A local calendar date in Pakistan, stored as days from 1970-01-01.
abstract final class RentalDate {
  static const millisecondsPerDay = 86400000;
  static const horizon = 365;

  // A booking write validates each lock plus the outfit within Firestore's
  // ten-document rule access limit.
  static const maxReservedDays = 9;

  static int fromDate(DateTime date) =>
      DateTime.utc(date.year, date.month, date.day).millisecondsSinceEpoch ~/
      millisecondsPerDay;

  static int get today =>
      fromDate(DateTime.now().toUtc().add(const Duration(hours: 5)));

  static DateTime asDate(int day) => DateTime.fromMillisecondsSinceEpoch(
    day * millisecondsPerDay,
    isUtc: true,
  );

  static DateTime atTime(int day, int minute) =>
      asDate(day).add(Duration(minutes: minute - 300));

  static String label(int day) => DateFormat('d MMM y').format(asDate(day));

  static String timeLabel(int minute) =>
      DateFormat('h:mm a').format(asDate(0).add(Duration(minutes: minute)));

  static String timeInput(int minute) =>
      '${(minute ~/ 60).toString().padLeft(2, '0')}:'
      '${(minute % 60).toString().padLeft(2, '0')}';

  static int? parseTimeInput(String input) {
    final match = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(input.trim());
    if (match == null) return null;
    final hours = int.parse(match[1]!);
    final minutes = int.parse(match[2]!);
    return hours < 24 && minutes < 60 ? hours * 60 + minutes : null;
  }
}

class RentalPeriod {
  const RentalPeriod({
    required this.event,
    required this.start,
    required this.end,
    required this.collectionMinute,
    required this.returnMinute,
  });

  final int event, start, end, collectionMinute, returnMinute;

  int get days => end - start + 1;

  Iterable<int> reservedDays(int buffer) sync* {
    for (var day = start; day <= end + buffer; day++) {
      yield day;
    }
  }

  void validate({required int buffer}) {
    if (start < RentalDate.today ||
        end > RentalDate.today + RentalDate.horizon ||
        start > event ||
        event > end) {
      throw StateError(
        'Choose a collection and return period that includes your event.',
      );
    }

    if (buffer < 0 ||
        buffer > 7 ||
        days + buffer > RentalDate.maxReservedDays) {
      throw StateError(
        'The rental and cleaning buffer can cover up to ${RentalDate.maxReservedDays} days.',
      );
    }

    if (collectionMinute < 0 ||
        collectionMinute > 1439 ||
        returnMinute < 0 ||
        returnMinute > 1439 ||
        (start == end && collectionMinute >= returnMinute) ||
        !RentalDate.atTime(start, collectionMinute).isAfter(DateTime.now())) {
      throw StateError(
        'Choose future collection and return times in Pakistan time.',
      );
    }
  }

  Map<String, int> toMap() => {
    'event': event,
    'start': start,
    'end': end,
    'collectionMinute': collectionMinute,
    'returnMinute': returnMinute,
  };

  factory RentalPeriod.fromMap(Map<String, dynamic> map) => RentalPeriod(
    event: map['event'] as int,
    start: map['start'] as int,
    end: map['end'] as int,
    collectionMinute: map['collectionMinute'] as int,
    returnMinute: map['returnMinute'] as int,
  );
}

class RentalQuote {
  RentalQuote(this.outfit, this.lender, this.period);

  final Outfit outfit;
  final LenderProfile lender;
  final RentalPeriod period;

  static const cancellationTerms =
      'Either participant may cancel before collection. Any payments received are reviewed for refunds under the agreed terms; nothing is forfeited automatically.';

  int get buffer => outfit.cleaningBufferDays ?? lender.cleaningPrepDays;

  int get includedDays => outfit.rentalDurationDays ?? 1;

  int get extraDays =>
      (period.days - includedDays).clamp(0, RentalDate.maxReservedDays).toInt();

  int get rentalAmount =>
      outfit.rentalPricePkr + extraDays * (outfit.additionalDailyRatePkr ?? 0);

  int get securityDeposit => 0;

  int get commissionAmount => rentalCommission(rentalAmount);

  int get totalAmount => rentalAmount + securityDeposit;

  void validate() {
    period.validate(buffer: buffer);

    if (!outfit.isPublished ||
        outfit.rentalPricePkr <= 0 ||
        (extraDays > 0 && (outfit.additionalDailyRatePkr ?? 0) <= 0)) {
      throw StateError(
        'This outfit is unavailable for the selected rental duration.',
      );
    }
  }

  String _policy(String? override, String fallback) =>
      override?.trim().isNotEmpty == true ? override! : fallback;

  Map<String, dynamic> get outfitSnapshot => {
    'title': outfit.title,
    'category': outfit.category,
    'size': outfit.standardSize,
    'imageUrl': outfit.primaryImageUrl,
    'condition': outfit.condition,
    'accessories': outfit.includedAccessories,
  };

  Map<String, String> get policies => {
    'generalTerms': lender.generalRentalTerms,
    'pickup': _policy(outfit.pickupSummary, lender.collectionHours),
    'cleaning': _policy(
      outfit.cleaningRequirements,
      'Return the outfit with its included accessories. Follow any garment care instructions agreed at collection.',
    ),
    'alterations': _policy(outfit.alterationPolicy, lender.alterationPolicy),
    'lateReturn': lender.lateReturnPolicy,
    'damage': _policy(outfit.damagePolicy, lender.damagePolicy),
    'missingAccessories': _policy(
      outfit.missingAccessoryPolicy,
      lender.missingAccessoryPolicy,
    ),
    'cancellation': cancellationTerms,
    'payment': centralCheckoutPolicy,
    'payout': lenderPayoutConditions,
  };
}

class RentalBooking {
  RentalBooking(this.id, this.data);

  final String id;
  final Map<String, dynamic> data;

  factory RentalBooking.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) =>
      RentalBooking(doc.id, doc.data()!);

  String get customerId => data['customerId'] as String;

  String get lenderId => data['lenderId'] as String;

  String get outfitId => data['outfitId'] as String;

  String get customerName => data['customerName'] as String;

  String get lenderName => data['lenderName'] as String;

  RentalPeriod get period =>
      RentalPeriod.fromMap(Map<String, dynamic>.from(data['period'] as Map));

  RentalStatus get status =>
      RentalStatus.values.byName(data['status'] as String);

  int get buffer => data['cleaningBufferDays'] as int;

  int get rentalAmount => data['rentalAmount'] as int;

  int get commission => data['commissionAmount'] as int;

  bool get isCentralPayment => data['paymentPlan'] == 'central';

  bool get usesDeal => isCentralPayment;

  String get statusLabel => usesDeal && status == RentalStatus.requested
      ? 'Awaiting Lender Confirmation'
      : status.label;

  int get lenderEarnings => rentalAmount - commission;

  int get lenderPayment => total - commission;

  int get deposit => data['securityDeposit'] as int;

  int get total => data['totalAmount'] as int;

  String get title => outfit['title']?.toString() ?? 'Outfit';

  String? get imageUrl => outfit['imageUrl'] as String?;

  Map get outfit => data['outfitSnapshot'] as Map;

  Map get policies => data['agreement'] as Map;

  DateTime? get createdAt => (data['createdAt'] as Timestamp?)?.toDate();

  DateTime? get updatedAt => (data['updatedAt'] as Timestamp?)?.toDate();

  DateTime? get expiresAt => (data['expiresAt'] as Timestamp?)?.toDate();

  bool get canExpire =>
      [RentalStatus.requested, RentalStatus.awaitingPayment].contains(status) &&
      expiresAt?.isAfter(DateTime.now()) == false;

  bool get isOverdue =>
      status == RentalStatus.overdue ||
      status == RentalStatus.collected &&
          RentalDate.atTime(
            period.end,
            period.returnMinute,
          ).isBefore(DateTime.now());

  String confirmationKey({required bool returning, required bool lender}) =>
      '${returning ? 'return' : 'collection'}${lender ? 'Lender' : 'Customer'}';
}
