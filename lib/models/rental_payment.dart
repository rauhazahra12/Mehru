enum PaymentComponent {
  commission('Mehru commission'),
  lender('Lender payment');

  const PaymentComponent(this.label);
  final String label;
}

enum PaymentMethod {
  easypaisa('Easypaisa'),
  jazzcash('JazzCash'),
  cash('Cash at Collection');

  const PaymentMethod(this.label);
  final String label;
}

enum PaymentStatus {
  awaitingPayment('Awaiting Payment'),
  awaitingVerification('Awaiting Verification'),
  verified('Verified'),
  rejected('Rejected');

  const PaymentStatus(this.label);
  final String label;

  static PaymentStatus of(Map? payment) => values.firstWhere(
    (status) => status.name == payment?['status'],
    orElse: () => awaitingPayment,
  );
}

int rentalCommission(int rental) => (rental * 15 + 50) ~/ 100;

const commissionPolicy =
    'Mehru charges a 15% commission on your rental price, collected directly '
    'from the customer during checkout. You receive the remaining 85% and the '
    'full refundable security deposit.';

const demoPaymentNotice =
    'Academic simulation. Do not send real money or upload a real wallet receipt.';

enum ChargeType {
  late('Late return'),
  damage('Damage'),
  cleaning('Excessive cleaning'),
  accessories('Missing accessories'),
  loss('Loss or non-return');

  const ChargeType(this.label);
  final String label;
}

class SettlementAmounts {
  SettlementAmounts({
    required this.rental,
    required this.deposit,
    required this.charges,
  });
  final int rental, deposit, charges;
  int get deduction => charges < deposit ? charges : deposit;
  int get refund => deposit - deduction;
  int get outstanding => charges - deduction;
  int get finalExpense => rental + charges;

  factory SettlementAmounts.fromRecords(int rental, int deposit, Map? record) {
    final items = record?['items'] as Map? ?? const {};
    final accepted = record?['accepted'] as List? ?? const [];
    final charges = accepted.fold<int>(
      0,
      (sum, key) => sum + (items[key]['amount'] as int),
    );
    return SettlementAmounts(
      rental: rental,
      deposit: deposit,
      charges: charges,
    );
  }
}
