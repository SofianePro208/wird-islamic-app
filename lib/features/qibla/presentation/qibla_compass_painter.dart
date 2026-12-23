import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Custom vector painter rendering the Qibla compass dial, degree ticks,
/// upright Arabic cardinal directions, rotating Qibla marker with stylized
/// Kaaba emblem, and fixed phone-top alignment pointer.
class QiblaCompassDialPainter extends CustomPainter {
  const QiblaCompassDialPainter({
    required this.headingTrueDegrees,
    required this.qiblaBearingDegrees,
    required this.isAligned,
    required this.primaryColor,
    required this.goldColor,
    required this.surfaceColor,
    required this.borderColor,
    required this.onSurfaceColor,
    required this.mutedColor,
    required this.alignedColor,
    this.isStaticNorthUp = false,
  });

  /// Current smoothed device heading from True North (`0` in static fallback).
  final double headingTrueDegrees;

  /// Qibla bearing clockwise from True North in `[0, 360)`.
  final double qiblaBearingDegrees;

  /// Whether heading is within `±2°` of Qibla.
  final bool isAligned;

  /// When `true`, renders a fixed North-up reference diagram (no-sensor mode).
  final bool isStaticNorthUp;

  final Color primaryColor;
  final Color goldColor;
  final Color surfaceColor;
  final Color borderColor;
  final Color onSurfaceColor;
  final Color mutedColor;
  final Color alignedColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerRadius = math.min(size.width, size.height) / 2 - 12;
    if (outerRadius <= 20) {
      return;
    }

    final activeAccent = isAligned && !isStaticNorthUp
        ? alignedColor
        : goldColor;

    // Outer ambient glow when locked onto Qibla.
    if (isAligned && !isStaticNorthUp) {
      final glowPaint = Paint()
        ..color = alignedColor.withValues(alpha: 0.22)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 14
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);
      canvas.drawCircle(center, outerRadius, glowPaint);
    }

    // Dial base disc.
    canvas.drawCircle(center, outerRadius, Paint()..color = surfaceColor);

    // Outer ring border.
    canvas.drawCircle(
      center,
      outerRadius,
      Paint()
        ..color = isAligned && !isStaticNorthUp ? alignedColor : borderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = isAligned && !isStaticNorthUp ? 3.5 : 1.5,
    );

    // Inner subtle decorative ring.
    final innerRingRadius = outerRadius * 0.72;
    canvas.drawCircle(
      center,
      innerRingRadius,
      Paint()
        ..color = activeAccent.withValues(alpha: 0.22)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );

    // Subtle 8-point geometric star watermark in center.
    _drawCenterStar(canvas, center, outerRadius * 0.26, activeAccent);

    // Rotating compass rose (rotates by -heading so True North points correctly).
    final roseRotationRad = isStaticNorthUp
        ? 0.0
        : -headingTrueDegrees * math.pi / 180.0;

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(roseRotationRad);

    // Degree tick marks every 5 degrees.
    for (var deg = 0; deg < 360; deg += 5) {
      final rad = (deg - 90) * math.pi / 180.0;
      final isCardinal = deg % 90 == 0;
      final isMajor = deg % 30 == 0;
      final isMedium = deg % 15 == 0;

      final tickLength = isCardinal
          ? 14.0
          : isMajor
          ? 10.0
          : isMedium
          ? 7.0
          : 4.0;

      final start = Offset(
        math.cos(rad) * (outerRadius - 4),
        math.sin(rad) * (outerRadius - 4),
      );
      final end = Offset(
        math.cos(rad) * (outerRadius - 4 - tickLength),
        math.sin(rad) * (outerRadius - 4 - tickLength),
      );

      final paint = Paint()
        ..color = deg == 0
            ? primaryColor
            : isMajor
            ? onSurfaceColor.withValues(alpha: 0.65)
            : mutedColor.withValues(alpha: 0.4)
        ..strokeWidth = isCardinal
            ? 2.4
            : isMajor
            ? 1.6
            : 1.0
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(start, end, paint);
    }

    // Upright Arabic cardinal labels inside the rose.
    final cardinals = <(double, String, Color)>[
      (0, 'ش', primaryColor),
      (90, 'ق', onSurfaceColor),
      (180, 'ج', onSurfaceColor),
      (270, 'غ', onSurfaceColor),
    ];
    final labelRadius = outerRadius - 32;
    for (final (deg, label, color) in cardinals) {
      final rad = (deg - 90) * math.pi / 180.0;
      final pos = Offset(
        math.cos(rad) * labelRadius,
        math.sin(rad) * labelRadius,
      );
      canvas.save();
      canvas.translate(pos.dx, pos.dy);
      // Counter-rotate so Arabic letters stay upright for easy reading.
      canvas.rotate(-roseRotationRad);
      _drawCenteredText(
        canvas,
        label,
        fontSize: deg == 0 ? 17 : 14,
        fontWeight: deg == 0 ? FontWeight.w700 : FontWeight.w600,
        color: color,
      );
      canvas.restore();
    }

    // Qibla directional arrow & Kaaba emblem pinned at true bearing on the rose.
    final qiblaRad = (qiblaBearingDegrees - 90) * math.pi / 180.0;
    final tipRadius = outerRadius - 18;
    final baseRadius = -outerRadius * 0.22;

    canvas.save();
    canvas.rotate(qiblaRad + math.pi / 2);

    // Main arrow shaft.
    final shaftPaint = Paint()
      ..color = activeAccent
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(0, -baseRadius),
      Offset(0, -(tipRadius - 14)),
      shaftPaint,
    );

    // Counterweight tail dot.
    canvas.drawCircle(
      Offset(0, -baseRadius),
      4.5,
      Paint()..color = activeAccent.withValues(alpha: 0.6),
    );

    // Arrowhead pointing toward Kaaba.
    final headPath = Path()
      ..moveTo(0, -tipRadius)
      ..lineTo(-9, -(tipRadius - 18))
      ..lineTo(0, -(tipRadius - 12))
      ..lineTo(9, -(tipRadius - 18))
      ..close();
    canvas.drawPath(headPath, Paint()..color = activeAccent);

    // Stylized Kaaba badge hovering near the arrow tip.
    _drawKaabaBadge(
      canvas,
      Offset(0, -(innerRingRadius + (tipRadius - innerRingRadius) * 0.34)),
      activeAccent,
      isAligned && !isStaticNorthUp,
    );

    canvas.restore();
    canvas.restore();

    // Fixed phone-top indicator triangle (points to where device top faces).
    if (!isStaticNorthUp) {
      final topY = center.dy - outerRadius - 10;
      final pointerPath = Path()
        ..moveTo(center.dx, topY + 12)
        ..lineTo(center.dx - 7, topY)
        ..lineTo(center.dx + 7, topY)
        ..close();
      canvas.drawPath(
        pointerPath,
        Paint()..color = isAligned ? alignedColor : primaryColor,
      );
    }

    // Center pivot ring.
    canvas.drawCircle(center, 8, Paint()..color = surfaceColor);
    canvas.drawCircle(
      center,
      6,
      Paint()
        ..color = isAligned && !isStaticNorthUp ? alignedColor : primaryColor,
    );
    canvas.drawCircle(center, 2.5, Paint()..color = Colors.white);
  }

  void _drawCenterStar(
    Canvas canvas,
    Offset center,
    double radius,
    Color color,
  ) {
    final paint = Paint()
      ..color = color.withValues(alpha: 0.08)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    for (final offset in [0.0, math.pi / 4]) {
      final path = Path();
      for (var i = 0; i < 4; i++) {
        final angle = offset + i * math.pi / 2;
        final pt = Offset(
          center.dx + math.cos(angle) * radius,
          center.dy + math.sin(angle) * radius,
        );
        if (i == 0) {
          path.moveTo(pt.dx, pt.dy);
        } else {
          path.lineTo(pt.dx, pt.dy);
        }
      }
      path.close();
      canvas.drawPath(path, paint);
    }
  }

  void _drawKaabaBadge(
    Canvas canvas,
    Offset center,
    Color ringColor,
    bool aligned,
  ) {
    final bgPaint = Paint()
      ..color = aligned ? alignedColor : const Color(0xFF1A1E1D);
    final rect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: center, width: 18, height: 18),
      const Radius.circular(4),
    );
    canvas.drawRRect(rect, bgPaint);
    canvas.drawRRect(
      rect,
      Paint()
        ..color = ringColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    // Golden Kiswah band across the upper third.
    canvas.drawRect(
      Rect.fromLTWH(center.dx - 7.5, center.dy - 4.5, 15, 2.6),
      Paint()..color = const Color(0xFFE0BE75),
    );
  }

  void _drawCenteredText(
    Canvas canvas,
    String text, {
    required double fontSize,
    required FontWeight fontWeight,
    required Color color,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: 'IBMPlexSansArabic',
          fontSize: fontSize,
          fontWeight: fontWeight,
          color: color,
        ),
      ),
      textDirection: TextDirection.rtl,
    )..layout();
    painter.paint(canvas, Offset(-painter.width / 2, -painter.height / 2));
  }

  @override
  bool shouldRepaint(covariant QiblaCompassDialPainter oldDelegate) {
    return oldDelegate.headingTrueDegrees != headingTrueDegrees ||
        oldDelegate.qiblaBearingDegrees != qiblaBearingDegrees ||
        oldDelegate.isAligned != isAligned ||
        oldDelegate.isStaticNorthUp != isStaticNorthUp ||
        oldDelegate.primaryColor != primaryColor ||
        oldDelegate.goldColor != goldColor ||
        oldDelegate.surfaceColor != surfaceColor;
  }
}

/// Animated figure-8 (`∞`) calibration guide painter illustrating phone motion.
class FigureEightCalibrationPainter extends CustomPainter {
  const FigureEightCalibrationPainter({
    required this.progress,
    required this.trackColor,
    required this.accentColor,
  });

  final double progress;
  final Color trackColor;
  final Color accentColor;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final rx = size.width * 0.42;
    final ry = size.height * 0.34;

    final path = Path();
    const steps = 64;
    for (var i = 0; i <= steps; i++) {
      final t = (i / steps) * 2 * math.pi;
      final denom = 1 + math.sin(t) * math.sin(t);
      final x = cx + (rx * math.cos(t)) / denom;
      final y = cy + (ry * math.sin(t) * math.cos(t)) / denom;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();

    canvas.drawPath(
      path,
      Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6,
    );

    final tDot = progress * 2 * math.pi;
    final denom = 1 + math.sin(tDot) * math.sin(tDot);
    final dot = Offset(
      cx + (rx * math.cos(tDot)) / denom,
      cy + (ry * math.sin(tDot) * math.cos(tDot)) / denom,
    );

    canvas.drawCircle(
      dot,
      7,
      Paint()..color = accentColor.withValues(alpha: 0.25),
    );
    canvas.drawCircle(dot, 4.2, Paint()..color = accentColor);
  }

  @override
  bool shouldRepaint(covariant FigureEightCalibrationPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.accentColor != accentColor;
  }
}
