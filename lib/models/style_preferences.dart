import 'package:cloud_firestore/cloud_firestore.dart';

/// Saved at `users/{uid}/style_profile/preferences`.
class StylePreferences {
  const StylePreferences({
    this.occasions = const [],
    this.categories = const [],
    this.colors = const [],
    this.styles = const [],
    this.preferredFits = const [],
    this.preferredFabrics = const [],
    this.minBudgetPkr = 3000,
    this.maxBudgetPkr = 20000,
    this.coveragePreference,
    this.stylingNotes,
    this.gulConsent = false,
    this.skipped = false,
    this.updatedAt,
  });

  final List<String> occasions;
  final List<String> categories;
  final List<String> colors;
  final List<String> styles;
  final List<String> preferredFits;
  final List<String> preferredFabrics;
  final int minBudgetPkr;
  final int maxBudgetPkr;
  final String? coveragePreference;
  final String? stylingNotes;
  final bool gulConsent;
  final bool skipped;
  final DateTime? updatedAt;

  bool get hasAnySelection =>
      occasions.isNotEmpty ||
      categories.isNotEmpty ||
      colors.isNotEmpty ||
      styles.isNotEmpty ||
      preferredFits.isNotEmpty ||
      preferredFabrics.isNotEmpty ||
      (coveragePreference?.isNotEmpty ?? false) ||
      (stylingNotes?.isNotEmpty ?? false);

  factory StylePreferences.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    return StylePreferences(
      occasions: _stringList(data['occasions']),
      categories: _stringList(data['categories']),
      colors: _stringList(data['colors']),
      styles: _stringList(data['styles']),
      preferredFits: _stringList(data['preferredFits']),
      preferredFabrics: _stringList(data['preferredFabrics']),
      minBudgetPkr: (data['minBudgetPkr'] as num?)?.toInt() ?? 3000,
      maxBudgetPkr: (data['maxBudgetPkr'] as num?)?.toInt() ?? 20000,
      coveragePreference: data['coveragePreference'] as String?,
      stylingNotes: data['stylingNotes'] as String?,
      gulConsent: (data['gulConsent'] as bool?) ?? false,
      skipped: (data['skipped'] as bool?) ?? false,
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toFirestoreMap() {
    return {
      'occasions': occasions,
      'categories': categories,
      'colors': colors,
      'styles': styles,
      'preferredFits': preferredFits,
      'preferredFabrics': preferredFabrics,
      'minBudgetPkr': minBudgetPkr,
      'maxBudgetPkr': maxBudgetPkr,
      'coveragePreference': coveragePreference,
      'stylingNotes': stylingNotes,
      'gulConsent': gulConsent,
      'skipped': skipped,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  StylePreferences copyWith({
    List<String>? occasions,
    List<String>? categories,
    List<String>? colors,
    List<String>? styles,
    List<String>? preferredFits,
    List<String>? preferredFabrics,
    int? minBudgetPkr,
    int? maxBudgetPkr,
    String? coveragePreference,
    String? stylingNotes,
    bool? gulConsent,
    bool? skipped,
    DateTime? updatedAt,
  }) {
    return StylePreferences(
      occasions: occasions ?? this.occasions,
      categories: categories ?? this.categories,
      colors: colors ?? this.colors,
      styles: styles ?? this.styles,
      preferredFits: preferredFits ?? this.preferredFits,
      preferredFabrics: preferredFabrics ?? this.preferredFabrics,
      minBudgetPkr: minBudgetPkr ?? this.minBudgetPkr,
      maxBudgetPkr: maxBudgetPkr ?? this.maxBudgetPkr,
      coveragePreference: coveragePreference ?? this.coveragePreference,
      stylingNotes: stylingNotes ?? this.stylingNotes,
      gulConsent: gulConsent ?? this.gulConsent,
      skipped: skipped ?? this.skipped,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  static List<String> _stringList(dynamic raw) {
    if (raw is List) {
      return raw.whereType<String>().toList();
    }
    return const [];
  }
}
