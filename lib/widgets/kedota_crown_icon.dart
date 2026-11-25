import 'package:flutter/material.dart';

/// Minimalist outlined crown icon matching the Membership tab visual design.
class KedotaCrownIcon extends StatelessWidget {
  const KedotaCrownIcon({
    super.key,
    required this.color,
    this.size = 22,
    this.strokeWidth = 1.85,
  });

  final Color color;
  final double size;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _CrownPainter(color: color, strokeWidth: strokeWidth),
      ),
    );
  }
}

class _CrownPainter extends CustomPainter {
  const _CrownPainter({required this.color, required this.strokeWidth});

  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final w = size.width;
    final h = size.height;

    final crown = Path()
      ..moveTo(w * 0.14, h * 0.70)
      ..lineTo(w * 0.08, h * 0.30)
      ..lineTo(w * 0.32, h * 0.50)
      ..lineTo(w * 0.50, h * 0.22)
      ..lineTo(w * 0.68, h * 0.50)
      ..lineTo(w * 0.92, h * 0.30)
      ..lineTo(w * 0.86, h * 0.70)
      ..close();

    canvas.drawPath(crown, paint);
    canvas.drawLine(
      Offset(w * 0.14, h * 0.84),
      Offset(w * 0.86, h * 0.84),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _CrownPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.strokeWidth != strokeWidth;
}
