/// Application-wide constants for Mehru Module 1.
class AppConstants {
  AppConstants._();

  static const String appName = 'Mehru';
  static const String appUrduName = 'مہرو';
  static const String appTagline = 'Occasionwear, worth repeating.';
  static const String atelierSubtitle = 'THE OCCASIONWEAR ATELIER';

  static const String usersCollection = 'users';
  static const String styleProfileSubcollection = 'style_profile';
  static const String stylePreferencesDoc = 'preferences';
  static const String measurementsDoc = 'measurements';
  static const String lendersCollection = 'lenders';
  static const String lendersPrivateCollection = 'lenders_private';
  static const String outfitsCollection = 'outfits';

  static const String supportEmail = 'support@mehru.pk';

  static const int verificationResendCooldownSeconds = 60;
  static const int marketplacePageSize = 16;

  static const List<String> browseOccasions = [
    'Wedding',
    'Mehndi',
    'Barat',
    'Walima',
    'Eid',
    'Formal',
    'Party',
  ];

  static const List<String> browseCategories = [
    'Lehenga',
    'Saree',
    'Gharara',
    'Sharara',
    'Maxi',
    'Peshwas',
    'Formal Suit',
  ];

  static const List<String> outfitConditions = [
    'Brand New',
    'Like New',
    'Gently Worn',
    'Well Maintained',
  ];

  static const List<String> popularSearchSuggestions = [
    'Rose Lehenga',
    'Walima',
    'Mehndi Gharara',
    'Organza',
    'Peshwas',
    'Velvet',
  ];

  static const List<String> styleOccasions = [
    'Mehndi',
    'Barat',
    'Walima',
    'Eid',
    'Formal Events',
    'Parties',
  ];

  static const List<String> outfitCategories = [
    'Lehenga',
    'Saree',
    'Pishwas',
    'Gharara',
    'Sharara',
    'Anarkali',
    'Maxi',
    'Shalwar Kameez',
  ];

  static const List<String> styleAesthetics = [
    'Traditional',
    'Contemporary',
    'Minimal',
    'Embellished',
    'Modest',
    'Fusion',
  ];

  static const List<String> preferredFits = [
    'Relaxed',
    'Tailored',
    'Flowy',
    'Structured',
  ];

  static const List<String> preferredFabrics = [
    'Organza',
    'Chiffon',
    'Silk',
    'Velvet',
    'Net',
    'Tissue',
    'Jamawar',
    'Lawn / Cotton',
  ];

  static const List<String> coveragePreferences = [
    'Standard',
    'Modest / Full sleeves',
    'High neckline',
    'With full dupatta',
  ];

  static const List<String> standardClothingSizes = [
    'XS',
    'S',
    'M',
    'L',
    'XL',
    'XXL',
    'Custom',
  ];

  /// Colour name to ARGB hex value for selectable swatches.
  static const Map<String, int> styleColorSwatches = {
    'Wine': 0xFF5B1A2B,
    'Dusty Rose': 0xFFB86B77,
    'Blush Pink': 0xFFEAD0D4,
    'Ivory': 0xFFF5EFE6,
    'Emerald': 0xFF1F5C42,
    'Gold': 0xFFC59B38,
    'Mustard': 0xFFD49A2A,
    'Navy': 0xFF1D2E4C,
    'Black': 0xFF231F20,
    'Mint': 0xFF9AC5B0,
    'Crimson': 0xFF9B1B30,
    'Plum': 0xFF4A2545,
  };

  static const String lenderTermsText = '''
Mehru Lender Terms

1. Eligibility & Verification
• You must have a verified email address and completed personal profile before activating Lender mode.
• Both individual outfit owners and boutiques operate under the same lender policies and responsibilities.

2. Accurate Listings & Availability
• All outfit photos must be real photographs of the actual garment available for rent.
• Measurements, cleaning status, and alteration policies must be stated accurately.
• You agree to keep availability accurate and avoid double bookings.

3. Handover, Returns & Commission
• Outfits are collected and returned in person according to your stated collection hours and location.
• Mehru charges a 15% platform commission on the original rental amount.
• Refundable security deposits, late-return fees, excessive cleaning, damage, and missing accessory claims are governed by evidence-based review.
''';

  static const List<String> pakistaniCities = [
    'Lahore',
    'Karachi',
    'Islamabad',
    'Rawalpindi',
    'Faisalabad',
    'Multan',
    'Peshawar',
    'Quetta',
    'Sialkot',
    'Gujranwala',
    'Hyderabad',
    'Abbottabad',
    'Bahawalpur',
    'Sargodha',
    'Sukkur',
    'Mardan',
    'Other',
  ];

  static const String termsOfServiceText = '''
Mehru Terms of Service

1. Platform Overview
Mehru is a peer-to-peer and boutique Pakistani occasionwear rental marketplace connecting renters (Customers) with outfit owners and boutiques (Lenders) under a single unified account.

2. Account & Trust Responsibilities
• You must provide accurate personal information, maintain a verified email address, and keep your contact details current.
• Email verification confirms access to your email address; it does not constitute government identity verification.
• You are responsible for all activity occurring under your account.

3. Rentals, Collection & Return
• Outfits are collected and returned in person at the agreed location and schedule.
• Customers must return outfits on time and in the same condition received, accounting for normal wear.
• Refundable security deposits, late-return fees, excessive cleaning charges, damage charges, and missing accessory charges are governed by the booking agreement accepted prior to handover.
• Mehru charges a 15% platform commission on the original rental amount.

4. Lender Obligations
• Lenders must represent outfits accurately with real photographs, accurate measurements, cleaning status, and alteration policies.
• Selecting Lender mode requires completing lender registration before publishing listings.

5. Prohibited Conduct
• Double-booking intentionally, misrepresenting outfit condition, harassing users, or bypassing platform policies may result in account restriction or termination.

6. Contact & Support
For disputes, safety reports, or account assistance, contact Mehru Help Centre via email at support@mehru.pk.
''';

  static const String privacyPolicyText = '''
Mehru Privacy Policy

1. Information We Collect
• Account Data: Full name, email address, phone number, city, and account mode preferences stored securely in Cloud Firestore under your user record.
• Authentication Data: Managed by Firebase Authentication, including email verification status.
• Trust & Rental Records: Terms acceptance timestamp, profile completion status, and (in future modules) booking history, reviews, and condition evidence.

2. What We Do Not Collect
• Mehru does not collect CNIC numbers, government ID scans, biometric data, or identity verification selfies.

3. How We Use Your Data
• To authenticate your account and maintain your session.
• To enable trust-gated marketplace actions (rental requests, messaging, and listing publication) once your email is verified and profile is completed.
• To connect customers and lenders in your city for physical outfit collection and return.

4. Data Access & Security
• Your private user document is protected by Firebase security rules so only you can read and update your permitted profile fields.
• Protected account flags cannot be altered without proper authorization.

5. Your Choices
• You may update your profile details, switch between Customer and Lender modes (once lender registration is completed), or log out at any time.
• For privacy inquiries or account deletion requests, email privacy@mehru.pk.
''';
}
