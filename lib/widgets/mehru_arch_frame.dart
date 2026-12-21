import 'package:flutter/material.dart';
import '../core/theme/mehru_colors.dart';

/// Decorative Mughal-inspired arch frame echoing the Mehru identity system.
class MehruArchFrame extends StatelessWidget {
  const MehruArchFrame({
    super.key,
    required this.child,
    this.width = 160,
    this.height = 190,
    this.borderColor = MehruColors.rose,
    this.backgroundColor = MehruColors.surfaceWarm,
    this.strokeWidth = 1.2,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final double width;
  final double height;
  final Color borderColor;
  final Color backgroundColor;
  final double strokeWidth;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: CustomPaint(
        painter: _MehruArchPainter(
          borderColor: borderColor,
          backgroundColor: backgroundColor,
          strokeWidth: strokeWidth,
        ),
        child: Padding(
          padding: padding,
          child: Center(child: child),
        ),
      ),
    );
  }
}

class _MehruArchPainter extends CustomPainter {
  _MehruArchPainter({
    required this.borderColor,
    required this.backgroundColor,
    required this.strokeWidth,
  });

  final Color borderColor;
  final Color backgroundColor;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final path = _buildArchPath(size, inset: 0);
    final innerPath = _buildArchPath(size, inset: 7);

    final fillPaint = Paint()
      ..color = backgroundColor
      ..style = PaintingStyle.fill;
    canvas.drawPath(path, fillPaint);

    final borderPaint = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawPath(path, borderPaint);

    final innerPaint = Paint()
      ..color = borderColor.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth * 0.8;
    canvas.drawPath(innerPath, innerPaint);
  }

  Path _buildArchPath(Size size, {required double inset}) {
    final left = inset;
    final right = size.width - inset;
    final top = inset;
    final bottom = size.height - inset;
    final midX = size.width / 2;
    final archShoulderY = top + (size.height - inset * 2) * 0.36;

    final path = Path()
      ..moveTo(left, bottom - 12)
      ..quadraticBezierTo(left, bottom, left + 12, bottom)
      ..lineTo(right - 12, bottom)
      ..quadraticBezierTo(right, bottom, right, bottom - 12)
      ..lineTo(right, archShoulderY)
      ..cubicTo(
        right,
        top + (archShoulderY - top) * 0.42,
        midX + (right - midX) * 0.42,
        top + 10,
        midX,
        top,
      )
      ..cubicTo(
        midX - (midX - left) * 0.42,
        top + 10,
        left,
        top + (archShoulderY - top) * 0.42,
        left,
        archShoulderY,
      )
      ..close();

    return path;
  }

  @override
  bool shouldRepaint(covariant _MehruArchPainter oldDelegate) {
    return oldDelegate.borderColor != borderColor ||
        oldDelegate.backgroundColor != backgroundColor ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}
