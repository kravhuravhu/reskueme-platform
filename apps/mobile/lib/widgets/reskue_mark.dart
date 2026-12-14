import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/reskue_theme.dart';

class ReskueMark extends StatelessWidget {
  final double size;
  final Color? ringColor;
  final Color? centerColor;

  const ReskueMark({
    super.key,
    this.size = 84,
    this.ringColor,
    this.centerColor,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final resolvedRing =
        ringColor ?? (isDark ? ReskueColors.textDark : ReskueColors.textLight);
    final resolvedCenter = centerColor ?? ReskueColors.alertMaroon;

    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _ReskueMarkPainter(
          ringColor: resolvedRing,
          centerColor: resolvedCenter,
        ),
      ),
    );
  }
}

class _ReskueMarkPainter extends CustomPainter {
  final Color ringColor;
  final Color centerColor;

  _ReskueMarkPainter({required this.ringColor, required this.centerColor});

  @override
  void paint(Canvas canvas, Size size) {
    final minSide = size.shortestSide;
    final center = Offset(size.width / 2, size.height / 2);
    final double strokeWidth = minSide * 0.042;

    final ringPaint = Paint()
      ..color = ringColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    // 4 segmented arcs on outer (r = 0.30) and inner (r = 0.20) radii
    for (final ratio in [0.30, 0.20]) {
      final radius = minSide * ratio;
      final rect = Rect.fromCircle(center: center, radius: radius);
      for (int i = 0; i < 4; i++) {
        final startAngle = (i * math.pi / 2) + 0.22;
        const sweepAngle = (math.pi / 2) - 0.44;
        canvas.drawArc(rect, startAngle, sweepAngle, false, ringPaint);
      }
    }

    canvas.drawCircle(
      center,
      minSide * 0.10,
      Paint()..color = centerColor,
    );
  }

  @override
  bool shouldRepaint(covariant _ReskueMarkPainter oldDelegate) {
    return oldDelegate.ringColor != ringColor ||
        oldDelegate.centerColor != centerColor;
  }
}