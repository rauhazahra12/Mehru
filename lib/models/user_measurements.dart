import 'package:cloud_firestore/cloud_firestore.dart';

enum MeasurementUnit {
  inches('in', 'Inches'),
  centimetres('cm', 'Centimetres');

  const MeasurementUnit(this.shortLabel, this.displayName);

  final String shortLabel;
  final String displayName;

  static MeasurementUnit fromString(String? raw) {
    return MeasurementUnit.values.firstWhere(
      (u) => u.shortLabel == raw || u.name == raw,
      orElse: () => MeasurementUnit.inches,
    );
  }
}

/// Private user body & garment measurements saved at
/// `users/{uid}/style_profile/measurements`.
/// Internally stored in inches as canonical values alongside preferred display unit,
/// or converted cleanly between inches and centimetres.
class UserMeasurements {
  const UserMeasurements({
    this.unit = MeasurementUnit.inches,
    this.height,
    this.bust,
    this.waist,
    this.hips,
    this.shoulderWidth,
    this.sleeveLength,
    this.outfitLength,
    this.standardSize,
    this.updatedAt,
  });

  final MeasurementUnit unit;
  final double? height;
  final double? bust;
  final double? waist;
  final double? hips;
  final double? shoulderWidth;
  final double? sleeveLength;
  final double? outfitLength;
  final String? standardSize;
  final DateTime? updatedAt;

  static const double cmPerInch = 2.54;

  static double? convertValue(
    double? value, {
    required MeasurementUnit from,
    required MeasurementUnit to,
  }) {
    if (value == null || from == to) return value;
    final converted =
        from == MeasurementUnit.inches ? value * cmPerInch : value / cmPerInch;
    return double.parse(converted.toStringAsFixed(1));
  }

  UserMeasurements convertedTo(MeasurementUnit targetUnit) {
    if (targetUnit == unit) return this;
    return UserMeasurements(
      unit: targetUnit,
      height: convertValue(height, from: unit, to: targetUnit),
      bust: convertValue(bust, from: unit, to: targetUnit),
      waist: convertValue(waist, from: unit, to: targetUnit),
      hips: convertValue(hips, from: unit, to: targetUnit),
      shoulderWidth: convertValue(shoulderWidth, from: unit, to: targetUnit),
      sleeveLength: convertValue(sleeveLength, from: unit, to: targetUnit),
      outfitLength: convertValue(outfitLength, from: unit, to: targetUnit),
      standardSize: standardSize,
      updatedAt: updatedAt,
    );
  }

  bool get hasAnyMeasurement =>
      height != null ||
      bust != null ||
      waist != null ||
      hips != null ||
      shoulderWidth != null ||
      sleeveLength != null ||
      outfitLength != null ||
      (standardSize?.isNotEmpty ?? false);

  factory UserMeasurements.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    return UserMeasurements(
      unit: MeasurementUnit.fromString(data['unit'] as String?),
      height: (data['height'] as num?)?.toDouble(),
      bust: (data['bust'] as num?)?.toDouble(),
      waist: (data['waist'] as num?)?.toDouble(),
      hips: (data['hips'] as num?)?.toDouble(),
      shoulderWidth: (data['shoulderWidth'] as num?)?.toDouble(),
      sleeveLength: (data['sleeveLength'] as num?)?.toDouble(),
      outfitLength: (data['outfitLength'] as num?)?.toDouble(),
      standardSize: data['standardSize'] as String?,
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toFirestoreMap() {
    return {
      'unit': unit.shortLabel,
      'height': height,
      'bust': bust,
      'waist': waist,
      'hips': hips,
      'shoulderWidth': shoulderWidth,
      'sleeveLength': sleeveLength,
      'outfitLength': outfitLength,
      'standardSize': standardSize,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }
}
