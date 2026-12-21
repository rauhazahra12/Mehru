import '../../models/outfit.dart';
import '../../models/user_measurements.dart';

class OutfitFitComparison {
  const OutfitFitComparison(this.unit, this.differences);

  final MeasurementUnit unit;
  final Map<String, double> differences;

  Map<String, String> get descriptions => {
    for (final entry in differences.entries) entry.key: _describe(entry.value),
  };

  int get sizingPenalty =>
      ['bust', 'waist', 'hips'].where((key) {
        final difference = differences[key];
        final threshold = unit == MeasurementUnit.centimetres ? -2.54 : -1.0;
        return difference != null && difference < threshold;
      }).length *
      5;

  String _describe(double difference) {
    if (difference.abs() < 0.05) return 'same listed measurement';
    return '${difference.abs().toStringAsFixed(1)} ${unit.shortLabel} ${difference > 0 ? 'larger' : 'smaller'}';
  }
}

OutfitFitComparison compareOutfitMeasurements(
  Outfit outfit,
  UserMeasurements measurements,
) {
  final own = measurements.convertedTo(
    MeasurementUnit.fromString(outfit.measurements['unit']?.toString() ?? 'cm'),
  );
  final values = <String, double?>{
    'bust': own.bust,
    'waist': own.waist,
    'hips': own.hips,
    'shoulderWidth': own.shoulderWidth,
    'sleeveLength': own.sleeveLength,
    'outfitLength': own.outfitLength,
  };
  return OutfitFitComparison(own.unit, {
    for (final entry in values.entries)
      if (entry.value != null && outfit.measurements[entry.key] is num)
        entry.key:
            (outfit.measurements[entry.key] as num).toDouble() - entry.value!,
  });
}
