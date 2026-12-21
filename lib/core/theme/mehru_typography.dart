import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'mehru_colors.dart';

/// Mehru's editorial typography system:
/// - Playfair Display for display headings & titles
/// - DM Sans for interface, eyebrows, labels & body copy
/// - Noto Nastaliq Urdu for Urdu branding (مہرو)
class MehruTypography {
  MehruTypography._();

  static TextStyle displayLarge({Color color = MehruColors.textPrimary}) =>
      GoogleFonts.playfairDisplay(
        fontSize: 34,
        fontWeight: FontWeight.w600,
        height: 1.18,
        letterSpacing: -0.3,
        color: color,
      );

  static TextStyle displayMedium({Color color = MehruColors.textPrimary}) =>
      GoogleFonts.playfairDisplay(
        fontSize: 28,
        fontWeight: FontWeight.w600,
        height: 1.22,
        letterSpacing: -0.2,
        color: color,
      );

  static TextStyle headlineMedium({Color color = MehruColors.textPrimary}) =>
      GoogleFonts.playfairDisplay(
        fontSize: 22,
        fontWeight: FontWeight.w600,
        height: 1.28,
        color: color,
      );

  static TextStyle titleMedium({Color color = MehruColors.textPrimary}) =>
      GoogleFonts.dmSans(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        height: 1.35,
        color: color,
      );

  static TextStyle bodyLarge({Color color = MehruColors.textSecondary}) =>
      GoogleFonts.dmSans(
        fontSize: 15,
        fontWeight: FontWeight.w400,
        height: 1.5,
        color: color,
      );

  static TextStyle bodyMedium({Color color = MehruColors.textSecondary}) =>
      GoogleFonts.dmSans(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        height: 1.48,
        color: color,
      );

  static TextStyle bodySmall({Color color = MehruColors.textMuted}) =>
      GoogleFonts.dmSans(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        height: 1.45,
        color: color,
      );

  /// Tracked uppercase eyebrow label (e.g. "M E H R U / M E M B E R A C C E S S")
  static TextStyle eyebrow({Color color = MehruColors.rose}) =>
      GoogleFonts.dmSans(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        letterSpacing: 2.2,
        height: 1.3,
        color: color,
      );

  static TextStyle fieldLabel({Color color = MehruColors.textSecondary}) =>
      GoogleFonts.dmSans(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        letterSpacing: 1.6,
        height: 1.2,
        color: color,
      );

  static TextStyle button({Color color = Colors.white}) => GoogleFonts.dmSans(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.3,
        color: color,
      );

  static TextStyle urduBrand({
    double fontSize = 28,
    Color color = MehruColors.blush,
  }) =>
      GoogleFonts.notoNastaliqUrdu(
        fontSize: fontSize,
        fontWeight: FontWeight.w500,
        height: 1.6,
        color: color,
      );
}
