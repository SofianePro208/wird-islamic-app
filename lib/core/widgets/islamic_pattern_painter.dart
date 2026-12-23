import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Draws a subtle Islamic eight-pointed star lattice using vector paths so hero
/// banners feel refined without shipping heavy raster background assets.
final class IslamicPatternPainter extends CustomPainter {
  const IslamicPatternPainter({required this.color, this.cellSize = 56});

  final Color color;
  final double cellSize;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    final cols = (size.width / cellSize).ceil() + 1;
    final rows = (size.height / cellSize).ceil() + 1;
    final outerRadius = cellSize * 0.36;
    final innerRadius = cellSize * 0.17;

    for (var row = 0; row < rows; row++) {
      for (var col = 0; col < cols; col++) {
        final offsetX = row.isOdd ? cellSize * 0.5 : 0.0;
        final cx = col * cellSize + offsetX;
        final cy = row * cellSize;
        _drawEightPointStar(canvas, cx, cy, outerRadius, innerRadius, paint);
      }
    }
  }

  void _drawEightPointStar(
    Canvas canvas,
    double cx,
    double cy,
    double outerRadius,
    double innerRadius,
    Paint paint,
  ) {
    final path = Path();
    const totalPoints = 16;
    for (var i = 0; i < totalPoints; i++) {
      final angle = (math.pi * 2 / totalPoints) * i - math.pi / 2;
      final radius = i.isEven ? outerRadius : innerRadius;
      final x = cx + radius * math.cos(angle);
      final y = cy + radius * math.sin(angle);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant IslamicPatternPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.cellSize != cellSize;
}
