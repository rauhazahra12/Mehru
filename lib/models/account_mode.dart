/// Account modes supported by a single unified Mehru account.
enum AccountMode {
  customer('customer', 'Customer', 'Discover, style and rent occasionwear.'),
  lender('lender', 'Lender', 'List outfits and earn through rentals.');

  const AccountMode(this.value, this.title, this.description);

  final String value;
  final String title;
  final String description;

  static AccountMode fromString(String? raw) {
    return AccountMode.values.firstWhere(
      (mode) => mode.value == raw,
      orElse: () => AccountMode.customer,
    );
  }
}
